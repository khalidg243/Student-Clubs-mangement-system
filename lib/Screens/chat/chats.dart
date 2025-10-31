// lib/Screens/chat/conversations.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:digital_club_mangement/constants.dart';
import 'package:digital_club_mangement/state/chat_state.dart';
import 'package:digital_club_mangement/Screens/chat/chat_page.dart';

class ConversationsPage extends StatefulWidget {
  final String currentUserId;
  const ConversationsPage({super.key, required this.currentUserId});

  @override
  State<ConversationsPage> createState() => _ConversationsPageState();
}

class _ConversationsPageState extends State<ConversationsPage> {
  late Future<List<Map<String, dynamic>>> _conversationsFuture;

  // two subscriptions:
  StreamSubscription<List<dynamic>>? _participantSub;
  StreamSubscription<List<dynamic>>? _messageSub;

  @override
  void initState() {
    super.initState();
    _loadConversations();

    final supabase = Supabase.instance.client;

    // 1️⃣ When you’re added/removed from a conversation:
    _participantSub = supabase
        .from('conversation_participants')
        .stream(primaryKey: ['id'])
        .eq('user_id', widget.currentUserId)
        .listen((_) {
      if (!mounted) return;
      _refreshConversations();
    });

    // 2️⃣ When *any* message is inserted/updated/deleted:
    //    (you could further .eq('conversation_id', someList) but for simplicity we refresh on all)
    _messageSub = supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .listen((_) {
      if (!mounted) return;
      _refreshConversations();
    });
  }

  @override
  void dispose() {
    _participantSub?.cancel();
    _messageSub?.cancel();
    super.dispose();
  }

  void _loadConversations() {
    _conversationsFuture = context
      .read<ChatState>()
      .fetchUserConversations(widget.currentUserId);
  }

  void _refreshConversations() {
    setState(_loadConversations);
  }

  Future<void> _onAddPressed() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.person_add),
            title: const Text('Direct Message'),
            onTap: () => Navigator.pop(context, 'dm'),
          ),
          ListTile(
            leading: const Icon(Icons.group_add),
            title: const Text('Create Group Chat'),
            onTap: () => Navigator.pop(context, 'group'),
          ),
        ]),
      ),
    );

    if (choice == 'dm') {
      await _showUserSelectionDialog(single: true);
    } else if (choice == 'group') {
      await _showUserSelectionDialog(single: false);
    }
    if (!mounted) return;
    _refreshConversations();
  }

  Future<void> _onSearchConversations() async {
    final convs = await _conversationsFuture;
    if (!mounted) return;
    await showSearch<Map<String, dynamic>>(
      context: context,
      delegate: _ConversationsSearchDelegate(
        conversations: convs,
        currentUserId: widget.currentUserId,
      ),
    );
    _refreshConversations();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Conversations'),
        backgroundColor: kPrimaryColor,
        foregroundColor: alternateColor,
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            color: alternateColor,
            onPressed: _onSearchConversations,
          ),
          IconButton(
            icon: const Icon(Icons.add),
            color: alternateColor,
            onPressed: _onAddPressed,
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _conversationsFuture,
        builder: (ctx, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return const Center(child: Text('Error fetching conversations.'));
          }
          final convs = snap.data!;
          if (convs.isEmpty) return _buildEmptyUI();

          return RefreshIndicator(
            onRefresh: () async {
              _refreshConversations();
              await _conversationsFuture;
            },
            child: ListView.builder(
              itemCount: convs.length,
              itemBuilder: (_, i) {
                final conv = convs[i];
                final isGroup = conv['isGroup'] as bool;
                final title = isGroup
                    ? (conv['conversationName'] as String? ?? 'Unnamed Group')
                    : (conv['otherUserName'] as String? ?? 'Unknown User');
                final dateStr = conv['lastUpdated'] as String?;
                final formatted = dateStr != null
                    ? DateFormat('MMM dd, yyyy • hh:mm a')
                        .format(DateTime.parse(dateStr))
                    : '';
                return ListTile(
                  title: Text(title),
                  subtitle: Text(conv['lastMessage'] as String? ?? ''),
                  trailing: formatted.isEmpty
                      ? null
                      : Text(formatted,
                          style: const TextStyle(fontSize: 12)),
                  onTap: () async {
                    final nav = Navigator.of(context);
                    await nav.push(MaterialPageRoute(
                      builder: (_) => ChatPage(
                        conversationId: conv['conversationId'] as String,
                        currentUserId: widget.currentUserId,
                        conversationName:
                            isGroup ? conv['conversationName'] as String? : null,
                        otherUserName:
                            isGroup ? null : conv['otherUserName'] as String?,
                        isGroupChat: isGroup,
                      ),
                    ));
                    if (!mounted) return;
                    _refreshConversations();
                  },
                  onLongPress: () async {
                    final chatState = context.read<ChatState>();
                    final shouldDelete = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text("Delete Conversation"),
                            content: const Text(
                                "Are you sure you want to delete this conversation?"),
                            actions: [
                              TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text("Cancel")),
                              TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, true),
                                  child: const Text("Delete",
                                      style: TextStyle(color: Colors.red))),
                            ],
                          ),
                        ) ??
                        false;
                    if (shouldDelete) {
                      await chatState
                          .deleteConversation(conv['conversationId'] as String);
                      if (!mounted) return;
                      _refreshConversations();
                    }
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyUI() {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text(
          'No conversations found.',
          style: TextStyle(fontSize: 18, color: Colors.grey),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () async {
            await _showUserSelectionDialog(single: true);
            if (!mounted) return;
            _refreshConversations();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: kPrimaryColor,
            foregroundColor: alternateColor,
          ),
          child: const Text('Start a New Conversation'),
        ),
      ]),
    );
  }

  Future<void> _showUserSelectionDialog({required bool single}) async {
    final chatState = context.read<ChatState>();
    final users = await chatState.fetchAllUsers();
    if (!mounted) return;

    final selected = <String>{};
    String groupName = '';
    String searchQuery = '';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final filtered = users.where((u) {
            final id = u['id'] as String;
            final name = (u['name'] as String? ?? '').toLowerCase();
            final email = (u['email'] as String? ?? '').toLowerCase();
            return id != widget.currentUserId &&
                (name.contains(searchQuery) ||
                 email.contains(searchQuery));
          }).toList();

          return AlertDialog(
            title: Text(single ? 'Select a User' : 'Create Group Chat'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              // search bar
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search users…',
                ),
                onChanged: (val) => setState(() {
                  searchQuery = val.toLowerCase();
                }),
              ),
              const SizedBox(height: 8),
              if (!single)
                TextField(
                  decoration:
                      const InputDecoration(hintText: 'Group name…'),
                  onChanged: (v) => setState(() => groupName = v),
                ),
              if (!single) const SizedBox(height: 8),
              SizedBox(
                width: double.maxFinite,
                height: 300,
                child: filtered.isEmpty
                    ? const Center(child: Text('No users found.'))
                    : ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final u = filtered[i];
                          final id = u['id'] as String;
                          return CheckboxListTile(
                            title: Text(u['name'] as String? ?? 'Unknown'),
                            subtitle: Text(u['email'] as String? ?? ''),
                            value: selected.contains(id),
                            onChanged: (on) {
                              setState(() {
                                if (single) {
                                  selected
                                    ..clear()
                                    ..add(id);
                                } else if (on == true) {
                                  selected.add(id);
                                } else {
                                  selected.remove(id);
                                }
                              });
                            },
                          );
                        },
                      ),
              ),
            ]),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              TextButton(
                onPressed: selected.isEmpty ||
                        (!single && groupName.trim().isEmpty)
                    ? null
                    : () async {
                        Navigator.pop(ctx);
                        String convId;
                        if (single) {
                          final conv = await chatState.getOrCreateConversation(
                              widget.currentUserId, selected.first);
                          convId = conv['conversationId'] as String;
                        } else {
                          final conv = await chatState.createConversation(
                            name: groupName.trim(),
                            participantIds: [
                              widget.currentUserId,
                              ...selected
                            ],
                          );
                          convId = conv?['id'] as String;
                        }
                        if (!mounted) return;
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ChatPage(
                              conversationId: convId,
                              currentUserId: widget.currentUserId,
                              conversationName:
                                  single ? null : groupName.trim(),
                              otherUserName: single ? null : null,
                              isGroupChat: !single,
                            ),
                          ),
                        );
                      },
                child: Text(single ? 'Start' : 'Create'),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── SearchDelegate must be top‐level, not nested ──
