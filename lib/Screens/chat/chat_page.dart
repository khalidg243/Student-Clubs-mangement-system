import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:provider/provider.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:digital_club_mangement/state/chat_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ChatPage extends StatefulWidget {
  final String conversationId;
  final String currentUserId;
  final String? conversationName;
  final String? otherUserName;
  final bool isGroupChat;

  const ChatPage({
    super.key,
    required this.conversationId,
    required this.currentUserId,
    this.conversationName,
    this.otherUserName,
    this.isGroupChat = false,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _messageController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
   Map<String, String> _userNames = {};

  File? _selectedImage;
  bool _isSending = false;

   @override
  void initState() {
    super.initState();
    context.read<ChatState>().initChat(conversationId: widget.conversationId);
    _loadParticipantNames();
  }
  Future<void> _loadParticipantNames() async {
    final supabase = Supabase.instance.client;

    // 1️⃣ get all the user_ids in this conversation
    final parts = await supabase
      .from('conversation_participants')
      .select('user_id')
      .eq('conversation_id', widget.conversationId);

    final ids = parts.map((p) => p['user_id'] as String).toList();
    if (ids.isEmpty) return;

    // 2️⃣ fetch their names in one call
    final users = await supabase
      .from('users')
      .select('id, name')
      .in_('id', ids);

    // 3️⃣ build our lookup map
    setState(() {
      _userNames = {
        for (var u in users)
          u['id'] as String: (u['name'] as String?) ?? 'Unknown'
      };
    });
  }


  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
    if (file != null) {
      setState(() => _selectedImage = File(file.path));
    }
  }

  Future<void> _sendMessage() async {
    if (_isSending) return;
    final chat = context.read<ChatState>();
    final text = _messageController.text.trim();

    setState(() => _isSending = true);

    String? imageUrl;
    if (_selectedImage != null) {
      final bytes = await _selectedImage!.readAsBytes();
      final filename = path.basename(_selectedImage!.path);
      imageUrl = await chat.uploadChatImage(bytes, filename, widget.conversationId);
    }

    // allow sending image-only messages
    if (text.isEmpty && imageUrl == null) {
      setState(() => _isSending = false);
      return;
    }

    await chat.sendMessage(
      senderId: widget.currentUserId,
      conversationId: widget.conversationId,
      content: text,
      imageUrl: imageUrl,
    );

    // reset
    _messageController.clear();
    setState(() {
      _selectedImage = null;
      _isSending = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatState>();
    final messages = chat.messages;

    final title = widget.isGroupChat
        ? (widget.conversationName ?? 'Group Chat')
        : (widget.otherUserName ?? 'Chat');

    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: const TextStyle(color:alternateColor)),
        backgroundColor: kPrimaryColor,
        foregroundColor: alternateColor,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              itemCount: messages.length,
              itemBuilder: (_, i) {
                final msg = messages[i];
                final isMe = msg['sender_id'] == widget.currentUserId;
                return _buildMessageBubble(msg, isMe);
              },
            ),
          ),

          // preview selected image
          if (_selectedImage != null)
            Container(
              height: 100,
              margin: const EdgeInsets.all(8),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(_selectedImage!, fit: BoxFit.cover),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedImage = null),
                      child: const Icon(Icons.close, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),

          const Divider(height: 1),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.image_outlined),
                  color: kPrimaryColor,
                  onPressed: _pickImage,
                ),
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: const InputDecoration(
                      hintText: 'Type a message…',
                      border: InputBorder.none,
                    ),
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    enabled: !_isSending,
                  ),
                ),

                // send button shows a spinner while sending
                IconButton(
                  icon: _isSending
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  color: kPrimaryColor,
                  onPressed: _isSending ? null : _sendMessage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg, bool isMe) {
  final text   = msg['content'] as String? ?? '';
  final imgUrl = msg['image_url'] as String?;
  final sender = msg['sender_id'] as String;

  return Align(
    alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      padding: const EdgeInsets.all(8),
      constraints: const BoxConstraints(maxWidth: 250),
      decoration: BoxDecoration(
        color: isMe ? kPrimaryLightColor : Colors.grey[300],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // show sender name on group chats, but not for your own messages
          if (widget.isGroupChat && !isMe) ...[
            Text(
              _userNames[sender] ?? 'Unknown',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
          ],

          // image bubble
          if (imgUrl != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(imgUrl, fit: BoxFit.cover),
            ),
            if (text.isNotEmpty) const SizedBox(height: 6),
          ],

          // text bubble
          if (text.isNotEmpty) Text(text),
        ],
      ),
    ),
  );
}


}
