// lib/Screens/director/posts.dart

import 'package:digital_club_mangement/Screens/chat/chats.dart';
import 'package:digital_club_mangement/Screens/director/clubs.dart';
import 'package:digital_club_mangement/Screens/director/director_dashboard.dart';
import 'package:digital_club_mangement/Screens/director/elections_management_page.dart';
import 'package:digital_club_mangement/Screens/director/meetings_page.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Provider;
import 'package:digital_club_mangement/components/theme_toggle.dart';

import '../../constants.dart';
import 'package:digital_club_mangement/Screens/feed/feed_page.dart';          // for PostCard
import 'package:digital_club_mangement/Screens/feed/add_post.dart';           // for ComposePostPage
import 'package:digital_club_mangement/Screens/profile/profile_screen.dart';
import 'package:digital_club_mangement/Screens/director/events.dart';           // DirectorEventsScreen
import 'package:digital_club_mangement/state/feed_state.dart';

class DirectorPostsPage extends StatefulWidget {
  const DirectorPostsPage({super.key});

  @override
  // ignore: library_private_types_in_public_api
  _DirectorPostsPageState createState() => _DirectorPostsPageState();
}

class _DirectorPostsPageState extends State<DirectorPostsPage> {
  String? _avatarUrl;
  String? _userName;

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  Future<void> _loadAvatar() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    final data = await Supabase.instance.client
        .from('users')
        .select<Map<String, dynamic>>('name, profile_picture')
        .eq('id', user.id)
        .maybeSingle();
    setState(() {
      _avatarUrl = data['profile_picture'] as String?;
      _userName  = data['name']           as String?;
    });
    }


  @override
  Widget build(BuildContext context) {
    final feedState = Provider.of<FeedState>(context);
    final posts     = feedState.posts;
    final user      = Supabase.instance.client.auth.currentUser;
    final currentUser = Supabase.instance.client.auth.currentUser;


    return Scaffold(
      // ── Same Drawer as Dashboard ──
     drawer: Drawer(
  child: Column(
    children: [
      // 1) Full-width header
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
                  backgroundImage: _avatarUrl != null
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
                    leading: const Icon(Icons.dashboard),
                    title: const Text('Dashboard'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const DirectorDashboard()),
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


      // ── AppBar ──
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        title: const Text('Announcements', style: TextStyle(color: Colors.white)),
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: CircleAvatar(
              radius: 18,
              backgroundColor: kPrimaryLightColor,
              backgroundImage:
                  _avatarUrl != null ? NetworkImage(_avatarUrl!) : null,
              child: _avatarUrl == null
                  ? Text(
                      (user?.email?.substring(0,1).toUpperCase() ?? '?'),
                      style: const TextStyle(color: Colors.white),
                    )
                  : null,
            ),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
      ),

      // ── Body: pull-to-refresh + list of posts ──
      body: RefreshIndicator(
        color: kPrimaryLightColor,
        onRefresh: feedState.fetchPosts,
        child: feedState.isLoading
            ? Center(child: CircularProgressIndicator(color: kPrimaryLightColor))
            : posts.isEmpty
                ? const Center(child: Text('No posts yet! Pull to refresh.'))
                : ListView.builder(
                    itemCount: posts.length,
                    itemBuilder: (context, i) => PostCard(post: posts[i]),
                  ),
      ),

      // ── Always-visible FAB for directors ──
      floatingActionButton: FloatingActionButton(
        backgroundColor: kPrimaryColor,
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ComposePostPage()),
          );
        },
        tooltip: 'Add Post',
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
