import 'dart:async';
import 'dart:io';

import 'package:digital_club_mangement/constants.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class ElectionDetailsPage extends StatefulWidget {
  final int electionId;
  const ElectionDetailsPage({super.key, required this.electionId});

  @override
  State<ElectionDetailsPage> createState() => ElectionDetailsPageState();
}

class ElectionDetailsPageState extends State<ElectionDetailsPage> {
  final _supabase = Supabase.instance.client;
  Map<String, dynamic>? election;
  List<Map<String, dynamic>> candidates = [];
  bool loading = true;
  Map<int, int> voteCounts = {};
  StreamSubscription<List<Map<String, dynamic>>>? _voteSub;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final e = await _supabase
        .from('elections')
        .select('*, clubs(name)')
        .eq('id', widget.electionId)
        .single();
    final c = await _supabase
        .from('candidates')
        .select('*, users(name)')
        .eq('election_id', widget.electionId);

    if (!mounted) return;
    setState(() {
      election = e;
      candidates = List<Map<String, dynamic>>.from(c);
      loading = false;
    });

    final now = DateTime.now();
    final nEnd = DateTime.parse(e['nomination_end']);
    final vEnd = DateTime.parse(e['voting_end']);

    if (now.isAfter(nEnd)) {
      await _loadInitialVoteCounts();
      if (now.isBefore(vEnd)) {
        _subscribeVotes();
      }
    }
  }

  Future<void> _loadInitialVoteCounts() async {
    final approvedIds = candidates
        .where((c) => c['is_approved'] == true)
        .map((c) => c['id'] as int)
        .toList();
    if (approvedIds.isEmpty) return;

    final rows = await _supabase
        .from('votes')
        .select('candidate_id')
        .in_('candidate_id', approvedIds);

    final counts = <int, int>{ for (var id in approvedIds) id: 0 };
    for (final r in rows) {
      final cid = r['candidate_id'] as int;
      counts[cid] = (counts[cid] ?? 0) + 1;
    }

    if (!mounted) return;
    setState(() => voteCounts = counts);
  }

  void _subscribeVotes() {
    final approvedIds = candidates
        .where((c) => c['is_approved'] == true)
        .map((c) => c['id'] as int)
        .toList();
    if (approvedIds.isEmpty) return;

    _voteSub = _supabase
        .from('votes')
        .stream(primaryKey: ['id'])
        .inFilter('candidate_id', approvedIds)
        .listen((rows) {
      if (!mounted) return;
      final counts = <int, int>{ for (var id in approvedIds) id: 0 };
      for (final r in rows) {
        final cid = r['candidate_id'] as int;
        counts[cid] = (counts[cid] ?? 0) + 1;
      }
      setState(() => voteCounts = counts);
    });
  }

  @override
  void dispose() {
    _voteSub?.cancel();
    super.dispose();
  }

  String fmt(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final theme = Theme.of(context);
    final now = DateTime.now();
    final nStart = DateTime.parse(election!['nomination_start']);
    final nEnd = DateTime.parse(election!['nomination_end']);
    final vStart = DateTime.parse(election!['voting_start']);
    final vEnd = DateTime.parse(election!['voting_end']);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: alternateColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          '${election!['clubs']['name']} Elections',
          style: TextStyle(color: alternateColor),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Club: ${election!['clubs']['name']}',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Nomination: ${fmt(nStart)} → ${fmt(nEnd)}\n'
              'Voting: ${fmt(vStart)} → ${fmt(vEnd)}',
              style: TextStyle(
                fontSize: 16,
                color: theme.colorScheme.onSurface.withOpacity(0.7),
              ),
            ),
            const Divider(height: 32),

            if (now.isBefore(nEnd)) ...[
              Text(
                'Nomination Approval',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              ..._buildPending(),
              const SizedBox(height: 20),
              ..._buildApproved(),
            ],

            if (now.isAfter(nEnd) && now.isBefore(vEnd)) ...[
              Text(
                'Live Vote Count',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              ..._buildLive(),
            ],

            if (now.isAfter(vEnd)) ...[
              Text(
                'Final Results',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              ..._buildFinal(),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimaryColor,
                      foregroundColor: alternateColor,
                    ),
                    onPressed: _approveWinner,
                    child: const Text('Approve Winner'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimaryColor,
                      foregroundColor: alternateColor,
                    ),
                    onPressed: () {},
                    child: const Text('Decline'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimaryColor,
                      foregroundColor: alternateColor,
                    ),
                    onPressed: _exportPDF,
                    child: const Text('Export PDF'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimaryColor,
                      foregroundColor: alternateColor,
                    ),
                    onPressed: _exportExcel,
                    child: const Text('Export Excel'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildPending() {
    final pend = candidates.where((c) => c['is_approved'] == false);
    if (pend.isEmpty) return [ 
      Text(
        'No pending candidates.',
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
      )
    ];
    return pend.map((c) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 2,
          child: ListTile(
            title: Text(
              c['users']['name'],
              style: TextStyle(
                fontSize: 16,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            trailing: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimaryColor,
                foregroundColor: alternateColor,
              ),
              onPressed: () async {
                await _supabase
                    .from('candidates')
                    .update({'is_approved': true})
                    .eq('id', c['id']);
                if (!mounted) return;
                setState(() => c['is_approved'] = true);
              },
              child: const Text('Approve'),
            ),
          ),
        ),
      );
    }).toList();
  }

  List<Widget> _buildApproved() {
    final app = candidates.where((c) => c['is_approved'] == true);
    if (app.isEmpty) return [ 
      Text(
        'No approved candidates.',
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
      )
    ];
    return app.map((c) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 2,
          child: ListTile(
            title: Text(
              c['users']['name'],
              style: TextStyle(
                fontSize: 16,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            trailing: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimaryColor,
                foregroundColor: alternateColor,
              ),
              onPressed: () async {
                await _supabase
                    .from('candidates')
                    .update({'is_approved': false})
                    .eq('id', c['id']);
                if (!mounted) return;
                setState(() => c['is_approved'] = false);
              },
              child: const Text('Revoke'),
            ),
          ),
        ),
      );
    }).toList();
  }

  List<Widget> _buildLive() {
    final approved = candidates
        .where((c) => c['is_approved'] == true)
        .toList()
      ..sort((a, b) =>
          (voteCounts[b['id']] ?? 0).compareTo(voteCounts[a['id']] ?? 0));
    return approved.map((c) {
      final cnt = voteCounts[c['id']] ?? 0;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 1,
          child: ListTile(
            title: Text(
              c['users']['name'],
              style: TextStyle(
                fontSize: 16,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            trailing: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Text(
                '$cnt',
                key: ValueKey(cnt),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      );
    }).toList();
  }

  List<Widget> _buildFinal() {
    final approved = candidates
        .where((c) => c['is_approved'] == true)
        .toList()
      ..sort((a, b) =>
          (voteCounts[b['id']] ?? 0).compareTo(voteCounts[a['id']] ?? 0));
    return approved.map((c) {
      final cnt = voteCounts[c['id']] ?? 0;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 1,
          child: ListTile(
            title: Text(
              c['users']['name'],
              style: TextStyle(
                fontSize: 16,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            trailing: Text(
              '$cnt votes',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ),
      );
    }).toList();
  }

  Future<void> _approveWinner() async {
    final approved = candidates
        .where((c) => c['is_approved'] == true)
        .toList()
      ..sort((a, b) =>
          (voteCounts[b['id']] ?? 0).compareTo(voteCounts[a['id']] ?? 0));
    final winner = approved.first;

    final m = await _supabase
        .from('club_membership')
        .select('*')
        .eq('club_id', election!['club_id'])
        .eq('is_leader', true)
        .maybeSingle();

    if (m != null && m['user_id'] != winner['user_id']) {
      await _supabase
          .from('club_membership')
          .update({'is_leader': false})
          .eq('id', m['id']);
    }

    final newM = await _supabase
        .from('club_membership')
        .select('*')
        .eq('club_id', election!['club_id'])
        .eq('user_id', winner['user_id'])
        .maybeSingle();
    if (newM != null) {
      await _supabase
          .from('club_membership')
          .update({'is_leader': true})
          .eq('id', newM['id']);
    }

    if (!mounted) return; 
    ScaffoldMessenger.of(context)
        .showSnackBar(
          SnackBar(
            content: const Text('Winner approved.'),
            backgroundColor: kPrimaryColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
  }

  Future<void> _exportPDF() async {
    final pdf = pw.Document();
    final approved = candidates
        .where((c) => c['is_approved'] == true)
        .toList()
      ..sort((a, b) =>
          (voteCounts[b['id']] ?? 0).compareTo(voteCounts[a['id']] ?? 0));

    pdf.addPage(pw.Page(build: (ctx) {
      return pw.Column(children: [
        pw.Text('Election #${widget.electionId} Results', style: const pw.TextStyle(fontSize: 18)),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          context: ctx,
          data: <List<String>>[
            <String>['Candidate', 'Votes'],
            ...approved.map((c) => [c['users']['name'] as String, (voteCounts[c['id']] ?? 0).toString()])
          ],
        ),
      ]);
    }));

    final bytes = await pdf.save();
    await Printing.sharePdf(bytes: bytes, filename: 'election_${widget.electionId}_results.pdf');
  }

  Future<void> _exportExcel() async {
    final excel = Excel.createExcel();
    final sheet = excel['Sheet1'];
    sheet.appendRow(['Candidate', 'Votes']);

    final approved = candidates
        .where((c) => c['is_approved'] == true)
        .toList()
      ..sort((a, b) =>
          (voteCounts[b['id']] ?? 0).compareTo(voteCounts[a['id']] ?? 0));

    for (var c in approved) {
      sheet.appendRow([c['users']['name'] as String, (voteCounts[c['id']] ?? 0).toString()]);
    }

    final bytes = excel.encode()!;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/election_${widget.electionId}_results.xlsx')..writeAsBytesSync(bytes);

    final params = ShareParams(
      text: 'Election #${widget.electionId} Results',
      files: [XFile(file.path)],
    );
    await SharePlus.instance.share(params);
  }
}