class _ConversationsSearchDelegate
    extends SearchDelegate<Map<String, dynamic>> {
  final List<Map<String, dynamic>> conversations;
  final String currentUserId;

  _ConversationsSearchDelegate({
    required this.conversations,
    required this.currentUserId,
  }) : super(
          searchFieldLabel: 'Search conversations…',
          textInputAction: TextInputAction.search,
        );

  @override
  List<Widget>? buildActions(BuildContext context) => [
        IconButton(
          icon: const Icon(Icons.clear),
          onPressed: () {
            query = '';
            showSuggestions(context);
          },
        )
      ];

  @override
  Widget? buildLeading(BuildContext context) => IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () => close(context, {}),
      );

  @override
  Widget buildResults(BuildContext context) {
    final results = conversations.where((conv) {
      final title = conv['isGroup'] as bool
          ? conv['conversationName'] as String? ?? ''
          : conv['otherUserName'] as String? ?? '';
      return title.toLowerCase().contains(query.toLowerCase());
    }).toList();

    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (_, i) => _buildItem(context, results[i]),
    );
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    final suggestions = conversations.where((conv) {
      final title = conv['isGroup'] as bool
          ? conv['conversationName'] as String? ?? ''
          : conv['otherUserName'] as String? ?? '';
      return title.toLowerCase().contains(query.toLowerCase());
    }).toList();

    return ListView.builder(
      itemCount: suggestions.length,
      itemBuilder: (_, i) => _buildItem(context, suggestions[i]),
    );
  }

  Widget _buildItem(BuildContext context, Map<String, dynamic> conv) {
    final isGroup = conv['isGroup'] as bool;
    final title = isGroup
        ? conv['conversationName'] as String? ?? 'Unnamed Group'
        : conv['otherUserName'] as String? ?? 'Unknown User';
    return ListTile(
      title: Text(title),
      onTap: () async {
        close(context, conv);
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatPage(
              conversationId: conv['conversationId'] as String,
              currentUserId: currentUserId,
              conversationName:
                  isGroup ? conv['conversationName'] as String? : null,
              otherUserName:
                  isGroup ? null : conv['otherUserName'] as String?,
              isGroupChat: isGroup,
            ),
          ),
        );
      },
    );
  }
}
