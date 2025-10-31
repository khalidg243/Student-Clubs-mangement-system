import 'package:digital_club_mangement/Screens/leader/add_event.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:url_launcher/url_launcher.dart';


typedef StatusChangedCallback = void Function(String newStatus);

class EventDetailPage extends StatefulWidget {
  final Map<String, dynamic> eventData;
  final StatusChangedCallback onStatusChanged;

  const EventDetailPage({
    super.key,
    required this.eventData,
    required this.onStatusChanged,
  });

  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<EventDetailPage> {
  late Map<String, dynamic> _event;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    // Clone the passed-in data so we can edit locally (if needed)
    _event = Map.from(widget.eventData);
  }

/// Copied from DocumentGalleryPage:
Future<void> _download(String url) async {
  final uri = Uri.parse(url);
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open file')),
    );
  }
}


  Future<void> _updateEventStatus(String newStatus) async {
    final eventId = _event['id'] as String;
    setState(() => _isSaving = true);

    try {
      await Supabase.instance.client
          .from('events')
          .update({'status': newStatus})
          .eq('id', eventId);

      // Let the parent know so it can refresh its list:
      widget.onStatusChanged(newStatus);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Status changed to \"$newStatus\".")),
      );
      setState(() {
        _event['status'] = newStatus;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to update status: $e")),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _editEvent() async {
    // ➊ Push AddEventScreen in “edit” mode
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddEventScreen(
          eventData: _event, // pass the full Map<String,dynamic> here
          isEditing: true,
        ),
      ),
    );

    // ➋ If AddEventScreen returned “true” (i.e. it saved/updated successfully),
    //    let parent know (via onStatusChanged) so that any list can refresh.
    // Also, refresh _event data if it was updated
    if (result == true) {
      // Re-fetch the event data to ensure the latest details, including uploaded_urls and event_poster, are displayed
      try {
        final updatedEvent = await Supabase.instance.client
            .from('events')
            .select('*')
            .eq('id', _event['id'])
            .single();
        setState(() {
          _event = Map.from(updatedEvent);
        });
      } catch (e) {
        debugPrint('Error fetching updated event data: $e');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to refresh event details.")),
        );
      }
      widget.onStatusChanged(_event['status'] as String);
    }
  }

  Future<void> _scheduleMeeting() async {
    final supabase = Supabase.instance.client;
    final currentUser = supabase.auth.currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("You must be signed in.")),
      );
      return;
    }

    // 1️⃣ Fetch “club” (text) and “id” from the cloned _event map
    final clubId = _event['club']; // this is a text field in your table
    final eventId = _event['id'] as String?;
    if (clubId == null || eventId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Invalid event data.")),
      );
      return;
    }

    // 2️⃣ Look up the leader(s) of that club
    final leaderRows = await supabase
        .from('club_membership')
        .select('user_id')
        .eq('club_id', clubId)
        .eq('is_leader', true)
        .eq('type', 'accepted'); // No 'as List<dynamic>' needed here, `select` returns List<Map<String, dynamic>> by default

    if (!mounted) return;
    if (leaderRows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No club leader found.")),
      );
      return;
    }
    final leaderId = leaderRows.first['user_id'] as String;

    // 3️⃣ Ask the director for a date
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (!mounted) return;
    if (pickedDate == null) return;

    // 4️⃣ Ask for a time
    final TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (!mounted) return;
    if (pickedTime == null) return;

    // 5️⃣ Combine into UTC
    final meetingDateTime = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    ).toUtc();

    // 6️⃣ Insert into meetings
    final List<Map<String, dynamic>> meetingRes = await supabase.from('meetings').insert({
      'event_id': eventId,
      'club_id': clubId,
      'meeting_time': meetingDateTime.toIso8601String(),
      'leader_id': leaderId,
      'requested_by': currentUser.id,
      'status': 'pending',
    }).select('id'); // Use select to get the inserted row's id

    if (!mounted) return;
    if (meetingRes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to create meeting.")),
      );
      return;
    }
    final meetingId = meetingRes.first['id'] as String;

    // 7️⃣ Insert a notification for that leader
    await supabase.from('notifications').insert({
      'user_id': leaderId,
      'type': 'new_meeting',
      'payload': {
        'meeting_id': meetingId,
        'event_id': eventId,
        'requested_by': currentUser.id,
      },
      'read': false,
    });

    if (!mounted) return;
    // 8️⃣ Show confirmation to the director
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          "Meeting requested for ${DateFormat.yMd().add_jm().format(meetingDateTime.toLocal())}",
        ),
      ),
    );
  }

  // Helper function to check if a URL is an image
  bool _isImageUrl(String url) {
    final lowerCaseUrl = url.toLowerCase();
    return lowerCaseUrl.endsWith('.jpg') ||
        lowerCaseUrl.endsWith('.jpeg') ||
        lowerCaseUrl.endsWith('.png') ||
        lowerCaseUrl.endsWith('.gif'); // Add other image formats if needed
  }

  Widget _buildDetailTile(String label, String? value) {
    return ListTile(
      title: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(value ?? '—'),
      contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = _event['title'] as String? ?? '(no title)';
    final description = _event['description'] as String?;
    final raw = _event['event_date'] as String? ?? '';
    final eventDateTime = raw.isNotEmpty ? DateTime.parse(raw).toLocal() : null;
    final formattedDate = eventDateTime != null
        ? DateFormat.yMMMMEEEEd().add_jm().format(eventDateTime)
        : '—';

    final needs = _event['needs'] as String?;
    final participants = _event['participants'] as String?;
    final clubName = _event['club_name'] as String?; // Assuming you're fetching club_name in your query that brings eventData
    final location = _event['location'] as String?;
    final cost = _event['estimated_cost'] as int?;
    final curr = _event['currency'] as String?;
    final status = _event['status'] as String? ?? 'pending';
    final List<String> uploadedUrls =
        (_event['uploaded_urls'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final String? eventPosterUrl = _event['event_poster'] as String?; // Get the event poster URL

    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        title: const Text("Event Details", style: TextStyle(color: Colors.white)),
        leading: BackButton(color: alternateColor),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: ConstrainedBox(
            // Never more than 500px wide, or 90% of screen width
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.9,
              maxHeight: double.infinity,
            ),
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 4,
              child: Column( // Changed from Padding to Column to place image outside padding
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ───── Event Poster Display ─────
                  if (eventPosterUrl != null && eventPosterUrl.isNotEmpty)
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                      child: Image.network(
                        eventPosterUrl,
                        height: 200, // Fixed height for the poster
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          height: 200,
                          color: kPrimaryLightColor,
                          child: const Center(
                            child: Icon(Icons.broken_image, size: 80, color: kPrimaryColor),
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      height: 100, // Smaller placeholder if no poster
                      color: kPrimaryLightColor,
                      child: const Center(
                        child: Icon(Icons.event, size: 60, color: kPrimaryColor),
                      ),
                    ),
                  // ───── Actual Card Content ─────
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ───── Event Title ─────
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: kPrimaryColor,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // ───── Main Details ─────
                        _buildDetailTile("Date & Time", formattedDate),
                        const Divider(),
                        _buildDetailTile("Description", description),
                        const Divider(),
                        _buildDetailTile("Needs", needs),
                        const Divider(),
                        _buildDetailTile("Participants", participants),
                        const Divider(),
                        _buildDetailTile("Club", clubName),
                        const Divider(),
                        _buildDetailTile("Location", location),
                        if (cost != null && curr != null) ...[
                          const Divider(),
                          _buildDetailTile("Estimated Cost", "$cost $curr"),
                        ],
                        const Divider(),
                        _buildDetailTile("Status", status),
                        const SizedBox(height: 16),

                        // ───── Uploaded Files Section ─────
                        // ───── Uploaded Files Section ─────
if (uploadedUrls.isNotEmpty) ...[
  const Divider(),
  const SizedBox(height: 16),
  Text(
    "Attachments",
    style: TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.bold,
      color: kPrimaryColor,
    ),
  ),
  const SizedBox(height: 10),

  // ← exactly like DocumentGalleryPage
  GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 0.75,
    ),
    itemCount: uploadedUrls.length,
    itemBuilder: (context, index) {
      final url = uploadedUrls[index];
      final isImg = _isImageUrl(url);
      final fileName = Uri.parse(url).pathSegments.last;

      return Card(
        clipBehavior: Clip.antiAlias,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // preview
            Expanded(
              child: isImg
                  ? Image.network(
                      url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.broken_image,
                              size: 50, color: Colors.grey),
                    )
                  : Container(
                      color: Colors.grey.shade200,
                      child: const Center(
                        child: Icon(Icons.insert_drive_file,
                            size: 40, color: Colors.grey),
                      ),
                    ),
            ),

            // filename + download button
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.download, color: kPrimaryColor),
                    onPressed: () => _download(url),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  ),

  const SizedBox(height: 16),
],


                        // ───── Action Buttons (stacked, full width) ─────
                        const Divider(thickness: 1, color: Colors.grey),
                        const SizedBox(height: 8),
                        if (status == 'pending') ...[
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: kPrimaryColor,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _isSaving
                                  ? null
                                  : () => _updateEventStatus(
                                      'confirmed'), // Pass the string directly
                              child: const Text("Confirm Event"),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: kPrimaryColor,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _isSaving
                                  ? null
                                  : () => _updateEventStatus(
                                      'declined'), // Pass the string directly
                              child: const Text("Decline Event"),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: kPrimaryColor,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _isSaving ? null : _scheduleMeeting,
                              child: const Text("Schedule Meeting"),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: kPrimaryLightColor,
                                foregroundColor: kPrimaryColor,
                              ),
                              onPressed: _isSaving ? null : _editEvent,
                              child: const Text("Edit Event Details"),
                            ),
                          ),
                        ] else ...[
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: kPrimaryLightColor,
                                foregroundColor: kPrimaryColor,
                              ),
                              onPressed: _isSaving
                                  ? null
                                  : () => _updateEventStatus(
                                      'pending'), // Pass the string directly
                              child: const Text("Revert to Pending"),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
