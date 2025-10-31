import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Provider;
import 'package:digital_club_mangement/constants.dart';
import 'package:digital_club_mangement/models/post.dart';
import 'package:digital_club_mangement/state/feed_state.dart';
import 'package:digital_club_mangement/Screens/feed/feed_page.dart';
import 'package:uuid/uuid.dart'; // Import the uuid package
import 'package:path/path.dart' as path;


class ComposePostPage extends StatefulWidget {
  const ComposePostPage({super.key});

  @override
  State<ComposePostPage> createState() => _ComposePostPageState();
}

class _ComposePostPageState extends State<ComposePostPage> {
  // Controllers
  final TextEditingController _contentController = TextEditingController();
  final List<TextEditingController> _pollOptionControllers = [
    TextEditingController(),
    TextEditingController(),
  ];

  // State fields
  bool _showPoll = false;
  final List<File> _selectedMedia = [];

  @override
  void dispose() {
    _contentController.dispose();
    for (var c in _pollOptionControllers) {
      c.dispose();
    }
    super.dispose();
  }

  // Pick an image from gallery
  Future<void> _pickMedia() async {
    final picker = ImagePicker();
    final XFile? pickedFile =
        await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _selectedMedia.add(File(pickedFile.path));
      });
    }
  }

  // Remove a selected image
  void _removeMedia(int index) {
    setState(() {
      _selectedMedia.removeAt(index);
    });
  }

  // Toggle the poll creation fields
  void _togglePoll() {
    setState(() {
      _showPoll = !_showPoll;
    });
  }

  // Submit the post (with optional poll)
  Future<void> _submitPost() async {
  final feedState = Provider.of<FeedState>(context, listen: false);
  final supabase  = Supabase.instance.client;

  // 1️⃣ Ensure user is signed in
  final user = supabase.auth.currentUser;
  if (user == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('You must be signed in to post.')),
    );
    return;
  }

  // 2️⃣ Determine clubId
  int clubId = 0;
  final userRes = await supabase
      .from('users')
      .select('role')
      .eq('id', user.id)
      .maybeSingle();
  final role = (userRes as Map<String, dynamic>?)?['role'] as String?;
  if (role != null && role.toLowerCase() == 'director') {
    clubId = 0;
  } else {
    final membership = await supabase
        .from('club_membership')
        .select('club_id')
        .eq('user_id', user.id)
        .eq('is_leader', true)
        .maybeSingle();
    clubId = (membership != null)
        ? (membership['club_id'] as int)
        : 0;
  }

  // 3️⃣ Gather display name
  final userName = user.userMetadata?['name'] as String?
      ?? user.email
      ?? 'Unknown';

  // 4️⃣ Upload media (same as before)…
  final List<String> mediaUrls = [];
  for (var file in _selectedMedia) {
    final bytes = await file.readAsBytes();
    final filename = path.basename(file.path);
    final uniqueName =
        '${user.id}/${DateTime.now().millisecondsSinceEpoch}_$filename';
    try {
      await supabase.storage
          .from('post-media')
          .uploadBinary(uniqueName, bytes,
              fileOptions:
                  const FileOptions(cacheControl: '3600', upsert: true));
      mediaUrls.add(supabase
          .storage
          .from('post-media')
          .getPublicUrl(uniqueName));
    } catch (_) {
      // skip failed uploads
      continue;
    }
  }

  // 5️⃣ Create a temporary post ID
  final tempId = const Uuid().v4();

  // 6️⃣ Build your Post model including clubId
  final post = Post(
    id: tempId,
    userId: user.id,
    userName: userName,
    content: _contentController.text.trim(),
    mediaUrls: mediaUrls,
    isPoll: _showPoll,
    createdAt: DateTime.now(),
    clubId: clubId,               // ← now passed in
  );

  // 7️⃣ Insert into your feed
  await feedState.addPost(post);

  // 8️⃣ Handle poll options if needed (same as before)…
  if (_showPoll) {
    final options = _pollOptionControllers
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    await feedState.insertPoll(
      postId: tempId,
      question: post.content,
      options: options,
    );
  }

  if (!mounted) return;
  Navigator.pushReplacement(
    context,
    MaterialPageRoute(builder: (_) => const FeedPage()),
  );
}


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          color: Colors.white,
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Add Post",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: kPrimaryColor,
        actions: [
          TextButton(
            onPressed: _submitPost,
            child: const Text(
              "Post",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Row with avatar and main text field
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 18,
                    backgroundImage: AssetImage('lib/assets/images/main_top.png'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _contentController,
                      maxLines: null,
                      decoration: InputDecoration(
                        hintText:
                            _showPoll ? "Ask a question..." : "What's happening?",
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_showPoll) _buildPollOptions(),
            if (_selectedMedia.isNotEmpty) _buildMediaPreview(),
            const Spacer(),
            _buildBottomIcons(),
          ],
        ),
      ),
    );
  }

  Widget _buildPollOptions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          const Text(
            "Poll Options:",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _pollOptionControllers.length,
            itemBuilder: (context, index) {
              return Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pollOptionControllers[index],
                      decoration: InputDecoration(
                        hintText: "Option ${index + 1}",
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle),
                    onPressed: () {
                      setState(() {
                        if (_pollOptionControllers.length > 2) {
                          _pollOptionControllers.removeAt(index);
                        }
                      });
                    },
                  )
                ],
              );
            },
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () {
                setState(() {
                  _pollOptionControllers.add(TextEditingController());
                });
              },
              child: const Text("Add Option"),
            ),
          ),
          const Divider(),
        ],
      ),
    );
  }

  Widget _buildMediaPreview() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 90,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: _selectedMedia.length,
          itemBuilder: (context, index) {
            final file = _selectedMedia[index];
            return Stack(
              children: [
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  width: 80,
                  height: 80,
                  child: Image.file(
                    file,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  top: 2,
                  right: 2,
                  child: GestureDetector(
                    onTap: () => _removeMedia(index),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBottomIcons() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      height: 50,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Colors.grey.shade300),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.image_outlined),
            onPressed: _pickMedia,
            color: kPrimaryColor,
          ),
          IconButton(
            icon: const Icon(Icons.poll_outlined),
            onPressed: _togglePoll,
            color: kPrimaryColor,
          ),
        ],
      ),
    );
  }
}
