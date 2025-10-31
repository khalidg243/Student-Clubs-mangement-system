// lib/Screens/student/clubs.dart

import 'package:digital_club_mangement/Screens/student/club_details.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ClubsPage extends StatefulWidget {
  const ClubsPage({super.key});

  @override
  State<ClubsPage> createState() => _ClubsPageState();
}

class _ClubsPageState extends State<ClubsPage> {
  late Future<Map<String, List<Map<String, dynamic>>>> _clubsDataFuture;

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  void _refreshData() {
    _clubsDataFuture = _fetchBothLists();
  }

  Future<Map<String, List<Map<String, dynamic>>>> _fetchBothLists() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser!;

    // 1️⃣ fetch *all* clubs
    final allRes = await supabase.from('clubs').select();
    final allClubs = (allRes is List)
        ? allRes.cast<Map<String, dynamic>>()
        : <Map<String, dynamic>>[];

    // 2️⃣ fetch *my* memberships with their club row & type
    final memRes = await supabase
        .from('club_membership')
        .select('clubs(*), type')
        .eq('user_id', user.id);
    final entries = (memRes is List)
        ? memRes.cast<Map<String, dynamic>>()
        : <Map<String, dynamic>>[];

    // 3️⃣ split into accepted / pending application / pending termination
    final accepted    = <Map<String, dynamic>>[];
    final pendingApp  = <Map<String, dynamic>>[];
    final pendingTerm = <Map<String, dynamic>>[];

    for (var e in entries) {
      final club = (e['clubs'] as Map<String, dynamic>?) ?? {};
      final type = (e['type']  as String?) ?? '';
      if (type == 'accepted') {
        accepted.add(club);
      } else if (type == 'pending') {
        pendingApp.add(club);
      } else if (type == 'terminated') {
        pendingTerm.add(club);
      }
    }

