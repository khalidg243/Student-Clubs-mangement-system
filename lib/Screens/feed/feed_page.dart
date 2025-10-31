// lib/Screens/feed/feed_page.dart

// lib/Screens/feed/feed_page.dart

import 'package:digital_club_mangement/Screens/chat/chats.dart';
import 'package:digital_club_mangement/Screens/contacts/contacts_page.dart';
import 'package:digital_club_mangement/Screens/director/meetings_page.dart';
import 'package:digital_club_mangement/Screens/elections/nomination_page.dart';
import 'package:digital_club_mangement/Screens/elections/vote_page.dart';
import 'package:digital_club_mangement/Screens/events/events_page.dart';
import 'package:digital_club_mangement/Screens/feedback/feedback_page.dart';
import 'package:digital_club_mangement/Screens/leader/add_document.dart';
import 'package:digital_club_mangement/Screens/leader/manage_events';
import 'package:digital_club_mangement/Screens/leader/manage_memberships.dart';
import 'package:digital_club_mangement/Screens/leader/review_feedback_page.dart';
import 'package:digital_club_mangement/Screens/student/clubs.dart';
import 'package:digital_club_mangement/club_documents/view_docs.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Provider;
import 'package:digital_club_mangement/constants.dart';
import 'package:digital_club_mangement/models/post.dart';
import 'package:digital_club_mangement/models/poll.dart';
import 'package:digital_club_mangement/models/poll_option.dart';
import 'package:digital_club_mangement/state/feed_state.dart';
import 'package:digital_club_mangement/Screens/feed/add_post.dart';
import 'package:digital_club_mangement/Screens/profile/profile_screen.dart';
import 'package:digital_club_mangement/Screens/leader/leader_dashboard.dart';
import 'package:digital_club_mangement/components/theme_toggle.dart';

class FeedPage extends StatefulWidget {
  const FeedPage({super.key});

  @override
  FeedPageState createState() => FeedPageState();
}

class FeedPageState extends State<FeedPage> {
  String? _avatarUrl;
  String? _userName;
  bool _isLeader = false; // Now correctly used
  bool _showElectionLink = false;
  bool _showVotingLink = false;

  


  @override
  void initState() {
    super.initState();
    _loadAvatar();
    _checkIfLeader();
    _checkActiveElection();
    _checkActiveVoting();  // ← add this here

 WidgetsBinding.instance.addPostFrameCallback((_) {
    context.read<FeedState>().fetchPosts();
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
      _userName = data['name'] as String?;
    });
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




  @override
  Widget build(BuildContext context) {
    final feedState = Provider.of<FeedState>(context);
    final posts = feedState.posts;
    final user = Supabase.instance.client.auth.currentUser;
    final currentUser = Supabase.instance.client.auth.currentUser;

    return Scaffold(
     drawer: Drawer(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // ── 1) Full-width kPrimaryColor header ──
      Container(
        color: kPrimaryColor,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: kPrimaryLightColor,
                  backgroundImage:
                      _avatarUrl != null ? NetworkImage(_avatarUrl!) : null,
                  child: _avatarUrl == null
                      ? Text(
                          (_userName?.substring(0, 1).toUpperCase() ?? '?'),
                          style: const TextStyle(color: Colors.white),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _userName ?? user?.email ?? 'Profile',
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

      // ── 2) Scrollable menu items ──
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
           const Divider(),  
            if (_isLeader) ...[
              ListTile(
                leading: const Icon(Icons.dashboard),
                title: const Text('Dashboard'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const LeaderDashboard()),
                  );
                },
              ),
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
                    ),// … any other items …
              ],
            ),
          ),

      const Divider(height: 1),

      // ── 3) Logout pinned to the bottom ──
     ListTile(
  leading: const Icon(Icons.logout),
  title: const Text('Logout'),
  onTap: () async {
    final nav = Navigator.of(context);
    nav.pop();                              // close drawer
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;                   // guard
    nav.popUntil((r) => r.isFirst);         // back to login
  },
),

    ],
  ),
),

      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        title: const Text('Announcements', style: TextStyle(color: Colors.white)),
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: CircleAvatar(
              radius: 18,
              backgroundColor: kPrimaryLightColor,
              backgroundImage: _avatarUrl != null ? NetworkImage(_avatarUrl!) : null,
              child: _avatarUrl == null
                  ? Text(
                      (user?.email?.substring(0, 1).toUpperCase() ?? '?'),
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
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ConversationsPage(
                    currentUserId: Supabase.instance.client.auth.currentUser?.id ?? '',
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: kPrimaryLightColor,
        onRefresh: feedState.fetchPosts,
        child: feedState.isLoading
            ? Center(
                child: CircularProgressIndicator(color: kPrimaryLightColor),
              )
            : posts.isEmpty
                ? const Center(child: Text('No posts yet! Pull to refresh.'))
                : ListView.builder(
                    itemCount: posts.length,
                    itemBuilder: (context, i) => PostCard(post: posts[i]),
                  ),
      ),
      floatingActionButton: _isLeader
          ? FloatingActionButton(
              backgroundColor: kPrimaryColor,
              onPressed: () {
                try {
                  debugPrint('➕ FAB pressed in FeedPage');
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (newCtx) {
                        debugPrint('🔨 Now building ComposePostPage');
                        return const ComposePostPage();
                      },
                    ),
                  );
                } catch (e) {
                  debugPrint('Error navigating to ComposePostPage: $e');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to navigate: $e')),
                  );
                }
              },
              tooltip: 'Add Post',
              child: Icon(Icons.add, color: alternateColor),
            )
          : null,
    );
  }
}



