import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/constants.dart';

class NominatePage extends StatefulWidget {
  const NominatePage({super.key});

  @override
  State<NominatePage> createState() => _NominatePageState();
}

class _NominatePageState extends State<NominatePage> {
  bool _loading = false;
  final List<Map<String, dynamic>> _elections = [];
  final Set<int> _nominating = {};
  final Map<int, bool> _alreadyNominated = {};
  final Map<int, bool> _alreadyLeaderElsewhere = {};

  @override
  void initState() {
    super.initState();
    _loadElections();
  }

  Future<void> _loadElections() async {
    setState(() => _loading = true);
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    final client = Supabase.instance.client;

    // Get clubs where user is member
    final memberships = await client
        .from('club_membership')
        .select('club_id')
        .eq('user_id', user.id)
        .eq('type', 'accepted');
    if (memberships.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    final clubIds = memberships.map((m) => m['club_id']).toList();

    // Fetch active elections
    final nowUtc = DateTime.now().toUtc().toIso8601String();
    final activeElections = await client
        .from('elections')
        .select('id, club_id, clubs(name)')
        .in_('club_id', clubIds)
        .lte('nomination_start', nowUtc)
        .gte('nomination_end', nowUtc);

    // Pre-fetch leaderships
    final leaderships = await client
        .from('club_membership')
        .select('club_id')
        .eq('user_id', user.id)
        .eq('is_leader', true);

    // Build elections list and eligibility
    for (var e in activeElections) {
      final int electionId = e['id'] as int;
      final int clubId = e['club_id'] as int;
      final String clubName = e['clubs']['name'] as String;

      _elections.add({'electionId': electionId, 'clubId': clubId, 'clubName': clubName});

      // Check nomination
      final nominated = await client
          .from('candidates')
          .select()
          .eq('user_id', user.id)
          .eq('election_id', electionId);
      _alreadyNominated[electionId] = nominated.isNotEmpty;

      // Check leadership elsewhere
      _alreadyLeaderElsewhere[electionId] =
          leaderships.any((l) => l['club_id'] != clubId);
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _nominate(int electionId) async {
    setState(() => _nominating.add(electionId));
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    try {
      await Supabase.instance.client.from('candidates').insert({
        'user_id': user.id,
        'election_id': electionId,
      });
      if (mounted) {
        setState(() {
          _alreadyNominated[electionId] = true;
          _nominating.remove(electionId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nomination successful!')),
        );
      }
    } catch (e) {
      setState(() => _nominating.remove(electionId));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          color: alternateColor,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Active Elections',
          style: TextStyle(
            color: alternateColor,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _elections.isEmpty
              ? const Center(child: Text('No active elections at this time.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _elections.length,
                  itemBuilder: (context, index) {
                    final e = _elections[index];
                    final electionId = e['electionId'] as int;
                    final clubName = e['clubName'] as String;
                    final alreadyNom = _alreadyNominated[electionId] ?? false;
                    final leaderElse = _alreadyLeaderElsewhere[electionId] ?? false;
                    final isNominating = _nominating.contains(electionId);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 3,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              clubName,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: kPrimaryColor,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (leaderElse)
                              const Text(
                                '❌ You are already a leader in another club.',
                                style: TextStyle(color: Colors.red),
                              )
                            else if (alreadyNom)
                              const Text(
                                '✅ You have already nominated yourself.',
                                style: TextStyle(color: Colors.green),
                              )
                            else
                              Align(
                                alignment: Alignment.centerRight,
                                child: ElevatedButton(
                                  onPressed: isNominating
                                      ? null
                                      : () => _nominate(electionId),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: kPrimaryColor,
                                    foregroundColor: alternateColor,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 24, vertical: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: isNominating
                                      ? CircularProgressIndicator(
                                          valueColor:
                                              AlwaysStoppedAnimation(
alternateColor),
                                        )
                                      : Text(
                                          'Nominate',
                                          style: TextStyle(
                                            color: alternateColor,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
