// lib/screens/director/meetings_page.dart

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:digital_club_mangement/constants.dart';

class MeetingsPage extends StatefulWidget {
  const MeetingsPage({super.key});

  @override
  State<MeetingsPage> createState() => _MeetingsPageState();
}

class _MeetingsPageState extends State<MeetingsPage> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;

  String? _userRole;            // "director" or "student"
  String? _userId;
  bool _isLeader = false;       // true if the user is a club leader
  List<int> _leaderClubIds = []; // which clubs this user leads

  List<Map<String, dynamic>> _meetings = [];

  @override
  void initState() {
    super.initState();
    _loadUserRoleAndMeetings();
  }

  Future<void> _loadUserRoleAndMeetings() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    _userId = user.id;

    // ── 1) Fetch role (director/student) from users table ──
    try {
      final res = await _supabase
          .from('users')
          .select('role')
          .eq('id', _userId)
          .single() as Map<String, dynamic>?;
      _userRole = res?['role'] as String?;
    } catch (e) {
      _userRole = null;
    }

    // ── 2) Check club_membership to see if this user is a leader anywhere ──
    try {
      final rows = await _supabase
          .from('club_membership')
          .select('club_id')
          .eq('user_id', _userId)
          .eq('is_leader', true)
          .eq('type', 'accepted') as List<dynamic>;

      _leaderClubIds = rows.map((r) => (r['club_id'] as num).toInt()).toList();
      _isLeader = _leaderClubIds.isNotEmpty;
    } catch (e) {
      _isLeader = false;
    }

    // ── 3) Now fetch meetings according to role/leader status ──
    await _fetchMeetings();

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _fetchMeetings() async {
    if (_userId == null) {
      _meetings = [];
      return;
    }

    try {
      // Base query on "meetings" with joined event+club names
      var builder = _supabase.from('meetings').select(r'''
        id,
        meeting_time,
        status,
        event:events(title),
        club:clubs(name),
        requested_by,
        leader_id,
        club_id
      ''');

      if (_userRole == 'director') {
        // Directors see only their own requests
        builder = builder.filter('requested_by', 'eq', _userId!);
      }
      else if (_isLeader) {
        // Leaders see only meetings where they are assigned as leader_id
        builder = builder.filter('leader_id', 'eq', _userId!);
      }
      else {
        // Neither director nor club-leader → show no records
        _meetings = [];
        return;
      }

      final data = await builder.order('meeting_time', ascending: false);
      _meetings = (data as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Error fetching meetings: $e');
      _meetings = [];
    }
  }

  Future<void> _deleteMeeting(String meetingId) async {
  try {
    // 1️⃣ Delete the meeting row (use `filter(..., 'eq', ...)` instead of `.eq(...)`):
    await _supabase
        .from('meetings')
        .delete()
        .filter('id', 'eq', meetingId);

    // 2️⃣ After the `await`, guard against using context if this widget was disposed:
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Meeting deleted')));

    // 3️⃣ Refresh the list of meetings:
    await _fetchMeetings();
    if (!mounted) return;
    setState(() {});
  } catch (e) {
    debugPrint('Error deleting meeting: $e');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed to delete: $e')),
    );
  }
}

