// lib/Screens/login/components/body.dart

import 'package:digital_club_mangement/Screens/director/director_dashboard.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:digital_club_mangement/Screens/signup/signup_screen.dart';
import 'package:digital_club_mangement/Screens/feed/feed_page.dart';
import 'package:digital_club_mangement/components/rounded_input_field.dart';
import 'package:digital_club_mangement/components/rounded_password_field.dart';
import 'package:digital_club_mangement/components/rounded_button.dart';
import 'package:digital_club_mangement/components/already_have_an_account_check.dart';
import 'package:digital_club_mangement/Screens/login/components/background.dart';

class Body extends StatefulWidget {
  const Body({super.key});
  @override
  BodyState createState() => BodyState();
}

class BodyState extends State<Body> {
  String _email = '';
  String _password = '';
  bool _isLoading = false;

Future<void> _login() async {
  setState(() => _isLoading = true);

  try {
    final res = await Supabase.instance.client.auth.signInWithPassword(
      email: _email.trim(),
      password: _password,
    );

    final session = res.session;
    final user = res.user;

    if (session != null && user != null) {
      // >>> HERE: fetch the row itself (Map<String, dynamic>?)
      final row = await Supabase.instance.client
        .from('users')
        .select('role')
        .eq('id', user.id)
        .maybeSingle(); // returns Map<String, dynamic>? or null

      final role = row?['role'] as String?;  // <-- pull 'role' from the map

      if (!mounted) return;
      if (role == 'director') {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const DirectorDashboard()),
        );
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const FeedPage()),
        );
      }
      return;
    }

    // fallback
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Authentication failed')),
    );
  } on AuthException catch (err) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err.message)),
    );
  } catch (err) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err.toString())),
    );
  } finally {
    if (mounted) setState(() => _isLoading = false);
  }
}


  Future<void> _resetPassword() async {
    final email = _email.trim();
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your email first')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        redirectTo: 'myapp://auth-callback',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Check your email for a reset link')),
      );
    } on AuthException catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${err.message}')),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unexpected error: $err')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Background(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Text(
              "LOGIN",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 24),
            ),
            SvgPicture.asset(
              "lib/assets/icons/login.svg",
              height: size.height * 0.35,
            ),
            RoundedInputField(
              hintText: "Your Email",
              onChanged: (value) => _email = value,
            ),
            RoundedPasswordField(
              onChanged: (value) => _password = value,
            ),
            RoundedButton(
              text: _isLoading ? "LOADING..." : "LOGIN",
              press: _isLoading ? () {} : _login,
            ),
            AlreadyHaveAnAccountCheck(
              press: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SignupScreen()),
                );
              },
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _isLoading ? null : _resetPassword,
              child: const Text( "Forgot password? Reset here.",
              style: TextStyle(color: kPrimaryLightColor),),
            ),
          ],
        ),
      ),
    );
  }
}
