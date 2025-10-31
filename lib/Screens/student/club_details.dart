import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart'; // add dependency in pubspec: intl: ^0.18.1
import 'package:digital_club_mangement/constants.dart';

class ClubDetailsPage extends StatefulWidget {
  final String clubId;
  const ClubDetailsPage({super.key, required this.clubId});

  @override
  // ignore: library_private_types_in_public_api
  _ClubDetailsPageState createState() => _ClubDetailsPageState();
}

class _ClubDetailsPageState extends State<ClubDetailsPage> {
  final supabase = Supabase.instance.client;

  bool _loading = true;
  Map<String, dynamic>? _club;
  String? _leaderId;
  String? _leaderName;
  String? _leaderPic;
  final List<Map<String, dynamic>> _events = [];

  // pagination
  int _page = 0;
  final int _pageSize = 10;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);

    // 1) fetch club
    final clubRes = await supabase
        .from('clubs')
        .select('id, name, description, logo')
        .eq('id', widget.clubId)
        .maybeSingle();
    if (clubRes is Map<String, dynamic>) {
      _club = clubRes;
    }

    // 2) fetch leader user_id
    final leadRes = await supabase
        .from('club_membership')
        .select('user_id')
        .eq('club_id', widget.clubId)
        .eq('is_leader', true)
        .maybeSingle();
    if (leadRes is Map<String, dynamic>) {
      _leaderId = leadRes['user_id'] as String?;
    }

    // 3) fetch leader’s name + pic
    if (_leaderId != null) {
      final userRes = await supabase
          .from('users')
          .select('name, profile_picture')
          .eq('id', _leaderId)
          .maybeSingle();
      if (userRes is Map<String, dynamic>) {
        _leaderName = userRes['name'] as String?;
        _leaderPic = userRes['profile_picture'] as String?;
      }
    }

    // 4) load first page of past events
    await _loadNextPage();

    setState(() => _loading = false);
  }

  Future<void> _loadNextPage() async {
    if (!_hasMore) return;

    final from = _page * _pageSize;
    final to = from + _pageSize - 1;
    final nowIso = DateTime.now().toIso8601String();

    final evRes = await supabase
        .from('events')
        .select('id, title, description, event_date')
        .eq('club', widget.clubId)    // your FK is a text column holding the id
        .lt('event_date', nowIso)
        .order('event_date', ascending: false)
        .range(from, to);

    if (evRes is List) {
      final fetched = evRes.cast<Map<String, dynamic>>();
      if (fetched.length < _pageSize) _hasMore = false;
      _events.addAll(fetched);
      _page += 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        iconTheme: IconThemeData(color: alternateColor),
        title: Text(
          _club?['name'] ?? 'Club Details',
          style: TextStyle(color: alternateColor, fontWeight: FontWeight.bold),
        ),
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                _events.clear();
                _page = 0;
                _hasMore = true;
                await _loadAll();
              },
              child: ListView(
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  // ── Club Info Card ──
                  Card(
                    margin: const EdgeInsets.all(12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    elevation: 4,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if ((_club!['logo'] as String?)?.isNotEmpty == true)
                            Center(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  _club!['logo'] as String,
                                  height: 100,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => const SizedBox(),
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Text(
                            _club!['name'] as String,
                            style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: kPrimaryColor),
                          ),
                          const SizedBox(height: 8),
                          Text(_club!['description'] as String? ?? '',
                              style: TextStyle(fontSize: 16, color: kPrimaryColor)),
                        ],
                      ),
                    ),
                  ),

                  // ── Leader ──
                  ListTile(
                    leading: _leaderPic != null
                        ? CircleAvatar(
                            backgroundImage: NetworkImage(_leaderPic!),
                          )
                        : const CircleAvatar(child: Icon(Icons.person)),
                    title: Text(
                      _leaderName ?? _leaderId ?? 'Unknown',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text('Club Leader'),
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Text(
                      'Past Events',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: kPrimaryColor),
                    ),
                  ),

                  // ── Events List ──
                  if (_events.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: Text('No past events.')),
                    )
                  else
                    ListView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: _events.length + (_hasMore ? 1 : 0),
                      itemBuilder: (ctx, i) {
                        if (i == _events.length) {
                          // load more
                          _loadNextPage().then((_) => setState(() {}));
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Center(
                                child: CircularProgressIndicator()),
                          );
                        }
                        final ev = _events[i];
                        final dt = DateTime.parse(ev['event_date'] as String);
                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 2,
                          child: ListTile(
                            title: Text(ev['title'] as String? ?? '',
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(DateFormat('d MMM y, HH:mm').format(dt)),
                                if ((ev['description'] as String?)?.isNotEmpty ==
                                    true)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      ev['description'] as String,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                            ),
                            onTap: () {
                              // optionally show event details
                            },
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
    );
  }
}