Future<void> _editMeeting(
    Map<String, dynamic> meeting,
    BuildContext dialogContext,
  ) async {
  final meetingId = meeting['id'] as String;
  final currentStatus = meeting['status'] as String? ?? 'pending';
  DateTime initialDate =
      DateTime.parse(meeting['meeting_time'] as String).toLocal();
  String newStatus = currentStatus;

  // 1️⃣ Pick a new date:
  final DateTime? pickedDate = await showDatePicker(
    context: dialogContext,
    initialDate: initialDate,
    firstDate: DateTime.now().subtract(const Duration(days: 1)),
    lastDate: DateTime.now().add(const Duration(days: 365)),
  );
  if (pickedDate == null) return;

  // 2️⃣ Pick a new time:
  final TimeOfDay? pickedTime = await showTimePicker(
    // ignore: use_build_context_synchronously
    context: dialogContext,
    initialTime: TimeOfDay.fromDateTime(initialDate),
  );
  if (pickedTime == null) return;

  // 3️⃣ Combine into new UTC:
  final newDateTimeUtc = DateTime(
    pickedDate.year,
    pickedDate.month,
    pickedDate.day,
    pickedTime.hour,
    pickedTime.minute,
  ).toUtc();

  // 4️⃣ Optionally, allow changing status:
  String? chosenStatus = await showDialog<String>(
    // ignore: use_build_context_synchronously
    context: dialogContext,
    builder: (ctx) => SimpleDialog(
      title: const Text('Change status?'),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, currentStatus),
          child: Text(
            'Keep as "$currentStatus"',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ),
        const Divider(),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, 'pending'),
          child: const Text('pending'),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, 'confirmed'),
          child: const Text('confirmed'),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, 'declined'),
          child: const Text('declined'),
        ),
      ],
    ),
  );
  if (chosenStatus != null) {
    newStatus = chosenStatus;
  }

  // 5️⃣ Update the row in Supabase:
  try {
    await _supabase
        .from('meetings')
        .update({
          'meeting_time': newDateTimeUtc.toIso8601String(),
          'status': newStatus,
        })
        .eq('id', meetingId);

    // Only use `context` if still mounted:
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Meeting updated')),
    );

    await _fetchMeetings();
    if (!mounted) return;
    setState(() {});
  } catch (e) {
    debugPrint('Error updating meeting: $e');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed to update: $e')),
    );
  }
}


  Widget _buildMeetingCard(Map<String, dynamic> m) {
    final meetingId = m['id'] as String;
    final rawTime = m['meeting_time'] as String;
    final localTime = DateTime.parse(rawTime).toLocal();
    final formattedTime =
        DateFormat.yMMMMd().add_jm().format(localTime);

    // event and club are joined fields if your Supabase relationships exist:
    final eventTitle = (m['event'] as Map<String, dynamic>?)?['title']
        as String? ?? '—';
    final clubName = (m['club'] as Map<String, dynamic>?)?['name']
        as String? ?? '—';
    final status = m['status'] as String? ?? 'pending';

    final isDirector = _userRole == 'director';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 2,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12)),
      child: ExpansionTile(
        tilePadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          radius: 20,
          backgroundColor: kPrimaryLightColor,
          foregroundColor: kPrimaryColor,
          child: Text(
            eventTitle.isNotEmpty
                ? eventTitle[0].toUpperCase()
                : '?',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(
          eventTitle,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '$clubName • $formattedTime',
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        ),
        childrenPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Status: $status',
                style: const TextStyle(fontSize: 14),
              ),
              if (isDirector) ...[
                // Director sees Edit/Delete buttons
                IconButton(
                  icon: const Icon(Icons.edit, color: kPrimaryColor),
                  onPressed: () =>
                      _editMeeting(m, context),
                ),
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.redAccent),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Delete Meeting?'),
                        content: const Text(
                            'Are you sure you want to delete this meeting?'),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.of(ctx).pop(),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              _deleteMeeting(meetingId);
                            },
                            child: const Text(
                              'Delete',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(color: alternateColor),
        title: const Text(
          'My Scheduled Meetings',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: kPrimaryColor,
      ),
      body: _meetings.isEmpty
          ? const Center(child: Text('No meetings to show.'))
          : RefreshIndicator(
              color: kPrimaryLightColor,
              onRefresh: () async {
                await _fetchMeetings();
                if (mounted) setState(() {});
              },
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(top: 8),
                itemCount: _meetings.length,
                itemBuilder: (ctx, i) =>
                    _buildMeetingCard(_meetings[i]),
              ),
            ),
    );
  }
}
