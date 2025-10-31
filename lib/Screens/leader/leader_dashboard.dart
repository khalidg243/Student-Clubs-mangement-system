import 'dart:async';

import 'package:digital_club_mangement/Screens/contacts/contacts_page.dart';
import 'package:digital_club_mangement/Screens/director/meetings_page.dart';
import 'package:digital_club_mangement/Screens/elections/nomination_page.dart';
import 'package:digital_club_mangement/Screens/elections/vote_page.dart';
import 'package:digital_club_mangement/Screens/feedback/feedback_page.dart';
import 'package:digital_club_mangement/Screens/leader/add_document.dart';
import 'package:digital_club_mangement/Screens/leader/manage_events';
import 'package:digital_club_mangement/Screens/leader/manage_memberships.dart';
import 'package:digital_club_mangement/Screens/leader/review_feedback_page.dart';
import 'package:digital_club_mangement/club_documents/view_docs.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/Screens/profile/profile_screen.dart';
import 'package:digital_club_mangement/Screens/student/clubs.dart';
import 'package:digital_club_mangement/Screens/events/events_page.dart';
import 'package:digital_club_mangement/Screens/feed/feed_page.dart';
import 'package:digital_club_mangement/Screens/chat/chats.dart';
import 'package:digital_club_mangement/components/theme_toggle.dart';


class LeaderDashboard extends StatefulWidget {
  const LeaderDashboard({super.key});

  @override
  // ignore: library_private_types_in_public_api
  _LeaderDashboardState createState() => _LeaderDashboardState();
}

class _LeaderDashboardState extends State<LeaderDashboard> {
  // Counts for the selected club
  int _memberCount = 0;
  int _eventCount = 0;
  int _announcementCount = 0;
  bool _loading = true;
  bool _isLeader = false;
  bool _showElectionLink = false;
  bool _showVotingLink = false;

 StreamSubscription<List<Map<String, dynamic>>>? _electionSubscription;
 StreamSubscription<List<Map<String, dynamic>>>? _membershipSubscription;

  // User profile
  String? _avatarUrl;
  String? _userName;

  // Selected club id for this member
  int? _clubId;

@override
void initState() {
  super.initState();
  _loadProfile();
  _initClubAndCounts();
  _checkIfLeader();
  _checkActiveElection();
  _checkActiveVoting();
  _setupRealtimeSubscriptions();
}

@override
void dispose() {
  _electionSubscription?.cancel();
  _membershipSubscription?.cancel();
  super.dispose();
}

Future<void> _setupRealtimeSubscriptions() async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return;

  // Listen for changes in the 'elections' table
  _electionSubscription = Supabase.instance.client
      .from('elections')
      .stream(primaryKey: ['id'])
      .listen((_) {
        _checkActiveElection();
        _checkActiveVoting();
      });

  // Listen for changes in the 'club_membership' table for the current user
  _membershipSubscription = Supabase.instance.client
      .from('club_membership')
      .stream(primaryKey: ['user_id', 'club_id']) // Assuming a composite primary key
      .eq('user_id', user.id)
      .listen((_) {
        // Re-run the checks if membership changes (e.g., accepted/type changes)
        _checkActiveElection();
        _checkActiveVoting();
        _checkIfLeader(); // Also check leader status if membership changes
      });

  // Initial call to populate the links
  _checkActiveElection();
  _checkActiveVoting();
}

  Future<void> _loadProfile() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    final data = await Supabase.instance.client
        .from('users')
        .select<Map<String, dynamic>>('name, profile_picture')
        .eq('id', user.id)
        .maybeSingle();
    setState(() {
      _avatarUrl = data['profile_picture'] as String?;
      _userName = data['name'] as String?;
    });
  }

    
