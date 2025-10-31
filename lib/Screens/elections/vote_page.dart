// lib/Screens/elections/vote_page.dart

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/constants.dart';

class VotePage extends StatefulWidget {
  const VotePage({super.key});

  @override
  State<VotePage> createState() => _VotePageState();
}

class _VotePageState extends State<VotePage> {
  final _client = Supabase.instance.client;
  bool _loading = true;

  // all active elections in voting period
  List<dynamic> _elections = [];

  // electionId → list of candidates
  final Map<int, List<dynamic>> _candidatesByElection = {};

  // electionId → selected candidate id
  final Map<int, int?> _selected = {};

  // electionId → has the user voted? (nullable so we can show loading)
  final Map<int, bool?> _voted = {};

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    final nowUtc = DateTime.now().toUtc().toIso8601String();

    // 1) fetch elections whose voting window is open
    final elections = await _client
        .from('elections')
        .select('id, club_id, clubs(name)')
        .lte('voting_start', nowUtc) // voting_start ≤ now
        .gte('voting_end',   nowUtc); // voting_end ≥ now

    // 2) for each election, load its candidates and check if this user has already voted
    for (final e in elections) {
      final eid = e['id'] as int;

      // load candidates
      final cands = await _client
          .from('candidates')
          .select('id, user_id, users(name)')
          .eq('election_id', eid)
          .eq('is_approved', true);   
      _candidatesByElection[eid] = cands;

      // check existing vote by voter_id instead of user_id
      final candIds = cands.map((c) => c['id'] as int).toList();
      final votes = await _client
          .from('votes')
          .select('candidate_id')
          .in_('candidate_id', candIds)
          .eq('voter_id', user.id);

      if (votes.isNotEmpty) {
        _voted[eid]    = true;
        _selected[eid] = votes.first['candidate_id'] as int;
      } else {
        _voted[eid]    = false;
        _selected[eid] = null;
      }
    }

    if (!mounted) return;
    setState(() {
      _elections = elections;
      _loading   = false;
    });
  }

  Future<void> _castVote(int electionId) async {
    final user        = _client.auth.currentUser;
    final candidateId = _selected[electionId];
    if (user == null || candidateId == null) return;

    // show loading spinner for this election card
    setState(() => _voted[electionId] = null);

    // insert only voter_id & candidate_id (no election_id column)
    await _client.from('votes').insert({
      'voter_id':     user.id,
      'candidate_id': candidateId,
    });

    if (!mounted) return;
    setState(() => _voted[electionId] = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Vote recorded!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: alternateColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Vote in Elections', style: TextStyle(color: alternateColor)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _elections.isEmpty
              ? const Center(child: Text('No active elections right now.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _elections.length,
                  itemBuilder: (ctx, idx) {
                    final e        = _elections[idx];
                    final eid      = e['id'] as int;
                    final clubName = e['clubs']['name'] as String;
                    final cands    = _candidatesByElection[eid]!;
                    final hasVoted = _voted[eid] ?? false;
                    final selected = _selected[eid];

                    return Card(
                      margin: const EdgeInsets.only(bottom: 16),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Club: $clubName',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (hasVoted && selected != null) ...[
                              Text(
                                'You voted for: ${cands.firstWhere((c) => c['id'] == selected)['users']['name']}',
                              ),
                            ] else ...[
                              // candidate radio buttons with primary color
                              ...cands.map<Widget>((c) {
                                final cid  = c['id'] as int;
                                final name = c['users']['name'] as String;
                                return RadioListTile<int>(
                                  activeColor: kPrimaryColor,
                                  title: Text(name),
                                  value: cid,
                                  groupValue: selected,
                                  onChanged: (val) => setState(() {
                                    _selected[eid] = val;
                                  }),
                                );
                              }),
                              const SizedBox(height: 8),

                              // Vote button asks for confirmation
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: kPrimaryColor,
                                ),
                                onPressed: selected == null
                                    ? null
                                    : () async {
                                        final candidateName = cands
                                            .firstWhere((c) => c['id'] == selected)
                                                ['users']['name']
                                            as String;
                                        final confirm = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const Text('Confirm Vote'),
                                            content: Text(
                                              'Are you sure you want to vote for:\n\n'
                                              '$candidateName?',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.of(ctx).pop(false),
                                                child: const Text('Cancel'),
                                              ),
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.of(ctx).pop(true),
                                                child: const Text('Confirm'),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (confirm == true) {
                                          _castVote(eid);
                                        }
                                      },
                                child: Text('Vote',
                                    style: TextStyle(color: alternateColor)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
