import 'dart:io';                     // for File
import 'package:flutter/foundation.dart'; // for debugPrint
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mime/mime.dart';       // for lookupMimeType
import 'package:digital_club_mangement/constants.dart';

class UploadDocumentPage extends StatefulWidget {
  const UploadDocumentPage({super.key});

  @override
  // ignore: library_private_types_in_public_api
  _UploadDocumentPageState createState() => _UploadDocumentPageState();
}

class _UploadDocumentPageState extends State<UploadDocumentPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  final supabase = Supabase.instance.client;

  int? _clubId;
  PlatformFile? _pickedFile;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _loadClubId();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadClubId() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    try {
      final membership = await supabase
          .from('club_membership')
          .select('club_id')
          .eq('user_id', user.id)
          .eq('is_leader', true)
          .maybeSingle();
      if (membership != null &&
          membership is Map<String, dynamic> &&
          membership['club_id'] != null) {
        setState(() => _clubId = membership['club_id'] as int);
      }
    } catch (err) {
      debugPrint('Club-membership lookup failed: $err');
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles();
    if (!mounted) return;
    if (result == null || result.files.single.path == null) return;
    setState(() => _pickedFile = result.files.single);
  }

  Future<void> _upload() async {
    if (!_formKey.currentState!.validate() || _pickedFile == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Please fill all fields and pick a file')));
      return;
    }
    if (_clubId == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('You’re not a club leader')));
      return;
    }

    setState(() => _isUploading = true);

    try {
      // 1) build a unique filename & upload
      final fileName = '${DateTime.now().millisecondsSinceEpoch}_${_pickedFile!.name}';
      final remotePath = 'club_documents/$_clubId/$fileName';
      final uploadedPath = await supabase
          .storage
          .from('club-documents-bucket')
          .upload(remotePath, File(_pickedFile!.path!));

      // 2) get public URL
      final publicUrl = supabase
          .storage
          .from('club-documents-bucket')
          .getPublicUrl(remotePath);



      // 2.5) read header bytes and sniff MIME
      final pickedPath = _pickedFile!.path!;
      final file = File(pickedPath);
      final headerBytes = await file
          .openRead(0, 256)
          .fold<Uint8List>(Uint8List(0), (prev, chunk) => Uint8List.fromList(prev + chunk));
      final mimeType = lookupMimeType(
            pickedPath,
            headerBytes: headerBytes,
          ) ??
          'application/octet-stream';

      // 3) insert metadata
      await supabase.from('club_documents').insert({
        'club_id': _clubId,
        'name': _nameCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'file_url': publicUrl,
        'file_type': mimeType,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Upload successful!')));
      _formKey.currentState!.reset();
      setState(() => _pickedFile = null);
    } on StorageException catch (err) {
      debugPrint('Storage failed: ${err.message}');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Upload error: ${err.message}')));
      }
    } catch (err) {
      debugPrint('Database insert failed: $err');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Database error: $err')));
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  } // ← end of _upload()

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        iconTheme: IconThemeData(color: alternateColor),
        title: Text('Upload Club Document', style: TextStyle(color: alternateColor)),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Card(
                color: Colors.white,
                elevation: 4,
                margin: const EdgeInsets.all(16),
                shape:
                    RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Document Name
                        TextFormField(
                          controller: _nameCtrl,
                          decoration: InputDecoration(
                            labelText: 'Document Name',
                            border: OutlineInputBorder(),
                            focusedBorder: OutlineInputBorder(
                              borderSide:
                                  BorderSide(color: kPrimaryColor, width: 2),
                            ),
                          ),
                          validator: (v) =>
                              v == null || v.isEmpty ? 'Enter a name' : null,
                        ),

                        const SizedBox(height: 20),
                        // Description
                        TextFormField(
                          controller: _descCtrl,
                          decoration: InputDecoration(
                            labelText: 'Description (optional)',
                            border: OutlineInputBorder(),
                            focusedBorder: OutlineInputBorder(
                              borderSide:
                                  BorderSide(color: kPrimaryColor, width: 2),
                            ),
                          ),
                          maxLines: 3,
                        ),

                        const SizedBox(height: 20),
                        // Pick File Button
                        OutlinedButton.icon(
                          onPressed: _isUploading ? null : _pickFile,
                          icon: Icon(Icons.attach_file, color: kPrimaryColor),
                          label: Text(
                            _pickedFile?.name ?? 'Pick File',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: kPrimaryColor),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: kPrimaryColor),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                        ),

                        if (_pickedFile != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(Icons.insert_drive_file,
                                  size: 20, color: kPrimaryColor),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _pickedFile!.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: Colors.black87),
                                ),
                              ),
                            ],
                          ),
                        ],

                        const SizedBox(height: 30),
                        // Upload Button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isUploading ? null : _upload,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: kPrimaryColor,
                              foregroundColor: alternateColor,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            child: _isUploading
                                ? SizedBox(
                                    height: 24,
                                    width: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 3,
                                      valueColor:
                                          AlwaysStoppedAnimation(alternateColor),
                                    ),
                                  )
                                : const Text('Upload'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
