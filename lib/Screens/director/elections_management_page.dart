import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:digital_club_mangement/Screens/director/election_details.dart';
import 'package:digital_club_mangement/Screens/director/create_elections.dart';

class ElectionsManagementPage extends StatefulWidget {
  const ElectionsManagementPage({super.key});

  @override
  State<ElectionsManagementPage> createState() =>
      _ElectionsManagementPageState();
}

class _ElectionsManagementPageState extends State<ElectionsManagementPage> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _elections = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchElections();
  }

  Future<void> _fetchElections() async {
    try {
      final response = await _supabase
          .from('elections')
          .select('id, club_id, nomination_start, nomination_end, voting_start, voting_end, clubs(name)')
          .order('nomination_start');
      if (!mounted) return;
      setState(() {
        _elections = List<Map<String, dynamic>>.from(response);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to fetch elections: $e')),
      );
    }
  }

  String _getStatus(Map<String, dynamic> e) {
    final now = DateTime.now();
    final nStart = DateTime.parse(e['nomination_start']);
    final nEnd = DateTime.parse(e['nomination_end']);
    final vStart = DateTime.parse(e['voting_start']);
    final vEnd = DateTime.parse(e['voting_end']);

    if (now.isBefore(nStart)) return "Upcoming";
    if (now.isAfter(nStart) && now.isBefore(nEnd)) return "Nomination Open";
    if (now.isAfter(nEnd) && now.isBefore(vStart)) return "Pending Voting";
    if (now.isAfter(vStart) && now.isBefore(vEnd)) return "Voting Open";
    return "Closed";
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('yyyy-MM-dd').format;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Elections', style: TextStyle(color: Colors.white)),
        backgroundColor: kPrimaryColor,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: alternateColor),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _elections.isEmpty
              ? const Center(child: Text('No elections created yet.'))
              : ListView.builder(
                  itemCount: _elections.length,
                  itemBuilder: (context, i) {
                    final e = _elections[i];
                    final status = _getStatus(e);
                    return InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ElectionDetailsPage(electionId: e['id']),
                          ),
                        ).then((_) => _fetchElections());
                      },
                      child: Card(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "📣 ${e['clubs']['name']}",
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Status: $status\n"
                                "Nomination: ${fmt(DateTime.parse(e['nomination_start']))} → ${fmt(DateTime.parse(e['nomination_end']))}\n"
                                "Voting: ${fmt(DateTime.parse(e['voting_start']))} → ${fmt(DateTime.parse(e['voting_end']))}",
                                style: const TextStyle(fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: kPrimaryColor,
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CreateElectionPage()),
          ).then((_) => _fetchElections());
        },
        tooltip: 'Create New Election',
        child: Icon(Icons.add, color: alternateColor),
      ),
    );
  }
}
