import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/constants.dart';

class ElectionResultsPage extends StatefulWidget {
  final int electionId;

  const ElectionResultsPage({super.key, required this.electionId});

  @override
  State<ElectionResultsPage> createState() => _ElectionResultsPageState();
}

class _ElectionResultsPageState extends State<ElectionResultsPage> {
  List<Map<String, dynamic>> _results = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchResults();
  }

  Future<void> _fetchResults() async {
    try {
      // Call the server-side aggregation function
      final data = await Supabase.instance.client.rpc(
        'get_election_results',
        params: {'election_id': widget.electionId},
      );

      if (!mounted) return;
      setState(() {
        _results = List<Map<String, dynamic>>.from(data);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading results: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        iconTheme: const IconThemeData(color: alternateColor),
        title: const Text(
          'Election Results',
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _results.isEmpty
              ? const Center(
                  child: Text('No nominations or votes recorded.'),
                )
              : ListView.builder(
                  itemCount: _results.length,
                  itemBuilder: (context, index) {
                    final row = _results[index];
                    final candidateName = row['candidate_name'] as String;
                    final voteCount = row['vote_count'] as int;
                    return ListTile(
                      leading: CircleAvatar(
                        child: Text('#${index + 1}'),
                      ),
                      title: Text(candidateName),
                      trailing: Text('Votes: $voteCount'),
                    );
                  },
                ),
    );
  }
}