class PostCard extends StatelessWidget {
  final Post post;
  const PostCard({super.key, required this.post});

  Future<String?> _fetchClubName(int clubId) async {
    final resp = await Supabase.instance.client
      .from('clubs')
      .select('name')
      .eq('id', clubId)
      .maybeSingle();
    return resp == null ? null : resp['name'] as String?;
  }


  String _formatTimestamp(DateTime timestamp) {
    return "${timestamp.hour}:${timestamp.minute.toString().padLeft(2, '0')}";
  }

@override
Widget build(BuildContext context) {
  final theme = Theme.of(context);
  final userName       = post.userName;
  final profilePicture = post.userProfilePicture;
  final postTime       = _formatTimestamp(post.createdAt);

  return Stack(
    children: [
      // ── The card itself ──
      Card(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          // bump the top padding so the bubble never overlaps the content
          padding: const EdgeInsets.fromLTRB(10, 32, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ──
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: theme.colorScheme.primary,
                    backgroundImage: profilePicture != null
                        ? NetworkImage(profilePicture)
                        : null,
                    child: profilePicture == null
                        ? Text(
                            userName.isNotEmpty
                                ? userName[0].toUpperCase()
                                : '?',
                            style: TextStyle(color: theme.colorScheme.onPrimary),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      userName,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  Text(
                    postTime,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),
              // ── Body ──
              if (!post.isPoll)
                Text(
                  post.content,
                  style: TextStyle(
                    fontSize: 14,
                    color: theme.colorScheme.onSurface,
                  ),
                ),

              if (post.mediaUrls.isNotEmpty) ...[
                const SizedBox(height: 8),
                _buildMediaLayout(context, post.mediaUrls),
              ],

              if (post.isPoll) PollSection(post: post),
            ],
          ),
        ),
      ),

      // ── Club Name bubble ──
// ── Club Name bubble ──
if (post.clubId == 0) 
  Positioned(
    top: 8,
    right: 8,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'ALL',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.primary,
        ),
      ),
    ),
  )
