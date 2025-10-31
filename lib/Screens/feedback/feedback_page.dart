// lib/Screens/feedback/feedback_page.dart

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/constants.dart';  // make sure alternateColor & kPrimaryColor live here

class FeedbackPage extends StatefulWidget {
  const FeedbackPage({super.key});

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  final _formKey = GlobalKey<FormState>();

  // ── Existing fields ──
  String _type = 'feedback';
  String _content = '';
  bool _isSending = false;

  // ── NEW: club list & selection ──
  List<Map<String, dynamic>> _myClubs = []; // each element: { 'id': int, 'name': String }
  int? _selectedClubId; // store the chosen club's ID

  @override
  void initState() {
    super.initState();
    _loadMyClubs();
  }

  /// ── NEW METHOD: load all clubs where the current user is an accepted member ──
  Future<void> _loadMyClubs() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;
    if (user == null) {
      setState(() => _myClubs = []);
      return;
    }

    try {
      // 1) fetch all club_id values for this user where type = 'accepted'
      final membershipRows = await supabase
          .from('club_membership')
          .select('club_id')
          .eq('user_id', user.id)
          .eq('type', 'accepted'); // only accepted membership

      final clubIds = (membershipRows as List)
          .map((row) => row['club_id'] as int)
          .toList();

      if (clubIds.isEmpty) {
        // no clubs
        setState(() => _myClubs = []);
        return;
      }

      // 2) fetch those clubs' names
      final clubRows = await supabase
          .from('clubs')
          .select('id, name')
          .in_('id', clubIds)
          .order('name', ascending: true);

      // cast to List<Map<String,dynamic>>
      final clubsList = (clubRows as List).cast<Map<String, dynamic>>();

      setState(() {
        _myClubs = clubsList;
        // By default, pick the first one if none selected
        if (_myClubs.isNotEmpty) {
          _selectedClubId = _myClubs.first['id'] as int;
        }
      });
    } catch (e) {
      debugPrint('Error loading user clubs: $e');
      setState(() => _myClubs = []);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    setState(() => _isSending = true);
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;

    // ── Build the row to insert ──
    final row = <String, Object?>{
      'type': _type,
      'content': _content,
      // If type is 'complaint' (anonymous), user_id = null; else use signed-in user
      'user_id': (_type == 'complaint') ? null : user?.id,
      // ── NEW: include club_id if one is selected
      'club_id': _selectedClubId,
    };

    try {
      await supabase.from('feedback').insert(row);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thank you for your input!')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to send: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        iconTheme: IconThemeData(color: alternateColor),
        title: const Text('Feedback & Suggestions', style: TextStyle(color: Colors.white)),
        backgroundColor: kPrimaryColor,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // ── NEW: Club dropdown. Show only if user has >=1 club ──
              if (_myClubs.isNotEmpty) ...[
                DropdownButtonFormField<int>(
                  value: _selectedClubId,
                  decoration: const InputDecoration(labelText: 'Select Club'),
                  items: _myClubs.map((c) {
                    return DropdownMenuItem<int>(
                      value: c['id'] as int,
                      child: Text(c['name'] as String),
                    );
                  }).toList(),
                  onChanged: (v) => setState(() => _selectedClubId = v),
                  validator: (v) {
                    // if you want to require club selection, uncomment this:
                    // return (v == null) ? 'Please select a club' : null;
                    return null;
                  },
                ),
                const SizedBox(height: 16),
              ],

              // ── Existing Type dropdown ──
              DropdownButtonFormField<String>(
                value: _type,
                decoration: const InputDecoration(labelText: 'Type'),
                items: const [
                  DropdownMenuItem(value: 'feedback', child: Text('Feedback')),
                  DropdownMenuItem(value: 'suggestion', child: Text('Suggestion')),
                  DropdownMenuItem(value: 'complaint', child: Text('Complaint (anonymous)')),
                ],
                onChanged: (v) => setState(() => _type = v!),
              ),
              const SizedBox(height: 16),

              // ── Existing Content field ──
              TextFormField(
                maxLines: 5,
                style: const TextStyle(color: kPrimaryColor),
                decoration: const InputDecoration(
                  labelText: 'Your message',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: kPrimaryColor),
                ),
                validator: (s) => (s == null || s.trim().isEmpty) ? 'Please enter something' : null,
                onSaved: (s) => _content = s!.trim(),
              ),
              const SizedBox(height: 24),

              // ── Existing Send button ──
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimaryColor,
                    foregroundColor: alternateColor,
                  ),
                  onPressed: _isSending ? null : _submit,
                  child: _isSending
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Send'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
