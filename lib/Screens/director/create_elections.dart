import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/constants.dart';

class CreateElectionPage extends StatefulWidget {
  const CreateElectionPage({super.key});

  @override
  State<CreateElectionPage> createState() => _CreateElectionPageState();
}

class _CreateElectionPageState extends State<CreateElectionPage> {
  final _formKey = GlobalKey<FormState>();
  final _nomStartController = TextEditingController();
  final _nomEndController = TextEditingController();
  final _voteStartController = TextEditingController();
  final _voteEndController = TextEditingController();

  int? _selectedClubId;
  List<Map<String, dynamic>> _clubs = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _fetchClubs();
  }

  Future<void> _fetchClubs() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    final response = await Supabase.instance.client
        .from('clubs')
        .select('id, name');

    setState(() {
      _clubs = List<Map<String, dynamic>>.from(response);
    });
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      controller.text = picked.toIso8601String().split('T')[0];
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _selectedClubId == null) return;

    setState(() => _loading = true);
    try {
      await Supabase.instance.client.from('elections').insert({
        'club_id': _selectedClubId,
        'nomination_start': _nomStartController.text,
        'nomination_end': _nomEndController.text,
        'voting_start': _voteStartController.text,
        'voting_end': _voteEndController.text,
      });
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        title: const Text("Create Election", style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: alternateColor),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      decoration: InputDecoration(
                        labelText: 'Select Club',
                        filled: true,
                        fillColor: theme.colorScheme.surface,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.colorScheme.outline),
                        ),
                        labelStyle: TextStyle(color: theme.colorScheme.onSurface),
                      ),
                      value: _selectedClubId,
                      items: _clubs.map<DropdownMenuItem<int>>((club) {
                        return DropdownMenuItem<int>(
                          value: club['id'] as int,
                          child: Text(
                            club['name'] as String,
                            style: TextStyle(color: theme.colorScheme.onSurface),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) => setState(() => _selectedClubId = val),
                      validator: (val) => val == null ? 'Please select a club' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _nomStartController,
                      readOnly: true,
                      decoration: InputDecoration(
                        labelText: 'Nomination Start',
                        filled: true,
                        fillColor: theme.colorScheme.surface,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.colorScheme.outline),
                        ),
                        labelStyle: TextStyle(color: theme.colorScheme.onSurface),
                      ),
                      style: TextStyle(color: theme.colorScheme.onSurface),
                      onTap: () => _pickDate(_nomStartController),
                      validator: (val) => val!.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _nomEndController,
                      readOnly: true,
                      decoration: InputDecoration(
                        labelText: 'Nomination End',
                        filled: true,
                        fillColor: theme.colorScheme.surface,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.colorScheme.outline),
                        ),
                        labelStyle: TextStyle(color: theme.colorScheme.onSurface),
                      ),
                      style: TextStyle(color: theme.colorScheme.onSurface),
                      onTap: () => _pickDate(_nomEndController),
                      validator: (val) => val!.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _voteStartController,
                      readOnly: true,
                      decoration: InputDecoration(
                        labelText: 'Voting Start',
                        filled: true,
                        fillColor: theme.colorScheme.surface,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.colorScheme.outline),
                        ),
                        labelStyle: TextStyle(color: theme.colorScheme.onSurface),
                      ),
                      style: TextStyle(color: theme.colorScheme.onSurface),
                      onTap: () => _pickDate(_voteStartController),
                      validator: (val) => val!.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _voteEndController,
                      readOnly: true,
                      decoration: InputDecoration(
                        labelText: 'Voting End',
                        filled: true,
                        fillColor: theme.colorScheme.surface,
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: theme.colorScheme.outline),
                        ),
                        labelStyle: TextStyle(color: theme.colorScheme.onSurface),
                      ),
                      style: TextStyle(color: theme.colorScheme.onSurface),
                      onTap: () => _pickDate(_voteEndController),
                      validator: (val) => val!.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kPrimaryColor,
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                      ),
                      icon: const Icon(Icons.check, color: alternateColor),
                      label: const Text('Create Election', style: TextStyle(color: alternateColor)),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
