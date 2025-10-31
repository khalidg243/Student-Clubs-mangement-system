// lib/screens/director/clubs.dart

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../constants.dart';
import 'add_club.dart';  // ← your unified form

class DirectorClubsPage extends StatefulWidget {
  const DirectorClubsPage({super.key});

  @override
  // ignore: library_private_types_in_public_api
  _DirectorClubsPageState createState() => _DirectorClubsPageState();
}

class _DirectorClubsPageState extends State<DirectorClubsPage> {
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _clubs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchClubs();
  }

Future<void> _fetchClubs([String? q]) async {
  if (!mounted) return;
  setState(() => _loading = true);
  try {
    final data = await Supabase.instance.client
        .from('clubs')
        .select<List<Map<String, dynamic>>>('id, name, description')
        .ilike('name', q?.isNotEmpty == true ? '%${q!.trim()}%' : '%');
    if (!mounted) {
      // If the widget is unmounted after the async call, we still don't want to set state.
      // We can return here without issue since we are still in the try block.
      return;
    }
    setState(() => _clubs = data);
    // Set loading to false here on successful data fetch
    setState(() => _loading = false);
  } catch (e) {
    debugPrint('Error loading clubs: $e');
    // Set loading to false here even if an error occurs
    if (mounted) { // Check mounted before setState in catch block as well
      setState(() => _loading = false);
    }
  }
  // No finally block needed for setting _loading = false anymore
}

  /// Fetch full club record (including `leader` and `logo`) before editing
  Future<Map<String, dynamic>?> _fetchClubById(int id) async {
    try {
      final res = await Supabase.instance.client
          .from('clubs')
          .select('id, name, description, leader, logo')
          .eq('id', id)
          .single();
      return res as Map<String, dynamic>?;
    } catch (e) {
      debugPrint('Error fetching club details: \$e');
      return null;
    }
  }

  Future<void> _navigateToAddOrEdit([Map<String, dynamic>? club]) async {
    Map<String, dynamic>? clubData = club;

    if (club != null) {
      // Pull full details including `leader` and `logo`
      clubData = await _fetchClubById(club['id'] as int);
      if (clubData == null) return;
    }

    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddClubScreen(clubData: clubData),
      ),
    );
    if (changed == true && mounted) {
      _fetchClubs(_searchController.text);
    }
  }

  Future<void> _deleteClub(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Club'),
        content: const Text('Are you sure you want to delete this club and all its data?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true),  child: const Text('Delete')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _loading = true);
    try {
      final client = Supabase.instance.client;
      // cascade deletes:
      await client.from('club_membership').delete().eq('club_id', id);
      await client.from('events').delete().eq('club_id', id);
      // … more tables as needed …

      await client.from('clubs').delete().eq('id', id);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Club and all related data deleted')),
      );
      _fetchClubs(_searchController.text);
    } catch (e) {
      debugPrint('Error deleting club cascade: \$e');
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to delete club')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        iconTheme: IconThemeData(color: alternateColor),
        title: const Text('Manage Clubs', style: TextStyle(color: Colors.white)),
      ),
      body: Column(
        children: [
          // ── Search bar ──
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search clubs…',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onChanged: (q) => _fetchClubs(q),
            ),
          ),

          // ── Club list ──
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _clubs.isEmpty
                    ? const Center(child: Text('No clubs found'))
                    : ListView.builder(
                        itemCount: _clubs.length,
                        itemBuilder: (_, i) {
                          final c = _clubs[i];
                          final id = c['id'] as int;
                          final name = c['name'] as String;
                          final desc = c['description'] as String? ?? '';
                          return ListTile(
                            title: Text(name),
                            subtitle: Text(desc),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit, color: Colors.blue),
                                  onPressed: () => _navigateToAddOrEdit(c),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red),
                                  onPressed: () => _deleteClub(id),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),

      // ── FAB to add a new club ──
      floatingActionButton: FloatingActionButton(
        backgroundColor: kPrimaryColor,
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () => _navigateToAddOrEdit(),
      ),
    );
  }
}
