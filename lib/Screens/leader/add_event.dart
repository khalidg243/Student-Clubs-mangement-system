import 'package:flutter/material.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:file_picker/file_picker.dart'; // Import file_picker
import 'dart:io'; // For File class

class AddEventScreen extends StatefulWidget {
  final Map<String, dynamic>? eventData;
  final bool isEditing;

  const AddEventScreen({
    super.key,
    this.eventData,
    this.isEditing = false,
  });

  @override
  AddEventScreenState createState() => AddEventScreenState();
}

class AddEventScreenState extends State<AddEventScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _dateController = TextEditingController();

  String? _title;
  String? _description;
  String? _participants;
  String? _needs;
  String _status = 'pending';
  String? _location;
  String? _estimatedCost;
  String _selectedCurrency = 'TL';

  final DateTime _requestDate = DateTime.now();
  DateTime? _eventDate;

  // Club selection
  bool _loadingClubs = true;
  String? _userRole;
  String? _userId;
  List<Map<String, dynamic>> _clubs = [];
  String? _selectedClubId;
  String? _fixedClubName;

  // File handling for general attachments
  List<File> _selectedFiles = [];
  List<String> _uploadedUrls = []; // To store URLs from Supabase after upload

  // New: File handling for event poster
  File? _selectedPosterFile;
  String? _eventPosterUrl; // To store the URL of the event poster

  final _supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _initUserAndClubs();

    if (widget.isEditing && widget.eventData != null) {
      final e = widget.eventData!;
      _title = e['title'] as String?;
      _description = e['description'] as String?;
      _participants = e['participants'] as String?;
      _needs = e['needs'] as String?;
      _location = e['location'] as String?;
      _estimatedCost =
          (e['estimated_cost'] != null) ? (e['estimated_cost'].toString()) : null;
      _selectedCurrency = (e['currency'] as String?) ?? 'TL';
      _status = (e['status'] as String?) ?? 'pending';
      _selectedClubId = (e['club'] as String?);

      if (e['event_date'] != null) {
        final dt = DateTime.parse(e['event_date'] as String).toLocal();
        _eventDate = dt;
        _dateController.text = DateFormat('yyyy-MM-dd HH:mm').format(dt);
      }

      // Load existing uploaded URLs if in edit mode
      if (e['uploaded_urls'] != null) {
        _uploadedUrls = List<String>.from(e['uploaded_urls']);
      }

      // New: Load existing event poster URL if in edit mode
      _eventPosterUrl = e['event_poster'] as String?;
    }
  }

  Future<void> _initUserAndClubs() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      setState(() => _loadingClubs = false);
      return;
    }
    _userId = user.id;

    try {
      final roleRes = await _supabase
          .from('users')
          .select('role')
          .eq('id', _userId)
          .single();
      _userRole = (roleRes as Map<String, dynamic>)['role'] as String?;
    } catch (e) {
      debugPrint('Error fetching user role: $e');
    }

    if (_userRole == 'director') {
      try {
        final clubData = await _supabase.from('clubs').select('id, name');
        _clubs = List<Map<String, dynamic>>.from(clubData);
      } catch (e) {
        debugPrint('Error fetching clubs: $e');
      }
    } else {
      try {
        final membership = await _supabase
            .from('club_membership')
            .select('club_id')
            .eq('user_id', _userId)
            .eq('is_leader', true)
            .maybeSingle();
        if (membership != null) {
          final clubId = (membership as Map<String, dynamic>)['club_id'] as int;
          _selectedClubId = clubId.toString();
          final clubRec = await _supabase
              .from('clubs')
              .select('name')
              .eq('id', clubId)
              .single();
          _fixedClubName = (clubRec as Map<String, dynamic>)['name'] as String;
        }
      } catch (e) {
        debugPrint('Error fetching membership: $e');
      }
    }

    setState(() => _loadingClubs = false);
  }

  @override
  void dispose() {
    _dateController.dispose();
    super.dispose();
  }

  /// Function to pick general files (documents, multiple images)
  Future<void> _pickFiles() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf', 'doc', 'docx'],
      );

      if (!mounted) return; // Add mounted check
      if (result != null) {
        setState(() {
          _selectedFiles = result.paths.map((path) => File(path!)).toList();
        });
      }
    } catch (e) {
      debugPrint('Error picking files: $e');
      if (!mounted) return; // Add mounted check
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking files: $e')),
      );
    }
  }

  /// New: Function to pick a single image for the event poster
  Future<void> _pickPoster() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: false, // Only one file for the poster
        type: FileType.image, // Only image files
      );

      if (!mounted) return; // Add mounted check
      if (result != null && result.paths.first != null) {
        setState(() {
          _selectedPosterFile = File(result.paths.first!);
          _eventPosterUrl = null; // Clear existing URL if a new file is picked
        });
      }
    } catch (e) {
      debugPrint('Error picking poster: $e');
      if (!mounted) return; // Add mounted check
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking poster: $e')),
      );
    }
  }

  /// Function to upload general files to Supabase Storage
