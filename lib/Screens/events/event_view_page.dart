// lib/Screens/events/event_view_page.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:digital_club_mangement/constants.dart';

class EventViewPage extends StatelessWidget {
  final Map<String, dynamic> eventData;

  const EventViewPage({
    super.key,
    required this.eventData,
  });

  bool _isImageUrl(String url) {
    final l = url.toLowerCase();
    return l.endsWith('.jpg') || l.endsWith('.jpeg') || l.endsWith('.png') || l.endsWith('.gif');
  }

  Future<void> _download(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // ignore: use_build_context_synchronously
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open attachment')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title       = eventData['title'] as String? ?? '(no title)';
    final rawDate     = eventData['event_date'] as String? ?? '';
    final dt          = rawDate.isEmpty ? null : DateTime.parse(rawDate).toLocal();
    final when        = dt == null
        ? '—'
        : DateFormat.yMMMd().add_jm().format(dt);
    final description = eventData['description'] as String?;
    final participants= eventData['participants'] as String?;
    final clubName    = eventData['club_name'] as String?   ?? 'General';
    final location    = eventData['location'] as String?;
    final posterUrl   = eventData['event_poster'] as String?;
    final attachments = (eventData['uploaded_urls'] as List?)
            ?.map((u) => u.toString()).toList() ?? [];

    Widget detailRow(String label, String? value) => ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 2, horizontal: 16),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(value ?? '—'),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Details', style: TextStyle(color: Colors.white)),
        backgroundColor: kPrimaryColor,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Poster or placeholder
            if (posterUrl != null && posterUrl.isNotEmpty)
              Image.network(
                posterUrl,
                height: 200,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 200,
                  color: kPrimaryLightColor,
                  child: const Center(child: Icon(Icons.broken_image, size: 80)),
                ),
              )
            else
              Container(
                height: 100,
                color: kPrimaryLightColor,
                child: const Center(child: Icon(Icons.event, size: 60)),
              ),

            const SizedBox(height: 16),

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: kPrimaryColor,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Details
            detailRow('When', when),
            const Divider(height: 1),
            detailRow('Description', description),
            const Divider(height: 1),
            
            detailRow('Participants', participants),
            const Divider(height: 1),
            detailRow('Club', clubName),
            const Divider(height: 1),
            detailRow('Location', location),

            // Attachments
            if (attachments.isNotEmpty) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Attachments',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: kPrimaryColor,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10
                  ),
                  itemCount: attachments.length,
                  itemBuilder: (ctx, i) {
                    final url = attachments[i];
                    final name = Uri.parse(url).pathSegments.last;
                    final isImg = _isImageUrl(url);
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      child: InkWell(
                        onTap: () => _download(context, url),
                        child: Column(
                          children: [
                            Expanded(
                              child: isImg
                                  ? Image.network(url, fit: BoxFit.cover)
                                  : const Icon(Icons.insert_drive_file, size: 40, color: Colors.grey),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
