import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:digital_club_mangement/state/chat_state.dart';
import 'package:provider/provider.dart';
import '../chat/chat_page.dart';

class ContactsPage extends StatefulWidget {
  final String currentUserId;
  const ContactsPage({super.key, required this.currentUserId});

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  final supabase = Supabase.instance.client;
  bool _loading = true;
  List<_ClubLeader> _leaders = [];

  @override
  void initState() {
    super.initState();
    _loadClubLeaders();
  }

Future<void> _loadClubLeaders() async {
  // 1) your memberships → clubIds
  final membershipRes = await supabase
    .from('club_membership')
    .select('club_id')
    .eq('user_id', widget.currentUserId)
    .eq('type', 'accepted');
  final clubIds = (membershipRes as List)
      .map((r) => r['club_id'] as int)
      .toSet().toList();

  // 2) leaders in those clubs → leaderIds
  final leadersRes = await supabase
    .from('club_membership')
    .select('user_id,club_id')
    .in_('club_id', clubIds)
    .eq('is_leader', true);
  final leaderIds = (leadersRes as List)
      .map((r) => r['user_id'] as String)
      .toSet().toList();

  // 3) fetch user info for those leaders
  final usersRes = await supabase
    .from('users')
    .select('id,name,email,phone')
    .in_('id', leaderIds);

  // 4) fetch the club names (optional)
  final clubsRes = await supabase
    .from('clubs')
    .select('id,name')
    .in_('id', clubIds);

  // map them into your UI model
  final userMap = {
    for (var u in (usersRes as List))
      u['id'] as String : u as Map<String, dynamic>
  };
  final clubMap = {
    for (var c in (clubsRes as List))
      c['id'] as int : c['name'] as String
  };

  _leaders = leaderIds.map((lid) {
    final u = userMap[lid]!;
    // find which club(s) they lead — pick the first for simplicity
    final clubId = (leadersRes)
      .firstWhere((r) => r['user_id'] == lid)['club_id'] as int;
    return _ClubLeader(
      clubName:   clubMap[clubId] ?? '—',
      leaderId:   u['id'] as String,
      leaderName: u['name'] as String,
      email:      u['email'] as String,
      phone:      u['phone'] as String,
    );
  }).toList();

  setState(() => _loading = false);
}

  Future<void> _openChat(String leaderId, String leaderName) async {
    // 1️⃣ find existing 1:1 conversations between the two of us
    final participants = await supabase
        .from('conversation_participants')
        .select('conversation_id')
        .in_('user_id', [widget.currentUserId, leaderId]) as List<dynamic>;

    // count how many times each conversation shows up
    final counts = <String,int>{};
    for (var row in participants) {
      final cid = row['conversation_id'] as String;
      counts[cid] = (counts[cid] ?? 0) + 1;
    }

    // if any convo has 2 participants, that's our existing 1:1
    String conversationId = counts.entries
            .firstWhere((e) => e.value == 2, orElse: () => const MapEntry('',0))
            .key;

    if (conversationId.isEmpty) {
      // 2️⃣ otherwise create a new convo and add both users
      final newConv = await supabase
          .from('conversations')
          .insert({'is_group_chat': false})
          .select('id')
          .single();
      conversationId = newConv['id'] as String;

      await supabase.from('conversation_participants').insert([
        {'conversation_id': conversationId, 'user_id': widget.currentUserId},
        {'conversation_id': conversationId, 'user_id': leaderId},
      ]);
    }

    if (!mounted) return;  // guard against async after dispose

    // 3️⃣ navigate into ChatPage, initializing ChatState first
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: context.read<ChatState>()..initChat(conversationId: conversationId),
          child: ChatPage(
            conversationId: conversationId,
            currentUserId: widget.currentUserId,
            otherUserName: leaderName,
            isGroupChat: false,
          ),
        ),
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
        backgroundColor: kPrimaryColor,
        foregroundColor: alternateColor,
        elevation: 0,
        leading: BackButton(color: alternateColor),
        title: Text(
          'Contacts',
          style: TextStyle(color: alternateColor, fontWeight: FontWeight.bold),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView.builder(
          itemCount: _leaders.length,
          itemBuilder: (ctx, i) {
            final l = _leaders[i];
            final cardColor =
                kPrimaryLightColor.withAlpha((0.8 * 255).toInt());
            return Card(
              color: cardColor,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 3,
              margin: const EdgeInsets.only(bottom: 20),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Club Title
                    Text(
                      l.clubName,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: kPrimaryColor,
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Leader Card
                    Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        title: Text(
                          l.leaderName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text('📞 ${l.phone}'),
                            const SizedBox(height: 2),
                            Text('✉️ ${l.email}'),
                          ],
                        ),
                        trailing: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kPrimaryColor,
                          ),
                          onPressed: () => _openChat(l.leaderId, l.leaderName),
                          child: const Text('Chat',style: TextStyle(color: alternateColor),),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ClubLeader {
  final String clubName;
  final String leaderId;
  final String leaderName;
  final String email;
  final String phone;

  _ClubLeader({
    required this.clubName,
    required this.leaderId,
    required this.leaderName,
    required this.email,
    required this.phone,
  });
}