Future<void> _checkActiveElection() async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return;

  final now = DateTime.now().toIso8601String();

  final memberships = await Supabase.instance.client
      .from('club_membership')
      .select('club_id')
      .eq('user_id', user.id)
      .eq('type', 'accepted');

  if (memberships.isEmpty) return;

  final clubIds = memberships.map((m) => m['club_id']).toList();

  final activeElections = await Supabase.instance.client
      .from('elections')
      .select('id, club_id, clubs(name)')
      .in_('club_id', clubIds)
      .lte('nomination_start', now)
      .gte('nomination_end', now);

  if (activeElections.isNotEmpty) {
    setState(() {
      _showElectionLink = true;
    });
  }
}
Future<void> _checkActiveVoting() async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return;

  final now = DateTime.now().toUtc().toIso8601String();

  // get all clubs this user belongs to
  final memberships = await Supabase.instance.client
      .from('club_membership')
      .select('club_id')
      .eq('user_id', user.id)
      .eq('type', 'accepted');
  if (memberships.isEmpty) return;
  final clubIds = memberships.map((m) => m['club_id']).toList();

  // check for any election in its voting window
  final activeVoting = await Supabase.instance.client
      .from('elections')
      .select('id')
      .in_('club_id', clubIds)
      .lte('voting_start', now)
      .gte('voting_end', now);

  if (activeVoting.isNotEmpty && mounted) {
    setState(() => _showVotingLink = true);
  }
}

