// lib/screens/director/director_events_screen.dart

import 'package:digital_club_mangement/Screens/director/event_detail_page.dart';
import 'package:digital_club_mangement/Screens/leader/add_event.dart';
import 'package:flutter/material.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';


class DirectorEventsScreen extends StatefulWidget {
  const DirectorEventsScreen({super.key});

  @override
  DirectorEventsScreenState createState() => DirectorEventsScreenState();
}

class DirectorEventsScreenState extends State<DirectorEventsScreen> {
  // Function to fetch events based on status.
  Future<List<dynamic>> _fetchEvents(String status) async {
    debugPrint("Starting fetch for events with status: $status");
    try {
      final data = await Supabase.instance.client
          .from('events')
          .select('*')
          .eq('status', status)
          .order('event_date', ascending: true);

      debugPrint("Response for status '$status': $data");

      if (data == null) {
        debugPrint("No data returned for status '$status'.");
        return [];
      }

      debugPrint("Successfully fetched events for status '$status'. Total events: ${(data as List).length}");
      return data;
    } catch (error) {
      debugPrint("Exception fetching events for status '$status': $error");
      return [];
    }
  }



  // Function to update the status of an event.
  Future<void> _updateEventStatus(String eventId, String newStatus) async {
    debugPrint("Updating event $eventId to status $newStatus");
    try {
      final updatedData = await Supabase.instance.client
          .from('events')
          .update({'status': newStatus})
          .eq('id', eventId)
          .select();

      debugPrint("Successfully updated event $eventId to status $newStatus");
      debugPrint("Update response: $updatedData");

      setState(() {});
    } catch (e) {
      debugPrint("Error updating event status: $e");
    }
  }

  // Function to show a confirmation dialog.
  void _showConfirmationDialog(String action, VoidCallback onConfirm) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Confirm Action"),
        content: Text("Are you sure you want to $action?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              onConfirm();
            },
            child: const Text("Yes"),
          ),
        ],
      ),
    );
  }

  // Build the list of events for a given status.
  Widget _buildEventList(String status) {
    return FutureBuilder<List<dynamic>>(
      future: _fetchEvents(status),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}"));
        }
        final events = snapshot.data;
        if (events == null || events.isEmpty) {
          return const Center(child: Text("No events found."));
        }

        return RefreshIndicator(
          color: kPrimaryLightColor,
          onRefresh: () async {
            // simply rebuilds, triggering FutureBuilder → re-fetch
            setState(() {});
          },
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: events.length,
            itemBuilder: (context, index) {
              final event = events[index] as Map<String, dynamic>;

              // 1) parse & format date
              final raw = event['event_date'] as String;
              final date = DateTime.parse(raw).toLocal();
              final formattedDate = DateFormat.yMMMMEEEEd()
                  .add_jm()
                  .format(date);
              final cost = event['estimated_cost'];
              final curr = event['currency'] as String?;
              if (event['status'] == 'pending') {
  // ─── Pending: navigate into a full‐screen detail page ───
  return InkWell(
    onTap: () {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => EventDetailPage(
            eventData: event,
            onStatusChanged: (newStatus) {
              // When detail page changes status, refresh this list
              _updateEventStatus(event['id'] as String, newStatus);
            },
          ),
        ),
      );
    },
    child: Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      elevation: 1,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        title: Text(event['title'] ?? 'No title'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(formattedDate,
                style: const TextStyle(fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            if ((event['description'] as String?)?.isNotEmpty ?? false)
              Text("Description: ${event['description']}"),
            if ((event['location'] as String?)?.isNotEmpty ?? false)
              Text("Location: ${event['location']}"),
            if (cost != null && curr != null)
              Text("Cost: $cost $curr"),
          ],
        ),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
      ),
    ),
  );
} else {
  // ─── Declined or Confirmed: keep the old ExpansionTile as-is ───
  return Card(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: ExpansionTile(
      title: Text(event['title'] ?? 'No title'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(formattedDate,
              style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          if ((event['description'] as String?)?.isNotEmpty ?? false)
            Text("Description: ${event['description']}"),
          if ((event['location'] as String?)?.isNotEmpty ?? false) ...[
            const SizedBox(height: 4),
            Text("Location: ${event['location']}"),
          ],
          if (cost != null && curr != null) ...[
            const SizedBox(height: 4),
            Text("Cost: $cost $curr"),
          ],
        ],
      ),
      children: [
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Center(
            child: ElevatedButton(
                 style: ElevatedButton.styleFrom( 
                   backgroundColor: kPrimaryColor, 
                   foregroundColor: Colors.white, 
                 ), 
                 onPressed: () { 
                   _showConfirmationDialog( 
                     "change to pending", 
                     () => _updateEventStatus(event['id'] as String, 'pending'), 
                   ); 
                 }, 
                 child: const Text("Change to Pending"),
          ),
        ),
    )],
    ),
  );
}
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon:
                Icon(Icons.arrow_back, color: alternateColor),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: const Text("Events",
              style: TextStyle(color: Colors.white)),
          backgroundColor: kPrimaryColor,
          bottom: TabBar(
            indicatorColor: kPrimaryLightColor,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: const [
              Tab(text: "Pending"),
              Tab(text: "Declined"),
              Tab(text: "Confirmed"),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildEventList("pending"),
            _buildEventList("declined"),
            _buildEventList("confirmed"),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          backgroundColor: kPrimaryColor,
          child: const Icon(Icons.add, color: Colors.white),
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AddEventScreen(),
              ),
            );
          },
        ),
      ),
    );
  }
}