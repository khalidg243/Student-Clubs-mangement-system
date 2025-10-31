import 'package:digital_club_mangement/constants.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class DocumentGalleryPage extends StatefulWidget {
  const DocumentGalleryPage({super.key});

  @override
  // ignore: library_private_types_in_public_api
  _DocumentGalleryPageState createState() => _DocumentGalleryPageState();
}

class _DocumentGalleryPageState extends State<DocumentGalleryPage> {
  final supabase = Supabase.instance.client;
  bool _loading = true;

  /// clubId → list of docs
  Map<int, List<Map<String, dynamic>>> _docsByClub = {};
  /// clubId → clubName
  Map<int, String> _clubNames = {};

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final user = supabase.auth.currentUser;
    if (user == null) {
      setState(() => _loading = false);
      return;
    }

    // 1️⃣ get all club_ids for this user
    final membRes = await supabase
        .from('club_membership')
        .select('club_id')
        .eq('user_id', user.id) as List<dynamic>;

    final clubIds = membRes
        .map((m) => m['club_id'] as int)
        .toSet()
        .toList();

    if (clubIds.isEmpty) {
      setState(() => _loading = false);
      return;
    }

    // 2️⃣ fetch club names
    final clubsRes = await supabase
        .from('clubs')
        .select('id,name')
        .in_('id', clubIds) as List<dynamic>;
    _clubNames = {
      for (var c in clubsRes) c['id'] as int: c['name'] as String
    };

    // 3️⃣ fetch all documents for those clubs
    final docsRes = await supabase
        .from('club_documents')
        .select('id,name,description,file_url,file_type,created_at,club_id')
        .in_('club_id', clubIds)
        .order('created_at', ascending: false) as List<dynamic>;

    // 4️⃣ group by club_id
    _docsByClub = {};
    for (var d in docsRes) {
      final cid = d['club_id'] as int;
      _docsByClub.putIfAbsent(cid, () => []).add(d as Map<String, dynamic>);
    }

    setState(() => _loading = false);
  }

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

  bool _isImage(String type) {
    final t = type.toLowerCase();
    return t.contains('png') ||
           t.contains('jpg') ||
           t.contains('jpeg') ||
           t.contains('gif');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_docsByClub.isEmpty) {
      return const Scaffold(
        body: Center(child: Text('No documents uploaded yet.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Club Documents'),
        backgroundColor: kPrimaryColor,
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: ListView(
          children: _docsByClub.entries.map((entry) {
            final cid = entry.key;
            final docs = entry.value;
            final clubName = _clubNames[cid] ?? 'Unknown Club';

            return Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              margin: const EdgeInsets.only(bottom: 20),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      clubName,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 12),

                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.75,
                      ),
                      itemCount: docs.length,
                      itemBuilder: (_, i) {
                        final doc = docs[i];
                        final fileType = doc['file_type'] as String? ?? '';
                        final isImg = _isImage(fileType);

                        return Card(
                          elevation: 1,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(8),
                                  ),
                                  child: isImg
                                      ? Image.network(
                                          doc['file_url'] as String,
                                          fit: BoxFit.cover,
                                        )
                                      : Container(
                                          color: theme.colorScheme.surface.withOpacity(0.1),
                                          child: Icon(
                                            Icons.insert_drive_file,
                                            size: 40,
                                            color: theme.colorScheme.onSurface.withOpacity(0.6),
                                          ),
                                        ),
                                ),
                              ),

                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      doc['name'] as String,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                    if ((doc['description'] as String?)?.isNotEmpty == true) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        doc['description'] as String,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: theme.colorScheme.onSurface.withOpacity(0.6),
                                        ),
                                      ),
                                    ],
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: IconButton(
                                        icon: Icon(
                                          Icons.download,
                                          color: theme.colorScheme.primary,
                                        ),
                                        onPressed: () => _download(doc['file_url'] as String),
                                      ),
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
          }).toList(),
        ),
      ),
    );
  }
}
