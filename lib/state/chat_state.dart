import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:logger/logger.dart';
import 'package:uuid/uuid.dart';

List<Map<String, dynamic>> _parseMessages(List<dynamic> data) {
  return data.cast<Map<String, dynamic>>();
}

class ChatState extends ChangeNotifier {
  final Logger _logger = Logger();
  final SupabaseClient supabase = Supabase.instance.client;
  StreamSubscription<List<dynamic>>? _messageSubscription;

  List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> get messages => _messages;

  /// Initialize chat for a specific conversation.
  void initChat({ required String conversationId }) {
    _messageSubscription?.cancel();
    _messageSubscription = null;
    _messages = [];
    fetchMessages(conversationId: conversationId);
    _messageSubscription = supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true)
        .listen((rawList) async {
          final parsed = await compute(_parseMessages, rawList);
          _messages = parsed;
          notifyListeners();
        });
  }

  Future<void> fetchMessages({ required String conversationId }) async {
    try {
      final response = await supabase
          .from('messages')
          .select()
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true);
      final parsed = await compute(_parseMessages, response as List<dynamic>);
      _messages = parsed;
      notifyListeners();
    } catch (err) {
      _logger.e('Error fetching messages: $err');
    }
  }

  /// Uploads bytes to Supabase Storage and returns a public URL string.
  Future<String?> uploadChatImage(
    Uint8List bytes,
    String originalFilename,
    String conversationId,
  ) async {
    try {
      // Build a unique path: chat-images/<conversationId>/<timestamp>_<uuid>_<filename>
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uniqueName = '${timestamp}_${const Uuid().v4()}_$originalFilename';
      final pathInBucket = '$conversationId/$uniqueName';

      // 1️⃣ Upload the raw bytes (returns the file path) :contentReference[oaicite:0]{index=0}
      await supabase
          .storage
          .from('chat-images')
          .uploadBinary(
            pathInBucket,
            bytes,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: true),
          );

      // 2️⃣ Construct the public URL directly (getPublicUrl returns a String) :contentReference[oaicite:1]{index=1}
      final publicUrl = supabase
          .storage
          .from('chat-images')
          .getPublicUrl(pathInBucket);

      return publicUrl;
    } catch (e) {
      _logger.e('Error uploading image: $e');
      return null;
    }
  }

  /// Send a text and/or image message.
  Future<void> sendMessage({
    required String senderId,
    required String conversationId,
    required String content,
    String? imageUrl,
  }) async {
    try {
      final messageData = {
        'id': const Uuid().v4(),
        'conversation_id': conversationId,
        'sender_id': senderId,
        'content': content.isEmpty ? null : content,
        'image_url': imageUrl,
        'created_at': DateTime.now().toIso8601String(),
      };
      await supabase.from('messages').insert(messageData);
    } catch (err) {
      _logger.e('Error sending message: $err');
      rethrow;
    }
  }

  /// Fetch all user conversations.
