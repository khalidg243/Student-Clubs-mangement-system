// lib/screens/director/add_club.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../constants.dart';

class AddClubScreen extends StatefulWidget {
  /// If non-null, we populate the form with this club's data and update on save.
  final Map<String, dynamic>? clubData;

  const AddClubScreen({super.key, this.clubData});

  @override
  // ignore: library_private_types_in_public_api
  _AddClubScreenState createState() => _AddClubScreenState();
}

class _AddClubScreenState extends State<AddClubScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;

  String? _logoPath;
  bool _saving = false;
  bool _uploading = false;
  bool _usersLoading = true;

  final _picker = ImagePicker();
  final _supabase = Supabase.instance.client;

  List<Map<String, dynamic>> _users = [];
  String? _selectedLeaderId;

  @override
  void initState() {
    super.initState();
    final data = widget.clubData;
    _nameCtrl = TextEditingController(text: data?['name'] as String? ?? '');
    _descCtrl = TextEditingController(text: data?['description'] as String? ?? '');
    _selectedLeaderId = data?['leader'] as String?;

    // set default or network logo
    final logoField = data?['logo'] as String?;
    if (logoField != null && logoField.startsWith('http')) {
      _logoPath = logoField;
    } else {
      _logoPath = 'assets/images/default_club_logo.png';
    }

    // load users for the dropdown
    _fetchUsers();
  }

  /// Load all users (id and name)
  Future<void> _fetchUsers() async {
    try {
      // using 'users' table
      final data = await _supabase.from('users').select('id, name');
      debugPrint('Fetched users: $data');
      setState(() {
        _users = List<Map<String, dynamic>>.from(data);
        _usersLoading = false;
      });
    } catch (e) {
      debugPrint('Error fetching users: $e');
      if (mounted) setState(() => _usersLoading = false);
    }
  }

  /// Pick an image from gallery and upload to `avatars` bucket.
  Future<void> _pickAndUploadLogo() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    setState(() => _uploading = true);
    try {
      final file = File(picked.path);
      // Ensure unique file name and path within the 'club_logos' folder
      final fileName = 'club_logos/${DateTime.now().millisecondsSinceEpoch}_${picked.name}';
      
      // Upload the file to the 'avatars' bucket, in the 'club_logos' folder
      await _supabase.storage.from('avatars').upload(fileName, file,
        fileOptions: const FileOptions(cacheControl: '3600', upsert: true));
      
      // Get the public URL for the uploaded file
      final public = _supabase.storage.from('avatars').getPublicUrl(fileName);
      
      setState(() => _logoPath = public);
    } catch (e) {
      debugPrint('Upload error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to upload logo')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  /// Save new or updated club.
  Future<void> _saveClub() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      // check if chosen leader is already leader in another club
      final existing = await _supabase
          .from('club_membership')
          .select('club_id')
          .eq('user_id', _selectedLeaderId)
          .eq('is_leader', true)
          .maybeSingle();

      if (existing != null) {
        final existingClubId = existing['club_id'] as int?;
        if (widget.clubData == null || existingClubId != widget.clubData!['id']) {
          if (mounted) {ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('This user is already a leader in another club.')),
          );}
          setState(() => _saving = false);
          return;
        }
      }

      final payload = {
        'name': _nameCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'leader': _selectedLeaderId,
        'logo': _logoPath!,
      };

      if (widget.clubData == null) {
        await _supabase.from('clubs').insert(payload);
      } else {
        final id = widget.clubData!['id'];
        await _supabase.from('clubs').update(payload).eq('id', id);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.clubData == null ? 'Club created successfully!' : 'Club updated successfully!',
          ),
        ),
      );
      Navigator.pop(context, true);
    } on PostgrestException catch (e) { // Catch PostgrestException specifically
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.message}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unexpected error, please try again')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.clubData != null;

    Widget logoWidget;
    if (_uploading) {
      logoWidget = const CircleAvatar(
        radius: 60,
        child: CircularProgressIndicator(),
      );
    } else if (_logoPath!.startsWith('http')) {
      logoWidget = CircleAvatar(
        radius: 60,
        backgroundImage: NetworkImage(_logoPath!),
      );
    } else {
      logoWidget = CircleAvatar(
        radius: 60,
        backgroundImage: AssetImage(_logoPath!),
      );
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        iconTheme: IconThemeData(color: alternateColor),
        title: Text(
          isEdit ? 'Edit Club' : 'Create Club',
          style: TextStyle(color: alternateColor),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Logo picker
            GestureDetector(
              onTap: _pickAndUploadLogo,
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  logoWidget,
                  if (!_uploading)
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: kPrimaryColor,
                      child: const Icon(Icons.edit, color: Colors.white),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Club Name',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _descCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 3,
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),

                  // Leader dropdown or loading indicator
                  _usersLoading
                      ? const CircularProgressIndicator()
                      : DropdownButtonFormField<String>(
                          value: _selectedLeaderId,
                          decoration: const InputDecoration(
                            labelText: 'Leader',
                            border: OutlineInputBorder(),
                          ),
                          items: _users.map((u) {
                            return DropdownMenuItem<String>(
                              value: u['id'] as String,
                              child: Text(u['name'] as String),
                            );
                          }).toList(),
                          onChanged: (val) => setState(() => _selectedLeaderId = val),
                          validator: (v) => v == null ? 'Required' : null,
                        ),
                  const SizedBox(height: 24),

                  ElevatedButton(
                    onPressed: _saving ? null : _saveClub,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimaryColor,
                      foregroundColor: alternateColor,
                      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 14),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(isEdit ? 'Save Changes' : 'Create Club'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}