    return {
      'accepted'    : accepted,
      'pendingApp'  : pendingApp,
      'pendingTerm' : pendingTerm,
      'allClubs'    : allClubs,
    };
  }

  Future<void> _applyForClub(String clubId) async {
    final supabase = Supabase.instance.client;
    final user     = supabase.auth.currentUser!;

    // 🔒 Enforce 3-club max (accepted + pending)
    final existingRes = await supabase
        .from('club_membership')
        .select()
        .eq('user_id', user.id)
        .in_('type', ['accepted', 'pending']);
    final existing = existingRes as List<dynamic>;
    if (existing.length >= 3) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("You can only apply to up to 3 clubs.")),
      );
      return;
    }

    // ➡️ Duplicate check
    final check = await supabase
        .from('club_membership')
        .select()
        .eq('club_id', clubId)
        .eq('user_id', user.id);
    if (check is List && check.isNotEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Already applied or member.")),
      );
      return;
    }

    // 📨 Submit application
    await supabase.from('club_membership').insert({
      'club_id': clubId,
      'user_id': user.id,
      'type'   : 'pending',
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Application sent.")),
    );
    setState(_refreshData);
  }

  Future<void> _cancelApplication(String clubId) async {
    final supabase = Supabase.instance.client;
    final user     = supabase.auth.currentUser!;
    await supabase
        .from('club_membership')
        .delete()
        .eq('club_id', clubId)
        .eq('user_id', user.id)
        .eq('type', 'pending');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Application canceled.")),
    );
    setState(_refreshData);
  }

  Future<void> _leaveClub(String clubId) async {
    final supabase = Supabase.instance.client;
    final user     = supabase.auth.currentUser!;
    await supabase
        .from('club_membership')
        .update({'type':'terminated'})
        .eq('club_id', clubId)
        .eq('user_id', user.id)
        .eq('type','accepted');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Leave request sent.")),
    );
    setState(_refreshData);
  }

  Future<void> _cancelTermination(String clubId) async {
    final supabase = Supabase.instance.client;
    final user     = supabase.auth.currentUser!;
    await supabase
        .from('club_membership')
        .update({'type':'accepted'})
        .eq('club_id', clubId)
        .eq('user_id', user.id)
        .eq('type','terminated');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Termination request canceled.")),
    );
    setState(_refreshData);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, List<Map<String, dynamic>>>>(
      future: _clubsDataFuture,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError || snap.data == null) {
          return Scaffold(
            body: Center(
              child: Text(
                'Error: ${snap.error}',
                style: const TextStyle(color: Colors.red),
              ),
            ),
          );
        }

        final data        = snap.data!;
        final accepted    = data['accepted']!;
        final pendingApp  = data['pendingApp']!;
        final pendingTerm = data['pendingTerm']!;
        final allClubs    = data['allClubs']!;
        final totalApps   = accepted.length + pendingApp.length;

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: kPrimaryColor,
              iconTheme: IconThemeData(color: alternateColor),
              title: const Text('Clubs', style: TextStyle(color: Colors.white)),
              bottom: TabBar(
                indicatorColor: kPrimaryColor,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                tabs: [
                  Tab(text: "Your Clubs"),
                  Tab(text: "All Clubs"),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                // ── YOUR CLUBS ──
                SingleChildScrollView(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Accepted',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      if (accepted.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text("No accepted clubs."),
                        )
                      else
                        ...accepted.map((club) => Card(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              child: ListTile(
                                title: Text(club['name'] ?? 'Unnamed Club'),
                                trailing: TextButton(
                                  style: TextButton.styleFrom(foregroundColor: kPrimaryColor),
                                  onPressed: () => _leaveClub(club['id'].toString()),
                                  child: const Text('Leave'),
                                ),
                              ),
                            )),

                      const SizedBox(height: 16),
                      const Text('Pending Applications',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      if (pendingApp.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text("No applications pending."),
                        )
                      else
                        ...pendingApp.map((club) => Card(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              child: ListTile(
                                title: Text(club['name'] ?? 'Unnamed Club'),
                                trailing: TextButton(
                                  style: TextButton.styleFrom(foregroundColor: kPrimaryColor),
                                  onPressed: () =>
                                      _cancelApplication(club['id'].toString()),
                                  child: const Text('Cancel Application'),
                                ),
                              ),
                            )),

                      const SizedBox(height: 16),
                      const Text('Pending Terminations',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      if (pendingTerm.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text("No termination requests."),
                        )
                      else
                        ...pendingTerm.map((club) => Card(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              child: ListTile(
                                title: Text(club['name'] ?? 'Unnamed Club'),
                                trailing: TextButton(
                                  style: TextButton.styleFrom(foregroundColor: kPrimaryColor),
                                  onPressed: () =>
                                      _cancelTermination(club['id'].toString()),
                                  child: const Text('Cancel Termination'),
                                ),
                              ),
                            )),
                    ],
                  ),
                ),

                // ── ALL CLUBS ──
                allClubs.isEmpty
                    ? const Center(child: Text("No clubs available."))
                    : ListView.builder(
                        itemCount: allClubs.length,
                        itemBuilder: (context, i) {
                          final club = allClubs[i];
                          final isApplied = pendingApp.any((c) => c['id'] == club['id']);
                          final isMember  = accepted.any((c) => c['id'] == club['id']);
                          final canApply  = !isApplied && !isMember && totalApps < 3;

                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            child: ExpansionTile(
                              title: Text(club['name'] ?? 'Unnamed Club'),
                              subtitle: Text(club['description'] ?? ''),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 8, horizontal: 16),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                    children: [
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: kPrimaryColor,
                                          foregroundColor: alternateColor,
                                        ),
                                        onPressed: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) => ClubDetailsPage(
                                                clubId: club['id'].toString(),
                                              ),
                                            ),
                                          );
                                        },
                                        child: const Text("Details"),
                                      ),

                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: kPrimaryColor,
                                          foregroundColor: alternateColor, 

                                        ),
                                        onPressed: canApply
                                            ? () =>
                                                _applyForClub(club['id'].toString())
                                            : null,
                                        child: Text(canApply
                                            ? "Apply"
                                            : totalApps >= 3
                                                ? "Max 3 reached"
                                                : isApplied
                                                    ? "Pending"
                                                    : "Member"),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ],
            ),
          ),
        );
      },
    );
  }
}