else
  FutureBuilder<String?>(
    future: _fetchClubName(post.clubId),
    builder: (ctx, snap) {
      final name = snap.data ?? '';
      return Positioned(
        top: 8,
        right: 8,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            name,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
        ),
      );
    },
  ),


    ],
  );
}



  Widget _buildMediaLayout(BuildContext context, List<String> urls) {
    final count = urls.length;
    const galleryHeight = 200.0;

    if (count == 1) {
      return _mediaItem(context, urls[0],
          width: double.infinity, height: galleryHeight);
    } else if (count == 2) {
      return SizedBox(
        height: galleryHeight,
        child: Row(
          children: [
            Expanded(child: _mediaItem(context, urls[0])),
            const SizedBox(width: 8),
            Expanded(child: _mediaItem(context, urls[1])),
          ],
        ),
      );
    } else if (count == 3) {
      return SizedBox(
        height: galleryHeight,
        child: Row(
          children: [
            Expanded(flex: 2, child: _mediaItem(context, urls[0])),
            const SizedBox(width: 8),
            Expanded(
              flex: 1,
              child: Column(
                children: [
                  Expanded(child: _mediaItem(context, urls[1])),
                  const SizedBox(height: 8),
                  Expanded(child: _mediaItem(context, urls[2])),
                ],
              ),
            ),
          ],
        ),
      );
    } else {
      // 4 or more: show first 4 in 2×2 grid
      final show = urls.take(4).toList();
      return SizedBox(
        height: galleryHeight,
        child: GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: show.map((url) => _mediaItem(context, url)).toList(),
        ),
      );
    }
  }

  Widget _mediaItem(BuildContext context, String url,
      {double? width, double? height}) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ImagePreviewPage(imageUrl: url),
        ),
      ),
      child: Hero(
        tag: url,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            url,
            width: width,
            height: height,
            fit: BoxFit.cover,
            loadingBuilder: (ctx, child, progress) =>
    progress == null
      ? child
      : SizedBox(
          width: width,
          height: height,
          child: Center(
            child: CircularProgressIndicator(
              color: kPrimaryLightColor,  // ← your custom color
            ),
          ),
        ),

            errorBuilder: (ctx, _, __) => SizedBox(
              width: width,
              height: height,
              child: const Center(child: Icon(Icons.broken_image)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen preview with pinch/zoom
class ImagePreviewPage extends StatelessWidget {
  final String imageUrl;
  const ImagePreviewPage({super.key, required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
      ),
      body: Center(
        child: Hero(
          tag: imageUrl,
          child: InteractiveViewer(
            child: Image.network(imageUrl),
          ),
        ),
      ),
    );
  }
}




/// ---- replace your old PollSection with this ----
class PollSection extends StatefulWidget {
  final Post post;
  const PollSection({super.key, required this.post});

  @override
  State<PollSection> createState() => _PollSectionState();
}

class _PollSectionState extends State<PollSection> {
  late Future<Map<String, dynamic>?> _pollFuture;
  bool? _hasVoted; // null = not yet checked

  @override
  void initState() {
    super.initState();
    _pollFuture = _fetchPollData();
  }

  Future<Map<String, dynamic>?> _fetchPollData() async {
    final feedState = context.read<FeedState>();
    final poll = await feedState.fetchPoll(widget.post.id);
    if (poll == null) return null;
    final options = await feedState.fetchPollOptions(poll.id);
    return {'poll': poll, 'options': options};
  }

  /// Once we know the poll id, check if the user has already voted.
  Future<void> _checkVoted(String pollId) async {
    final voted = await context.read<FeedState>().hasUserVoted(pollId);
    if (!mounted) return;
    setState(() => _hasVoted = voted);
  }

  Future<void> _voteOnOption(String optionId) async {
    await context.read<FeedState>().voteOnOption(optionId);
    // after voting, disable further taps and refresh
    setState(() {
      _hasVoted = true;
      _pollFuture = _fetchPollData();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<Map<String, dynamic>?>(
      future: _pollFuture,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError || snap.data == null) {
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              "Error loading poll: ${snap.error ?? 'not found'}",
              style: TextStyle(color: theme.colorScheme.error),
            ),
          );
        }

        final poll = snap.data!['poll'] as Poll;
        final options = snap.data!['options'] as List<PollOption>;

        // trigger the has-voted check only once
        if (_hasVoted == null) {
          _checkVoted(poll.id);
        }

        final totalVotes =
            options.fold<int>(0, (sum, o) => sum + o.voteCount);

        return Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.poll_outlined,
                      color: theme.colorScheme.primary, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    "Poll",
                    style: TextStyle(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (poll.question != widget.post.content)
                Text(
                  poll.question,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              if (poll.expiresAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    "Ends at: ${poll.expiresAt}",
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                    ),
                  ),
                ),
              const SizedBox(height: 8),

              // each option row
              ...options.map((opt) {
                final ratio = totalVotes == 0
                    ? 0.0
                    : opt.voteCount / totalVotes;
                final disabled = _hasVoted == true;
                return InkWell(
                  onTap:
                      disabled ? null : () => _voteOnOption(opt.id),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        vertical: 6, horizontal: 8),
                    decoration: BoxDecoration(
                      color: disabled
                          ? theme.colorScheme.surface.withOpacity(0.3)
                          : theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(4),
                      border:
                          Border.all(color: theme.colorScheme.onSurface.withOpacity(0.1)),
                    ),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(opt.optionText,
                            style:
                                TextStyle(
                                    fontSize: 14,
                                    color: theme.colorScheme.onSurface)),
                        const SizedBox(height: 4),
                        if (_hasVoted == true) ...[
                          ClipRRect(
                            borderRadius:
                                BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 6,
                              backgroundColor:
                                  theme.colorScheme.onSurface.withOpacity(0.1),
                              valueColor:
                                  AlwaysStoppedAnimation(theme.colorScheme.primary),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text("${(ratio * 100).round()}%",
                              style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.onSurface.withOpacity(0.6))),
                        ],
                      ],
                    ),
                  ),
                );
              }),

              const SizedBox(height: 8),
              Text("$totalVotes vote${totalVotes == 1 ? '' : 's'}",
                  style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurface.withOpacity(0.6))),
            ],
          ),
        );
      },
    );
  }
}


 