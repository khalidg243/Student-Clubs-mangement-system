import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:digital_club_mangement/components/rounded_password_field.dart';
import 'package:digital_club_mangement/components/rounded_button.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:digital_club_mangement/Screens/feed/feed_page.dart';

class ResetPasswordScreen extends StatefulWidget {
  // use a super parameter for the key
  const ResetPasswordScreen({super.key});

  // public return type for createState
  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  String _newPassword = '';
  String _confirmPassword = '';
  bool _isLoading = false;

  Future<void> _updatePassword() async {
    // immediate, synchronous use of context is fine
    if (_newPassword.isEmpty || _confirmPassword.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter and confirm your password')),
      );
      return;
    }
    if (_newPassword != _confirmPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passwords do not match')),
      );
      return;
    }

    setState(() => _isLoading = true);

    // Capture these before the async gap to satisfy the linter :contentReference[oaicite:0]{index=0}
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      // updateUser no longer has an `error` getter on UserResponse :contentReference[oaicite:1]{index=1}
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: _newPassword),
      );

      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Password updated successfully')),
      );
      navigator.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const FeedPage()),
        (route) => false,
      );
    } on AuthException catch (err) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Error: ${err.message}')),
      );
    } catch (err) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Unexpected error: $err')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reset Password'),
        backgroundColor: kPrimaryColor,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            RoundedPasswordField(
              hintText: 'New Password',
              onChanged: (val) => _newPassword = val,
            ),
            RoundedPasswordField(
              hintText: 'Confirm Password',
              onChanged: (val) => _confirmPassword = val,
            ),
            const SizedBox(height: 16),
            RoundedButton(
              text: _isLoading ? 'LOADING...' : 'UPDATE PASSWORD',
              press: _isLoading ? () {} : _updatePassword,
            ),
          ],
        ),
      ),
    );
  }
}
