// lib/screens/director/director_dashboard.dart

import 'package:digital_club_mangement/Screens/director/elections_management_page.dart';
import 'package:digital_club_mangement/Screens/director/meetings_page.dart';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:digital_club_mangement/Screens/profile/profile_screen.dart';
import 'package:digital_club_mangement/Screens/director/clubs.dart';
import 'package:digital_club_mangement/Screens/director/events.dart';
import 'package:digital_club_mangement/Screens/director/posts.dart';
import 'package:digital_club_mangement/Screens/chat/chats.dart';
import 'package:digital_club_mangement/components/theme_toggle.dart';

class DirectorDashboard extends StatefulWidget {
  const DirectorDashboard({super.key});

  @override
  State<DirectorDashboard> createState() => _DirectorDashboardState();
}

class _DirectorDashboardState extends State<DirectorDashboard> {
  int _userCount  = 0;
  int _clubCount  = 0;
  int _eventCount = 0;
  int _pollCount  = 0;
  bool _loading   = true;

  String? _avatarUrl;
  String? _userName;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _fetchAllCounts();
  }

  Future<void> _loadProfile() async {
    final u = Supabase.instance.client.auth.currentUser;
    if (u == null) return;
    final data = await Supabase.instance.client
        .from('users')
        .select<Map<String, dynamic>>('name, profile_picture')
        .eq('id', u.id)
        .maybeSingle();
    setState(() {
      _avatarUrl = (data)['profile_picture'] as String?;
      _userName  = (data)['name']           as String?;
    });
  }

  Future<void> _fetchAllCounts() async {
    setState(() => _loading = true);
    final c = Supabase.instance.client;
    try {
      final users  = await c.from('users').select<List<dynamic>>('id');
      final clubs  = await c.from('clubs').select<List<dynamic>>('id');
      final events = await c.from('events').select<List<dynamic>>('id');
      final polls  = await c.from('polls').select<List<dynamic>>('id');
      await Future.delayed(const Duration(milliseconds: 300));
      setState(() {
        _userCount  = users.length;
        _clubCount  = clubs.length;
        _eventCount = events.length;
        _pollCount  = polls.length;
        _loading    = false;
      });
    } catch (err) {
      debugPrint('Error fetching counts: $err');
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
    final maxCount = [_userCount, _clubCount, _eventCount, _pollCount]
        .fold(1, (prev, next) => next > prev ? next : prev);

    final currentUser = Supabase.instance.client.auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        title: const Text('Director Dashboard', style: TextStyle(color: Colors.white)),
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
      ),
      drawer: Drawer(
        child: Column(
          children: [
            // 1) Full-width header
            Container(
              color: kPrimaryColor,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 12),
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
                          _userName ?? 'Director',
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

            // 2) Scrollable menu
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  ListTile(
                    leading: const Icon(Icons.person),
                    title: const Text('View Profile'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const ProfileScreen()),
                      );
                    },
                  ),
                 
                  ListTile(
                    leading: const Icon(Icons.group),
                    title: const Text('Clubs'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const DirectorClubsPage()),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.event),
                    title: const Text('Events'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const DirectorEventsScreen()),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.post_add),
                    title: const Text('Announcements'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const DirectorPostsPage()),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.how_to_vote),
                    title: const Text('Manage Elections'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ElectionsManagementPage(),
                        ),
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
                  // ← HERE is our new Conversations tile
                  if (currentUser != null)
                    ListTile(
                      leading: const Icon(Icons.chat_bubble_outline),
                      title: const Text('Conversations'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ConversationsPage(
                              currentUserId: currentUser.id,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),

            // 3) Divider + Logout pinned to bottom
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

      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _fetchAllCounts,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    SizedBox(
                      height: 340,
                      child: _buildGaugeCard(
                          _userCount, maxCount, 'Users'),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 340,
                      child: _buildGaugeCard(
                          _clubCount, maxCount, 'Clubs'),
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
                          _pollCount, maxCount, 'Polls'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
