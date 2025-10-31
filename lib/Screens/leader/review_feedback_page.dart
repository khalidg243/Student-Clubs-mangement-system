import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/constants.dart'; // for kPrimaryColor, kPrimaryLightColor, alternateColor

class ReviewFeedbackPage extends StatefulWidget {
  const ReviewFeedbackPage({super.key});

  @override
  State<ReviewFeedbackPage> createState() => _ReviewFeedbackPageState();
}

class _ReviewFeedbackPageState extends State<ReviewFeedbackPage> {
  final _supabase = Supabase.instance.client;

  /// Fetch all pending items of the given `type` ('feedback' or 'complaint'),
  /// attaching `user_name` & `profile_picture` from the `users` table.
  Future<List<Map<String, dynamic>>> _fetchPending(String type) async {
  final user = _supabase.auth.currentUser;
  if (user == null) {
    // Not signed in → no feedback to show
    return [];
  }

  // ── First: find which club_id this user is a leader of ──
  final leaderRows = await _supabase
      .from('club_membership')
      .select('club_id')
      .eq('user_id', user.id)
      .eq('is_leader', true)
      .maybeSingle(); // returns a Map or null

  if (leaderRows == null) {
    // User isn't a leader of any club → return empty list
    return [];
  }

  final leaderClubId = leaderRows['club_id'] as int?;

  if (leaderClubId == null) {
    // Safety check: no valid club_id found
    return [];
  }

  // ── Now fetch only "pending" feedback/complaints for that club_id ──
  final response = await _supabase
    .from('feedback')
    .select('id, content, created_at, user_id')
    .eq('status', 'pending')
    .eq('type', type)
    .eq('club_id', leaderClubId)         // ◀ add this filter
    .order('created_at', ascending: false) as List;

  final items = response
    .cast<Map<String, dynamic>>()
    .map((e) => Map<String, dynamic>.from(e))
    .toList();

  // ── Next, pull user names & pics just like before ──
  final userIds = items
    .where((m) => m['user_id'] != null)
    .map((m) => m['user_id'] as String)
    .toSet()
    .toList();

  final namesById = <String, String>{};
  final picsById = <String, String?>{};

  if (userIds.isNotEmpty) {
    final usersResponse = await _supabase
      .from('users')
      .select('id, name, profile_picture')
      .in_('id', userIds) as List;

    for (final u in usersResponse.cast<Map<String, dynamic>>()) {
      final uid = u['id'] as String;
      final name = (u['name'] as String?)?.trim();
      namesById[uid] = (name?.isNotEmpty ?? false) ? name! : 'User';
      picsById[uid] = u['profile_picture'] as String?;
    }
  }

  for (final item in items) {
    final uid = item['user_id'] as String?;
    item['user_name'] = uid != null ? (namesById[uid] ?? 'User') : 'Guest';
    item['profile_picture'] = uid != null ? picsById[uid] : null;
  }

  return items;
}
  /// Mark the given record as reviewed, show confirmation, and refresh the list.
  Future<void> _markReviewed(String id) async {
    try {
      await _supabase
        .from('feedback')
        .update({'status': 'reviewed'})
        .eq('id', id);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Marked as reviewed')),
      );
      setState(() {});
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: \$error')),
      );
    }
  }

  Widget _buildTab(String type) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _fetchPending(type),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(child: Text('Error: \${snap.error}'));
        }

        final items = snap.data ?? [];
        if (items.isEmpty) {
          return const Center(child: Text('No pending items.'));
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final m = items[i];
            final content = m['content'] as String? ?? '';
            final created = DateTime.parse(m['created_at'] as String).toLocal();
            final userName = m['user_name'] as String;
            final profileUrl = m['profile_picture'] as String?;

            final dateStr =
                '${created.day}/${created.month}/${created.year} '
                '${created.hour.toString().padLeft(2, '0')}:'
                '${created.minute.toString().padLeft(2, '0')}';

            return Card(
              elevation: 2,
              margin: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: profileUrl != null && profileUrl.isNotEmpty
                    ? CircleAvatar(
                        radius: 20,
                        backgroundImage: NetworkImage(profileUrl),
                      )
                    : CircleAvatar(
                        radius: 20,
                        backgroundColor: kPrimaryLightColor,
                        foregroundColor: kPrimaryColor,
                        child: Text(
                          userName.isNotEmpty ? userName[0] : '?',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                title: Text(
                  userName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  dateStr,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
                childrenPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(content),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => _markReviewed(m['id'] as String),
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Mark Reviewed'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimaryColor,
                      foregroundColor: alternateColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(color: alternateColor),
          title: const Text(
            'Review Feedback & Complaints',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: kPrimaryColor,
          bottom: const TabBar(
            indicatorColor: kPrimaryLightColor,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(text: 'Feedback'),
              Tab(text: 'Complaints'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildTab('feedback'),
            _buildTab('complaint'),
          ],
        ),
      ),
    );
  }
}