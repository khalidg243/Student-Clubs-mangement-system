import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/constants.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  EditProfileScreenState createState() => EditProfileScreenState();
}

class EditProfileScreenState extends State<EditProfileScreen> {
  final _supabase = Supabase.instance.client;
  final _picker = ImagePicker();

  late final TextEditingController _nameController;
  late final TextEditingController _aboutController;
  late final TextEditingController _phoneController;

  String? _profileUrl;
  XFile? _pickedImage;
  bool _removeImage = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _aboutController = TextEditingController();
    _phoneController = TextEditingController();
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    final data = await _supabase
        .from('users')
        .select<Map<String, dynamic>>('name, description, phone, profile_picture')
        .eq('id', user.id)
        .maybeSingle();

    _nameController.text = data['name'] as String? ?? '';
    _aboutController.text = data['description'] as String? ?? '';
    _phoneController.text = data['phone'] as String? ?? '';
    _profileUrl = data['profile_picture'] as String?;
    setState(() {});
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
      );
      if (image != null) {
        setState(() {
          _pickedImage = image;
          _removeImage = false; // if picking a new one, cancel any remove flag
        });
      }
    } on PlatformException catch (e) {
      if (e.code != 'already_active') rethrow;
    }
  }

  void _onRemoveImage() {
    setState(() {
      _pickedImage = null;
      _removeImage = true;
      _profileUrl = null;
    });
  }

  Future<void> _saveProfile() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    final user = _supabase.auth.currentUser;
    if (user == null) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User not authenticated')),
      );
      return;
    }

    String? publicUrl = _profileUrl;

    // if user picked a new image, upload it
    if (_pickedImage != null) {
      final path = 'avatars/${user.id}/${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File(_pickedImage!.path);

      try {
        await _supabase.storage
            .from('avatars')
            .upload(path, file, fileOptions: const FileOptions(upsert: true));
        publicUrl = _supabase.storage.from('avatars').getPublicUrl(path);
      } catch (err) {
        debugPrint('Error uploading avatar: $err');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error uploading image')),
        );
        setState(() => _isSaving = false);
        return;
      }
    }

    // if user chose to remove image, delete the old file from storage
    if (_removeImage && _profileUrl != null) {
      try {
        final publicPath = _profileUrl!
            .split('/storage/v1/object/public/avatars/')
            .last; // e.g. "userId/timestamp.png"
        await _supabase.storage.from('avatars').remove([publicPath]);
      } catch (err) {
        debugPrint('Error deleting old avatar: $err');
        // (we don't bail out if delete fails—just warn)
      }
      publicUrl = null;
    }

    // build updates map
    final updates = {
      'name': _nameController.text.trim(),
      'description': _aboutController.text.trim(),
      'phone': _phoneController.text.trim(),
      'profile_picture': publicUrl, // will be null if removed
    };

    // push to database
    try {
      await _supabase.from('users').update(updates).eq('id', user.id);
      if (mounted) Navigator.pop(context);
    } catch (err) {
      debugPrint('Error updating profile: $err');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save profile')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _aboutController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ImageProvider imageProvider;
    if (_pickedImage != null) {
      imageProvider = FileImage(File(_pickedImage!.path));
    } else if (_profileUrl != null && _profileUrl!.isNotEmpty) {
      imageProvider = NetworkImage(_profileUrl!);
    } else {
      imageProvider = const AssetImage('lib/assets/images/login_bottom.png');
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile', style: TextStyle(color: Colors.white)),
        backgroundColor: kPrimaryColor,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                GestureDetector(
                  onTap: _pickImage,
                  child: CircleAvatar(
                    radius: 60,
                    backgroundColor: kPrimaryLightColor,
                    backgroundImage: imageProvider,
                  ),
                ),
                // camera icon
                Positioned(
                  bottom: 0,
                  right: 4,
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.white,
                    child: Icon(Icons.camera_alt, color: kPrimaryColor),
                  ),
                ),
                // remove icon (only if there's an existing or picked image)
                if ((_profileUrl != null && !_removeImage) || _pickedImage != null)
                  Positioned(
                    top: 0,
                    right: 4,
                    child: GestureDetector(
                      onTap: _onRemoveImage,
                      child: const CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.redAccent,
                        child: Icon(Icons.close, size: 18, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Name',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: kPrimaryLightColor,
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _aboutController,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'About',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: kPrimaryLightColor,
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Phone',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: kPrimaryLightColor,
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save', style: TextStyle(color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
