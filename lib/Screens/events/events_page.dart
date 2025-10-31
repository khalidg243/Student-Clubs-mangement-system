// lib/Screens/events/events_page.dart

import 'package:digital_club_mangement/Screens/events/event_view_page.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:digital_club_mangement/constants.dart';

class EventsPage extends StatefulWidget {
  const EventsPage({super.key}); // Used super parameter

  @override
  EventsPageState createState() => EventsPageState(); // Made class public
}

class EventsPageState extends State<EventsPage> {
  late Future<List<dynamic>> _upcomingEventsFuture;
  late Future<List<dynamic>> _previousEventsFuture;

  @override
  void initState() {
    super.initState();
    _upcomingEventsFuture = _fetchEvents(upcoming: true);
    _previousEventsFuture = _fetchEvents(upcoming: false);
  }

 Future<List<dynamic>> _fetchEvents({ required bool upcoming }) async {
  final supabase = Supabase.instance.client;
  final user = supabase.auth.currentUser;
  if (user == null) return [];

  // 1️⃣ Which clubs is this user in?
  final memRes = await supabase
    .from('club_membership')
    .select('club_id')
    .eq('user_id', user.id)
    .in_('type', ['accepted', 'pending termination']);
  final memberships = memRes as List<dynamic>;
  if (memberships.isEmpty) return [];

  // 2️⃣ Build your list of club IDs (as strings) + "0" for general
  final clubIds = <String>{
    for (var m in memberships) (m['club_id'] as int).toString(),
    '0',
  }.toList();

  // 3️⃣ Fetch the events for those club IDs
  final nowIso = DateTime.now().toUtc().toIso8601String();
  var builder = supabase
    .from('events')
    .select()                     // returns List<Map<String,dynamic>>
    .eq('status', 'confirmed')
    .in_('club', clubIds);

  if (upcoming) {
    builder = builder.gte('event_date', nowIso);
  } else {
    builder = builder.lt('event_date', nowIso);
  }

  // **No .execute(), no .error/.data** – the builder itself is awaitable
  final events = await builder
    .order('event_date', ascending: upcoming) as List<dynamic>;

  // 4️⃣ Find which club IDs actually appeared in your events
  final usedClubIds = <String>{
    for (var e in events) (e['club'] as String),
  }.toList();

  // 5️⃣ Fetch those clubs
  final clubsList = await supabase
    .from('clubs')
    .select('id,name,logo')       // returns List<Map<String,dynamic>>
    .in_('id', usedClubIds) as List<dynamic>;

  // 6️⃣ Build a lookup from string-ID → {name,logo}
  final clubMap = <String, Map<String,String?>>{
    for (var c in clubsList)
      (c['id'] as int).toString(): {
        'name': c['name'] as String?,
        'logo': c['logo'] as String?,
      }
  };

  // 7️⃣ Merge into each event
  for (var e in events) {
    final cid = e['club'] as String;
    if (cid == '0') {
      e['club_name'] = 'General';
      e['club_logo'] = null;
    } else {
      e['club_name'] = clubMap[cid]?['name'];
      e['club_logo'] = clubMap[cid]?['logo'];
    }
  }

  return events;
}


  Widget _buildEventList(Future<List<dynamic>> future) {
    return FutureBuilder<List<dynamic>>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: kPrimaryLightColor),
          );
        }
        if (snap.hasError) {
          return Center(child: Text('Error: ${snap.error}'));
        }
        final events = snap.data!;
        if (events.isEmpty) {
          return const Center(child: Text('No events found.'));
        }
        return ListView.builder(
          itemCount: events.length,
         
         itemBuilder: (context, i) {
  final e = events[i] as Map<String, dynamic>;

  // ← pull from the merged values, not a nested “clubs” field:
  final clubName = e['club_name'] as String?;
  final clubLogo = e['club_logo'] as String?;

  final dt = DateTime.parse(e['event_date']).toLocal();
  final formatted = DateFormat('MMM dd, yyyy – hh:mm a').format(dt);

  return Card(
    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    child: ListTile(
      leading: clubLogo != null && clubLogo.isNotEmpty
        ? CircleAvatar(backgroundImage: NetworkImage(clubLogo))
        : null,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(e['title'] ?? 'No Title'),
          if (clubName != null) ...[
            const SizedBox(height: 4),
            Text(
              clubName,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
            ),
          ],
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          Text(formatted, style: const TextStyle(fontSize: 12)),
          if (e['description'] != null) ...[
            const SizedBox(height: 4),
            Text(e['description']),
          ],
        ],
      ),
       onTap: () {
     Navigator.of(context).push( 
       MaterialPageRoute( 
         builder: (_) => EventViewPage( 
           eventData: e, 
         ), 
       ), 
     ); 
   },
    ),
  );
},
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: kPrimaryColor,
          iconTheme: const IconThemeData(color: alternateColor),
          title: const Text('Events', style: TextStyle(color: Colors.white)),
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            tabs: [
              Tab(text: 'Upcoming'),
              Tab(text: 'Previous'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildEventList(_upcomingEventsFuture),
            _buildEventList(_previousEventsFuture),
          ],
        ),
      ),
    );
  }
}