Future<void> _checkIfLeader() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    final memberships = await Supabase.instance.client
        .from('club_membership')
        .select('is_leader')
        .eq('user_id', user.id);

    final isLeader = memberships.any((m) => m['is_leader'] == true);

    setState(() {
      _isLeader = isLeader;
    });
  }
  /// Fetches the club membership for current user, picks one, then fetches counts.
  Future<void> _initClubAndCounts() async {
  setState(() => _loading = true);
  final client = Supabase.instance.client;
  final user = client.auth.currentUser;
  if (user == null) return;

  try {
    // 1) Pick their club (leader first)
    final membership = await client
        .from('club_membership')
        .select<Map<String, dynamic>>('club_id, is_leader')
        .eq('user_id', user.id)
        .order('is_leader', ascending: false)
        .limit(1)
        .maybeSingle();
    final clubId = membership['club_id'] as int?;
    if (clubId == null) return;
    setState(() => _clubId = clubId);

    // 2) Count members
    final membershipRows = await client
        .from('club_membership')
        .select<List<dynamic>>('user_id')
        .eq('club_id', clubId);
    final memberIds = membershipRows
        .map((m) => m['user_id'] as String)
        .toList();

    // 3) Count events (adjust type here if needed)
    final eventRows = await client
        .from('events')
        .select<List<dynamic>>('id')
        .eq('club', clubId); // or clubId.toString()

    // 4) Count announcements
    final announcementRows = memberIds.isNotEmpty
        ? await client
            .from('posts')
            .select<List<dynamic>>('id')
            .in_('user_id', memberIds)
        : <dynamic>[];

    setState(() {
      _memberCount = memberIds.length;
      _eventCount = eventRows.length;
      _announcementCount = announcementRows.length;
      _loading = false;
    });
  } catch (err) {
    debugPrint('Error loading dashboard data: $err');
    setState(() => _loading = false);
  }
}

  Widget _buildGaugeCard(int value, int maxValue, String label) {
    return Card(
      color: kPrimaryLightColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Expanded(
              child: SfRadialGauge(
                enableLoadingAnimation: true,
                animationDuration: 1000,
                title: GaugeTitle(
                  text: label,
                  textStyle: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: kPrimaryColor,
                  ),
                  alignment: GaugeAlignment.center,
                ),
                axes: [
                  RadialAxis(
                    minimum: 0,
                    maximum: maxValue.toDouble(),
                    startAngle: 180,
                    endAngle: 0,
                    showLabels: false,
                    showTicks: false,
                    axisLineStyle: AxisLineStyle(
                      thickness: 0.3,
                      thicknessUnit: GaugeSizeUnit.factor,
                      color: Colors.grey.shade300,
                      cornerStyle: CornerStyle.bothCurve,
                    ),
                    pointers: [
                      RangePointer(
                        value: value.toDouble(),
                        enableAnimation: true,
                        animationDuration: 1000,
                        animationType: AnimationType.ease,
                        width: 0.3,
                        sizeUnit: GaugeSizeUnit.factor,
                        cornerStyle: CornerStyle.bothCurve,
                        color: kPrimaryColor,
                      ),
                    ],
                    annotations: [
                      GaugeAnnotation(
                        positionFactor: 0.1,
                        angle: 90,
                        widget: Text(
                          '$value',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: kPrimaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              child: Text(
                'Total $label: $value',
                key: ValueKey<String>('${label}_$value'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: kPrimaryColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxCount = [_memberCount, _eventCount, _announcementCount]
        .fold(1, (prev, next) => next > prev ? next : prev);
    final currentUser = Supabase.instance.client.auth.currentUser;

    return Scaffold(
      drawer: Drawer(
        child: Column(
          children: [
            Container(
              color: kPrimaryColor,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: kPrimaryLightColor,
                        backgroundImage: currentUser != null && _avatarUrl != null
                            ? NetworkImage(_avatarUrl!)
                            : null,
                        child: _avatarUrl == null
                            ? Text(
                                _userName?.substring(0, 1).toUpperCase() ?? '?',
                                style: const TextStyle(color: Colors.white),
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _userName ?? 'Leader',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const ThemeToggle(),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                   ListTile(
              leading: const Icon(Icons.person),
              title: const Text('View Profile'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
              },
            ),
            if (_isLeader) ...[
              ListTile(
                leading: const Icon(Icons.feed),
                title: const Text('Announcements'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const FeedPage()),
                  );
                },
              ),
              const Divider(),  
              ListTile(
                leading: const Icon(Icons.group),
                title: const Text('Manage Memberships'),
                onTap: () {
                  Navigator.of(context).pop(); // close the drawer
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ManageMembershipsPage(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.amp_stories_rounded),
                title: const Text('Manage Events'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ManageEventsPage()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.rate_review),
                title: const Text('Review Feedbacks'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ReviewFeedbackPage()),
                  );
                },
              ),
               ListTile(
                leading: const Icon(Icons.adf_scanner_rounded),
                title: const Text('Add Documents'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const UploadDocumentPage()),
                  );
                },
              ),
               ListTile(
                    leading: const Icon(Icons.meeting_room),
                    title: const Text('Meetings'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MeetingsPage(),
                        ),
                      );
                    },
                  ),
            ],
const Divider(),  

            ListTile(
              leading: const Icon(Icons.apartment_rounded ),
              title: const Text('Clubs'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ClubsPage()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.event),
              title: const Text('Events'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const EventsPage()),
                );
              },
            ),
            
            ListTile(
              leading: const Icon(Icons.feedback),
              title: const Text('Feedback & Suggestions'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const FeedbackPage()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.archive_rounded),
              title: const Text('Club Documents'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const DocumentGalleryPage()),
                );
              },
            ),
           ListTile(
          leading: const Icon(Icons.assignment_ind_rounded),
          title: const Text('Club Contacts'),
          onTap: () {
          final uid = Supabase.instance.client.auth.currentUser!.id;
          Navigator.pop(context);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ContactsPage(
                currentUserId: uid,
              ),
            ),
          );
        },
      ),

            if (_showElectionLink)
            ListTile(
              leading: const Icon(Icons.person_add_alt_1),
              title: const Text('Self Nomination'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const NominatePage()),
                );
              },
            ),
            if (_showVotingLink)
            ListTile(
              leading: const Icon(Icons.how_to_vote),
              title: const Text('Vote in Elections'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const VotePage()),
                );
              },
            ),
                  if (currentUser != null)
                    ListTile(
                      leading: const Icon(Icons.chat_bubble_outline),
                      title: const Text('Conversations'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ConversationsPage(currentUserId: currentUser.id),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Logout'),
              onTap: () {
                Supabase.instance.client.auth.signOut();
                Navigator.of(context).popUntil((r) => r.isFirst);
              },
            ),
          ],
        ),
      ),
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        title: const Text('Dashboard', style: TextStyle(color: Colors.white)),
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: CircleAvatar(
              radius: 18,
              backgroundColor: kPrimaryLightColor,
              backgroundImage: _avatarUrl != null ? NetworkImage(_avatarUrl!) : null,
              child: _avatarUrl == null
                  ? Text(
                      (_userName?.substring(0, 1).toUpperCase() ?? '?'),
                      style: const TextStyle(color: Colors.white),
                    )
                  : null,
            ),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline, color: Colors.white),
            onPressed: () {
              final currentUser = Supabase.instance.client.auth.currentUser;
              if (currentUser != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ConversationsPage(currentUserId: currentUser.id),
                  ),
                );
              }
            },
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: () async {
                  if (_clubId != null) await _initClubAndCounts();
                },
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    SizedBox(
                      height: 340,
                      child: _buildGaugeCard(
                          _memberCount, maxCount, 'Members'),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 340,
                      child: _buildGaugeCard(
                          _eventCount, maxCount, 'Events'),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 340,
                      child: _buildGaugeCard(
                          _announcementCount, maxCount, 'Announcements'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