Future<List<Map<String, dynamic>>> fetchUserConversations(String userId) async {
  try {
    // 1️⃣ Find all convo IDs this user participates in
    final participantResponse = await supabase
        .from('conversation_participants')
        .select('conversation_id')
        .eq('user_id', userId);
    if (participantResponse.isEmpty) return [];

    final convoIds = participantResponse
        .map((r) => r['conversation_id'] as String)
        .toList();

    // 2️⃣ Load those conversations (we no longer need to sort here)
    final conversationsResponse = await supabase
        .from('conversations')
        .select('id, name')
        .in_('id', convoIds);

    final List<Map<String, dynamic>> conversations = [];

    for (final convo in conversationsResponse) {
      final convoId = convo['id'] as String;

      // 3️⃣ Are we a group?
      final parts = await supabase
          .from('conversation_participants')
          .select('user_id')
          .eq('conversation_id', convoId);
      final isGroup = parts.length > 2;

      // 4️⃣ If 1-on-1, look up the other user’s name
      String? otherUserName;
      if (!isGroup) {
        final other = parts.firstWhere(
          (p) => p['user_id'] != userId,
          orElse: () => null,
        );
        if (other != null) {
          final u = await supabase
              .from('users')
              .select('name')
              .eq('id', other['user_id'])
              .maybeSingle();
          otherUserName = u['name'] as String? ?? 'Unknown User';
        }
      }

      // 5️⃣ Grab the last message *and* its timestamp*
      final lastRow = await supabase
          .from('messages')
          .select('content, image_url, created_at')
          .eq('conversation_id', convoId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      String lastMessage;
      String lastUpdated;

      if (lastRow != null) {
        final text = lastRow['content'] as String?;
        final img  = lastRow['image_url'] as String?;
        lastMessage = (text?.isNotEmpty == true)
            ? text!
            : (img != null ? 'Image attachment' : 'No messages yet');
        lastUpdated = lastRow['created_at'] as String;
      } else {
        // no messages yet → bump to epoch so it sorts to the bottom
        lastMessage = 'No messages yet';
        lastUpdated = DateTime(1970).toIso8601String();
      }

      // 6️⃣ Build our summary map
      conversations.add({
        'conversationId':   convoId,
        'conversationName': isGroup ? (convo['name'] as String?) : null,
        'otherUserName':   !isGroup ? otherUserName : null,
        'isGroup':          isGroup,
        'lastMessage':      lastMessage,
        'lastUpdated':      lastUpdated,
      });
    }

    // 7️⃣ Finally sort by that lastUpdated timestamp, newest-first:
    conversations.sort((a, b) {
      final da = DateTime.parse(a['lastUpdated']!);
      final db = DateTime.parse(b['lastUpdated']!);
      return db.compareTo(da);
    });

    return conversations;
  } catch (err) {
    _logger.e('Error fetching user conversations: $err');
    return [];
  }
}

  /// Fetch all users except the current user.
  Future<List<Map<String, dynamic>>> fetchAllUsers() async {
    try {
      final response = await supabase.from('users').select();

      return (response as List).map((user) => {
        'id': user['id'] as String,
        'name': user['name'] as String?,
        'email': user['email'] as String?,
        'profile_picture': user['profile_picture'] as String?,
      }).toList();
    } catch (error) {
      _logger.e("Error fetching users: $error");
      return [];
    }
  }

  /// Search users by name or email.
  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    try {
      final response = await supabase
          .from('users')
          .select()
          .ilike('name', '%$query%')
          .order('name', ascending: true);

      return (response as List).cast<Map<String, dynamic>>();
    } catch (error) {
      _logger.e("Error searching users: $error");
      return [];
    }
  }

  /// Create a new conversation and add participants.
  Future<Map<String, dynamic>?> createConversation({
    required String name,
    required List<String> participantIds,
  }) async {
    final now = DateTime.now().toIso8601String();
    final conversationId = const Uuid().v4();

    try {
      final insertedConversation = await supabase
          .from('conversations')
          .insert({
            "id": conversationId,
            "name": name,
            "created_at": now,
          })
          .select()
          .single();

      for (var userId in participantIds) {
        await supabase.from('conversation_participants').insert({
          "id": const Uuid().v4(),
          "conversation_id": conversationId,
          "user_id": userId,
          "joined_at": now,
        });
      }

      return insertedConversation;
    } catch (error) {
      _logger.e('Error creating conversation: $error');
      rethrow;
    }
  }
Future<void> deleteConversation(String conversationId) async {
  try {
    await supabase.from('conversation_participants').delete().eq('conversation_id', conversationId);
    await supabase.from('messages').delete().eq('conversation_id', conversationId);
    await supabase.from('conversations').delete().eq('id', conversationId);
  } catch (error) {
    _logger.e("Error deleting conversation: $error");
  }
}
  /// Get an existing conversation or create a new one.
 Future<Map<String, dynamic>> getOrCreateConversation(
  String currentUserId,
  String otherUserId,
) async {
  try {
    // 1️⃣ Fetch all participant rows for both users
    final rows = await supabase
      .from('conversation_participants')
      .select('conversation_id, user_id')
      .in_('user_id', [currentUserId, otherUserId]);

    // 2️⃣ Group by conversation_id
    final convMap = <String, Set<String>>{};
    for (var row in rows) {
      final cid = row['conversation_id'] as String;
      final uid = row['user_id'] as String;
      convMap.putIfAbsent(cid, () => <String>{}).add(uid);
    }

    // 3️⃣ Look for an existing convo containing both IDs
    String? existingCid;
    for (var e in convMap.entries) {
      if (e.value.length == 2 &&
          e.value.contains(currentUserId) &&
          e.value.contains(otherUserId)) {
        existingCid = e.key;
        break;
      }
    }

    // 🔍 Verify it REALLY is a 1-to-1 (exactly 2 participants):
    if (existingCid != null) {
      final allParts = await supabase
        .from('conversation_participants')
        .select()
        .eq('conversation_id', existingCid);

      if (allParts.length == 2) {
        return {'conversationId': existingCid};
      }
      // else fall through to create a new DM
    }

    // 4️⃣ None found or it was a group → create fresh 1-to-1 convo
    final now = DateTime.now().toIso8601String();
    final newCid = const Uuid().v4();
    await supabase.from('conversations').insert({
      'id': newCid,
      'name': null,
      'created_at': now,
    });
    await supabase.from('conversation_participants').insert([
      {
        'id': const Uuid().v4(),
        'conversation_id': newCid,
        'user_id': currentUserId,
        'joined_at': now,
      },
      {
        'id': const Uuid().v4(),
        'conversation_id': newCid,
        'user_id': otherUserId,
        'joined_at': now,
      },
    ]);

    return {'conversationId': newCid};
  } catch (err) {
    _logger.e("Error in getOrCreateConversation: $err");
    rethrow;
  }
}
}