/// Function to upload general files to Supabase Storage
Future<List<String>> _uploadFiles() async {
  List<String> urls = [];
  if (_selectedFiles.isEmpty) {
    return urls;
  }

  for (var file in _selectedFiles) {
    // Ensure the path includes 'attachments/' for the folder
    final fileName = 'attachments/${DateTime.now().millisecondsSinceEpoch}-${file.path.split('/').last}';
    try {
      // CHANGE THIS LINE:
      await _supabase.storage.from('club-documents-bucket').upload( // Changed from 'event_attachments'
          fileName,
          file,
          fileOptions: const FileOptions(upsert: true),
      );
      // AND THIS LINE:
      final publicUrl = _supabase.storage.from('club-documents-bucket').getPublicUrl(fileName); // Changed from 'event_attachments'
      urls.add(publicUrl);
    } on StorageException catch (e) {
      debugPrint('Supabase Storage Error uploading file: ${e.message}');
      if (!mounted) return urls;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to upload file: ${e.message}')),
      );
    } catch (e) {
      debugPrint('Error uploading file: $e');
      if (!mounted) return urls;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to upload file: $e')),
      );
    }
  }
  return urls;
}

  /// New: Function to upload the event poster to Supabase Storage
  Future<String?> _uploadPoster() async {
    if (_selectedPosterFile == null) {
      return _eventPosterUrl; // Return existing URL if no new file selected
    }

    final fileName =
        'posters/${DateTime.now().millisecondsSinceEpoch}-${_selectedPosterFile!.path.split('/').last}';
    try {
      await _supabase.storage.from('club-documents-bucket').upload(
            fileName,
            _selectedPosterFile!,
            fileOptions: const FileOptions(upsert: true),
          );
      final publicUrl = _supabase.storage.from('club-documents-bucket').getPublicUrl(fileName);
      return publicUrl;
    } on StorageException catch (e) {
      debugPrint('Supabase Storage Error uploading poster: ${e.message}');
      if (!mounted) return null; // Add mounted check
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to upload poster: ${e.message}')),
      );
      return null;
    } catch (e) {
      debugPrint('Error uploading poster: $e');
      if (!mounted) return null; // Add mounted check
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to upload poster: $e')),
      );
      return null;
    }
  }

  Future<bool> _saveEvent() async {
    try {
      // Upload new files for general attachments
      List<String> newUploads = await _uploadFiles();
      // Combine existing URLs with new uploaded URLs
      List<String> finalUploadedUrls = [..._uploadedUrls, ...newUploads];

      // New: Upload the event poster
      String? finalEventPosterUrl = await _uploadPoster();
      if (_selectedPosterFile != null && finalEventPosterUrl == null) {
        // If a new poster was selected but upload failed, return false
        return false;
      }

      if (widget.isEditing && widget.eventData != null) {
        final eventId = widget.eventData!['id'] as String;
        await _supabase.from('events').update({
          'title': _title,
          'description': _description,
          'participants': _participants,
          'event_date': _eventDate!.toIso8601String(),
          'needs': _needs,
          'club': _selectedClubId,
          'status': _status,
          'location': _location,
          'estimated_cost': int.tryParse(_estimatedCost ?? '') ?? 0, // Handle null/empty string
          'currency': _selectedCurrency,
          'uploaded_urls': finalUploadedUrls,
          'event_poster': finalEventPosterUrl, // Save the poster URL
        }).eq('id', eventId);
      } else {
        await _supabase.from('events').insert({
          'title': _title,
          'description': _description,
          'participants': _participants,
          'request_date': _requestDate.toIso8601String(),
          'event_date': _eventDate!.toIso8601String(),
          'needs': _needs,
          'club': _selectedClubId,
          'status': _status,
          'uploaded_urls': finalUploadedUrls,
          'location': _location,
          'estimated_cost': int.tryParse(_estimatedCost ?? '') ?? 0, // Handle null/empty string
          'currency': _selectedCurrency,
          'event_poster': finalEventPosterUrl, // Insert the poster URL
        });
      }
      return true;
    } catch (e) {
      debugPrint('Error saving/updating event: $e');
      if (!mounted) return false; // Add mounted check
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving event: $e')),
      );
      return false;
    }
  }

  Future<void> _selectEventDateTime(BuildContext context) async {
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: _eventDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null) return;

    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_eventDate ?? DateTime.now()),
    );
    if (time == null) return;

    final dt = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      _eventDate = dt;
      _dateController.text = DateFormat('yyyy-MM-dd HH:mm').format(dt);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100], // Lighter background for the whole screen
      appBar: AppBar(
        title: Text(
          widget.isEditing ? 'Edit Event' : 'Add Event',
          style: const TextStyle(color: Colors.white),
        ),
        centerTitle: true,
        backgroundColor: kPrimaryColor,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _loadingClubs
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Center( // Center the ConstrainedBox
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.9,
                    maxHeight: double.infinity,
                  ),
                  child: Card( // Wrap the entire content in a Card
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 4,
                    margin: const EdgeInsets.symmetric(vertical: 16), // Add margin around the card
                    child: Padding(
                      padding: const EdgeInsets.all(16.0), // Apply padding to the content inside the card
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // New: Event Poster Section
                          GestureDetector(
                            onTap: _pickPoster,
                            child: Container(
                              width: 180,
                              height: 180,
                              decoration: BoxDecoration(
                                color: Colors.white, // Changed to white
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(color: kPrimaryColor, width: 2),
                              ),
                              child: _selectedPosterFile != null
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(13),
                                      child: Image.file(
                                        _selectedPosterFile!,
                                        fit: BoxFit.cover,
                                        width: 180,
                                        height: 180,
                                      ),
                                    )
                                  : (_eventPosterUrl != null && _eventPosterUrl!.isNotEmpty
                                      ? ClipRRect(
                                          borderRadius: BorderRadius.circular(13),
                                          child: Image.network(
                                            _eventPosterUrl!,
                                            fit: BoxFit.cover,
                                            width: 180,
                                            height: 180,
                                            errorBuilder: (context, error, stackTrace) =>
                                                const Icon(Icons.image, size: 80, color: kPrimaryColor),
                                          ),
                                        )
                                      : const Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.add_a_photo, size: 80, color: kPrimaryColor),
                                            Text('Add Poster', style: TextStyle(color: kPrimaryColor)),
                                          ],
                                        )),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Form(
                            key: _formKey,
                            child: Column(
                              children: [
                                // ── Title ──
                                TextFormField(
                                  initialValue: _title,
                                  decoration: InputDecoration(
                                    labelText: 'Title',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8), // Rounded corners
                                    ),
                                    filled: true,
                                    fillColor: Colors.white, // Changed to white
                                  ),
                                  validator: (v) =>
                                      v == null || v.isEmpty ? 'Please enter a title' : null,
                                  onSaved: (v) => _title = v,
                                ),
                                const SizedBox(height: 20),

                                // ── Description ──
                                TextFormField(
                                  initialValue: _description,
                                  decoration: InputDecoration(
                                    labelText: 'Description',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8), // Rounded corners
                                    ),
                                    filled: true,
                                    fillColor: Colors.white, // Changed to white
                                  ),
                                  maxLines: 3,
                                  validator: (v) => v == null || v.isEmpty
                                      ? 'Please enter a description'
                                      : null,
                                  onSaved: (v) => _description = v,
                                ),
                                const SizedBox(height: 20),

                                // ── Participants ──
                                TextFormField(
                                  initialValue: _participants,
                                  decoration: InputDecoration(
                                    labelText: 'Participants',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8), // Rounded corners
                                    ),
                                    filled: true,
                                    fillColor: Colors.white, // Changed to white
                                  ),
                                  onSaved: (v) => _participants = v,
                                ),
                                const SizedBox(height: 20),

                                // ── Event Date & Time ──
                                TextFormField(
                                  controller: _dateController,
                                  decoration: InputDecoration(
                                    labelText: 'Event Date & Time',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8), // Rounded corners
                                    ),
                                    filled: true,
                                    fillColor: Colors.white, // Changed to white
                                  ),
                                  readOnly: true,
                                  onTap: () => _selectEventDateTime(context),
                                  validator: (v) => v == null || v.isEmpty
                                      ? 'Please select a date & time'
                                      : null,
                                ),
                                const SizedBox(height: 20),

                                // ── Needs ──
                                TextFormField(
                                  initialValue: _needs,
                                  decoration: InputDecoration(
                                    labelText: 'Needs',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8), // Rounded corners
                                    ),
                                    filled: true,
                                    fillColor: Colors.white, // Changed to white
                                  ),
                                  validator: (v) =>
                                      v == null || v.isEmpty ? 'Please enter the event needs' : null,
                                  onSaved: (v) => _needs = v,
                                ),
                                const SizedBox(height: 20),

                                // ── Location ──
                                TextFormField(
                                  initialValue: _location,
                                  decoration: InputDecoration(
                                    labelText: 'Location',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8), // Rounded corners
                                    ),
                                    filled: true,
                                    fillColor: Colors.white, // Changed to white
                                  ),
                                  validator: (v) =>
                                      v == null || v.isEmpty ? 'Please enter a location' : null,
                                  onSaved: (v) => _location = v,
                                ),
                                const SizedBox(height: 20),

                                // ── Estimated Cost & Currency ──
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        initialValue: _estimatedCost,
                                        decoration: InputDecoration(
                                          labelText: 'Estimated Cost',
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8), // Rounded corners
                                          ),
                                          filled: true,
                                          fillColor: Colors.white, // Changed to white
                                        ),
                                        keyboardType: TextInputType.number,
                                        validator: (v) {
                                          if (v == null || v.isEmpty) return 'Enter cost';
                                          if (int.tryParse(v) == null) return 'Must be a number';
                                          return null;
                                        },
                                        onSaved: (v) => _estimatedCost = v,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: DropdownButtonFormField<String>(
                                        decoration: InputDecoration(
                                          labelText: 'Currency',
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8), // Rounded corners
                                          ),
                                          filled: true,
                                          fillColor: Colors.white, // Changed to white
                                        ),
                                        items: const [
                                          DropdownMenuItem(value: 'TL', child: Text('TL')),
                                          DropdownMenuItem(value: 'USD', child: Text('\$')),
                                          DropdownMenuItem(value: 'EUR', child: Text('€')),
                                          DropdownMenuItem(value: 'GBP', child: Text('£')),
                                        ],
                                        value: _selectedCurrency,
                                        onChanged: (v) => setState(() => _selectedCurrency = v!),
                                        onSaved: (v) => _selectedCurrency = v!,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),

                                // ── Club selection ──
                                if (_userRole == 'director')
                                  DropdownButtonFormField<String>(
                                    decoration: InputDecoration(
                                      labelText: 'Club',
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8), // Rounded corners
                                      ),
                                      filled: true,
                                      fillColor: Colors.white, // Changed to white
                                    ),
                                    items: [
                                      const DropdownMenuItem(
                                        value: '0',
                                        child: Text('All'),
                                      ),
                                      ..._clubs.map((c) {
                                        return DropdownMenuItem(
                                          value: (c['id'] as int).toString(),
                                          child: Text(c['name'] as String),
                                        );
                                      }),
                                    ],
                                    value: _selectedClubId,
                                    onChanged: (v) => setState(() => _selectedClubId = v),
                                    validator: (v) => v == null ? 'Please select a club' : null,
                                  )
                                else
                                  TextFormField(
                                    initialValue: _fixedClubName ?? '',
                                    decoration: InputDecoration(
                                      labelText: 'Club',
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8), // Rounded corners
                                      ),
                                      filled: true,
                                      fillColor: Colors.white, // Changed to white
                                    ),
                                    enabled: false,
                                  ),
                                const SizedBox(height: 20),

                                // --- File Upload Section (General Attachments) ---
                                ElevatedButton.icon(
                                  onPressed: _pickFiles,
                                  icon: Icon(Icons.upload_file),
                                  label: Text('Upload Pictures/Documents'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: kPrimaryColor,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8), // Rounded corners
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                // Display selected files
                                if (_selectedFiles.isNotEmpty)
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Selected Files:',
                                        style: TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                      ..._selectedFiles.map((file) => Padding(
                                            padding: const EdgeInsets.only(left: 8.0),
                                            child: Text(file.path.split('/').last),
                                          )),
                                    ],
                                  ),
                                // Display existing uploaded URLs in edit mode
                                if (widget.isEditing && _uploadedUrls.isNotEmpty)
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 10),
                                      const Text(
                                        'Existing Uploads:',
                                        style: TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                      ..._uploadedUrls.map((url) => Padding(
                                            padding: const EdgeInsets.only(left: 8.0),
                                            child: Text(url),
                                          )),
                                    ],
                                  ),
                                const SizedBox(height: 20),

                                // ── SAVE / UPDATE Button ──
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: kPrimaryColor,
                                    padding:
                                        const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8), // Rounded corners
                                    ),
                                  ),
                                  onPressed: () async {
                                    if (!_formKey.currentState!.validate()) return;
                                    _formKey.currentState!.save();
                                    _status = 'pending'; // always pending on (re)save

                                    final messenger = ScaffoldMessenger.of(context);
                                    bool ok = await _saveEvent();
                                    if (!mounted) return;
                                    if (ok) {
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(widget.isEditing
                                              ? 'Event updated successfully!'
                                              : 'Event saved successfully!'),
                                        ),
                                      );
                                      Navigator.of(context).pop(true);
                                    } else {
                                      messenger.showSnackBar(
                                        const SnackBar(
                                            content:
                                                Text('Error saving event. Please try again.')),
                                      );
                                    }
                                  },
                                  child: Text(
                                    widget.isEditing ? 'Update Event' : 'Save',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          // Removed the Divider as it's now inside the Card's padding
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
