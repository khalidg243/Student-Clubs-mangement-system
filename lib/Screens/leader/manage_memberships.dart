// lib/Screens/leader/manage_memberships_page.dart

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/constants.dart';
import 'dart:async'; // Import Timer

class ManageMembershipsPage extends StatefulWidget {
  const ManageMembershipsPage({super.key});

  @override
  State<ManageMembershipsPage> createState() => _ManageMembershipsPageState();
}

class _ManageMembershipsPageState extends State<ManageMembershipsPage> {
  final _supabase = Supabase.instance.client;
  List<int> _clubIds = [];
  bool _loadingClubs = true;

  // search terms for each tab
  String _searchAccepted = '';
  String _searchPending = '';
  String _searchTermination = '';

  final TextEditingController _acceptedController = TextEditingController();
  final TextEditingController _pendingController = TextEditingController();
  final TextEditingController _terminationController = TextEditingController();

  // Add a Timer for debouncing
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadLeaderClubs();
  }

  @override
  void dispose() {
    _debounce?.cancel(); // Cancel the timer when the widget is disposed
    _acceptedController.dispose();
    _pendingController.dispose();
    _terminationController.dispose();
    super.dispose();
  }

  Future<void> _loadLeaderClubs() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      setState(() => _loadingClubs = false);
      return;
    }
    try {
      final data = await _supabase
          .from('club_membership')
          .select('club_id')
          .eq('user_id', user.id)
          .eq('is_leader', true);
      _clubIds = (data as List)
          .map<int>((row) => (row['club_id'] as num).toInt())
          .toList();
    } catch (e) {
      debugPrint('Error loading leader clubs: $e');
    } finally {
      setState(() => _loadingClubs = false);
    }
  }

  Future<List<Map<String, dynamic>>> _fetchMemberships(String type) async {
    if (_clubIds.isEmpty) return [];
    try {
      // 1) fetch raw memberships
      final memData = await _supabase
          .from('club_membership')
          .select('id, user_id, club_id, created_at, type')
          .in_('club_id', _clubIds)
          .eq('type', type)
          .order('created_at', ascending: true);
      final memberships = (memData as List).cast<Map<String, dynamic>>();
      if (memberships.isEmpty) return memberships;

      // 2) fetch user names + profile pictures in one go
      final userIds = memberships
          .map((m) => m['user_id'] as String)
          .toSet()
          .toList();

      final userData = await _supabase
          .from('users')
          .select('id, name, profile_picture') // ◀ include profile_picture
          .in_('id', userIds);

      final nameMap = <String, String>{};
      final picMap = <String, String?>{}; // ◀ store profile_picture URLs

      for (final u in (userData as List).cast<Map<String, dynamic>>()) {
        final uid = u['id'] as String;
        final nm = (u['name'] as String?)?.trim() ?? 'Unknown';
        final pic = u['profile_picture'] as String?;
        nameMap[uid] = nm.isNotEmpty ? nm : 'Unknown';
        picMap[uid] = pic; // store possibly-null URL
      }

      // 3) merge names & profile_picture into each membership
      return memberships.map((m) {
        final userId = m['user_id'] as String;
        return {
          ...m,
          'name': nameMap[userId] ?? 'Unknown',
          'profile_picture': picMap[userId], // ◀ add this entry
        };
      }).toList();
    } catch (error) {
      debugPrint("Exception fetching memberships for type '$type': $error");
      return [];
    }
  }

  void _showConfirmationDialog(
      String title, String body, VoidCallback onConfirm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              onConfirm();
            },
            child: const Text('Yes'),
          ),
        ],
      ),
    );
  }

  // --- NEW: Debounced search handler ---
  void _onSearchChanged(String type, String value) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          if (type == 'accepted') {
            _searchAccepted = value;
          } else if (type == 'pending') {
            _searchPending = value;
          } else if (type == 'pending_termination') {
            _searchTermination = value;
          }
        });
      }
    });
  }

  Widget _buildMembershipList(
    String type,
    String search,
    TextEditingController controller,
  ) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _fetchMemberships(type),
      builder: (context, snapshot) {
        if (_loadingClubs || snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}"));
        }

        // filter by search term
        final allMemberships = snapshot.data ?? [];
        final filtered = allMemberships.where((m) {
          final name = (m['name'] as String).toLowerCase();
          return name.contains(search.toLowerCase());
        }).toList();

        if (filtered.isEmpty) {
          return const Center(child: Text("No memberships found."));
        }

        return Column(
          children: [
            // search bar
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'Search by name',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                // --- MODIFIED: Call the debounced handler ---
                onChanged: (value) => _onSearchChanged(type, value),
              ),
            ),
            // filtered list
            Expanded(
              child: ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (context, i) {
                  final m = filtered[i];
                  final id = m['id'].toString();
                  final name = m['name'] as String? ?? 'Unknown';
                  final created = DateTime.parse(m['created_at']).toLocal();

                  return Card(
                    elevation: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ExpansionTile(
                      // ─── Tile padding and leading avatar to match feedback style ───
                      tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: (m['profile_picture'] != null && (m['profile_picture'] as String).isNotEmpty)
                          ? CircleAvatar(
                              radius: 20,
                              backgroundImage: NetworkImage(m['profile_picture'] as String),
                            )
                          : CircleAvatar(
                              radius: 20,
                              backgroundColor: kPrimaryLightColor,
                              foregroundColor: kPrimaryColor,
                              child: Text(
                                name.isNotEmpty ? name[0].toUpperCase() : '?',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),

                      title: Text(
                        name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        type == 'accepted'
                            ? 'Joined on ${created.day}/${created.month}/${created.year}'
                            : type == 'pending'
                                ? 'Requested on ${created.day}/${created.month}/${created.year}'
                                : 'Termination requested on ${created.day}/${created.month}/${created.year}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),

                      // ─── Expanded content (buttons) ───
                      childrenPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      children: [
                        if (type == 'pending')
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: kPrimaryColor,
                                  foregroundColor: alternateColor,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onPressed: () {
                                  _showConfirmationDialog(
                                    'Accept Membership',
                                    'Accept this request?',
                                    () async {
                                      await _supabase
                                          .from('club_membership')
                                          .update({'type': 'accepted'})
                                          .eq('id', id);
                                      setState(() {});
                                    },
                                  );
                                },
                                child: const Text('Accept'),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: kPrimaryColor,
                                  foregroundColor: alternateColor,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onPressed: () {
                                  _showConfirmationDialog(
                                    'Reject Membership',
                                    'Reject this request?',
                                    () async {
                                      await _supabase
                                          .from('club_membership')
                                          .update({'type': 'rejected'})
                                          .eq('id', id);
                                      setState(() {});
                                    },
                                  );
                                },
                                child: const Text('Reject'),
                              ),
                            ],
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: kPrimaryColor,
                                foregroundColor: alternateColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: () {
                                final action = type == 'accepted' ? 'remove' : 'terminate';
                                _showConfirmationDialog(
                                  '${action[0].toUpperCase()}${action.substring(1)} Member',
                                  '${action[0].toUpperCase()}${action.substring(1)} this membership?',
                                  () async {
                                    await _supabase
                                        .from('club_membership')
                                        .delete()
                                        .eq('id', id);
                                    setState(() {});
                                  },
                                );
                              },
                              child: Text(type == 'accepted' ? 'Remove' : 'Terminate'),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(color: alternateColor),
          title: const Text("Manage Memberships", style: TextStyle(color: Colors.white)),
          backgroundColor: kPrimaryColor,
          bottom: TabBar(
            indicatorColor: kPrimaryLightColor,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: const [
              Tab(text: "Accepted"),
              Tab(text: "Pending"),
              Tab(text: "Termination"),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildMembershipList(
              "accepted",
              _searchAccepted,
              _acceptedController,
            ),
            _buildMembershipList(
              "pending",
              _searchPending,
              _pendingController,
            ),
            _buildMembershipList(
              "pending_termination",
              _searchTermination,
              _terminationController,
            ),
          ],
        ),
      ),
    );
  }
}