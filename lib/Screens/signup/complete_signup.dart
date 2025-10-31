import 'dart:io';
import 'package:digital_club_mangement/Screens/login/login_screen.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:digital_club_mangement/components/rounded_button.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:path/path.dart' as path;

class CompleteProfileScreen extends StatefulWidget {
  final String userId; // The Auth user ID
  final String email;  // The email passed from the signup screen

  const CompleteProfileScreen({
    super.key,
    required this.userId,
    required this.email,
  });

  @override
  CompleteProfileScreenState createState() => CompleteProfileScreenState();
}

class CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController(); // Updated column name

  File? _pickedImage;
  final ImagePicker _picker = ImagePicker();

  // Show a loading dialog
  void _showLoading(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  // Close loading dialog
  void _hideLoading() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  // Pick image from gallery
  Future<void> _pickImage() async {
    try {
      final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
      if (!mounted) return; // Check if widget is still in the tree
      if (pickedFile != null) {
        setState(() {
          _pickedImage = File(pickedFile.path);
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No image selected')),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to pick image')),
      );
    }
  }

  // Upload image to Supabase Storage and return the public URL
  Future<String?> _uploadProfileImage(File imageFile) async {
    final supabase = Supabase.instance.client;
    final fileExt = path.extension(imageFile.path);
    final fileName = '${DateTime.now().millisecondsSinceEpoch}$fileExt';
    final filePath = 'unauthenticated_uploads/$fileName';

    try {
      // Show loading
      _showLoading("Uploading image...");
      await supabase.storage.from('avatars').upload(filePath, imageFile);
      if (!mounted) return null; // Check if widget is still in the tree
      _hideLoading();

      final publicUrl = supabase.storage.from('avatars').getPublicUrl(filePath);
      return publicUrl;
    } catch (error) {
      if (!mounted) return null;
      _hideLoading();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error uploading image. Please try again.')),
      );
      return null;
    }
  }

  // Complete profile: upload image (if chosen) and insert user data into Supabase
  Future<void> _handleCompleteProfile() async {
    if (_formKey.currentState!.validate()) {
      String? profileImageUrl;
      if (_pickedImage != null) {
        profileImageUrl = await _uploadProfileImage(_pickedImage!);
        if (profileImageUrl == null) return; // Stop if image upload failed
      }

      final supabase = Supabase.instance.client;
      try {
        // Show loading
        _showLoading("Saving profile...");
        await supabase.from('users').insert({
          'id': widget.userId,
          'name': _nameController.text,
          'email': widget.email,
          'phone': _phoneController.text,
          'profile_picture': profileImageUrl,
          'role': 'student',
          'description': _descriptionController.text,
          'created_at': DateTime.now().toIso8601String(),
        });
        if (!mounted) return; // Check if widget is still in the tree
        _hideLoading();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Profile completed for ${_nameController.text}')),
        );

        // Navigate to LoginScreen
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => LoginScreen()),
        );
      } catch (error) {
        if (!mounted) return;
        _hideLoading();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save profile. Please try again.')),
        );
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kPrimaryColor,
        iconTheme: IconThemeData(color: alternateColor),
        title: const Text(
          "Complete Profile",
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Text("Email: ${widget.email}", style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: _pickImage,
                child: CircleAvatar(
                  radius: 50,
                  backgroundImage: _pickedImage != null ? FileImage(_pickedImage!) : null,
                  child: _pickedImage == null
                      ? const Icon(Icons.add_a_photo, size: 40)
                      : null,
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your full name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your phone number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              RoundedButton(
                text: 'Complete Profile',
                press: _handleCompleteProfile,
              ),
            ],
          ),
        ),
      ),
    );
  }
}