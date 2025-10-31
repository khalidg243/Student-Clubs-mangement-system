import 'package:digital_club_mangement/Screens/login/login_screen.dart';
import 'package:digital_club_mangement/Screens/signup/complete_signup.dart';
import 'package:digital_club_mangement/Screens/signup/components/background.dart';
import 'package:digital_club_mangement/components/already_have_an_account_check.dart';
import 'package:digital_club_mangement/components/rounded_button.dart';
import 'package:digital_club_mangement/components/rounded_input_field.dart';
import 'package:digital_club_mangement/components/rounded_password_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Body extends StatefulWidget {
  const Body({super.key});

  @override
  BodyState createState() => BodyState();
}

class BodyState extends State<Body> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  /// Checks if the provided email exists in the 'users' table.
  Future<bool> checkEmailExists(String email) async {
    final response = await Supabase.instance.client
        .from('users')
        .select('id')
        .eq('email', email)
        .maybeSingle();
    return response != null;
  }

  Future<void> _handleSignup() async {
    if (_formKey.currentState!.validate()) {
      // Show loading indicator.
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      bool emailExists = await checkEmailExists(_emailController.text.trim());

      if (!mounted) return;
      Navigator.pop(context); // Remove loading indicator.

      if (emailExists) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("Email already exists. Please use a different email.")),
        );
        _emailController.clear();
        _passwordController.clear();
        _confirmPasswordController.clear();
      } else {
        if (_passwordController.text != _confirmPasswordController.text) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Passwords do not match.")),
          );
          _passwordController.clear();
          _confirmPasswordController.clear();
        } else {
          try {
            // Sign up the user with Supabase Auth.
            final AuthResponse authResponse = await Supabase.instance.client.auth
                .signUp(
              email: _emailController.text.trim(),
              password: _passwordController.text,
            );

            if (!mounted) return;

            if (authResponse.user == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Sign-up failed: Unknown error")),
              );
              return;
            }

            // Pass the user ID to the CompleteProfileScreen
            final String userId = authResponse.user!.id;

            if (!mounted) return;
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => CompleteProfileScreen(
                  userId: userId, // <--- pass the auth user id
                  email: _emailController.text.trim(),
                ),
              ),
            );
          } catch (error) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text("Sign-up error: $error")),
            );
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Size size = MediaQuery.of(context).size;
    return Background(
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,  
            children: <Widget>[
              const Text("SIGN UP", style: TextStyle(fontWeight: FontWeight.bold)),
              SizedBox(height: size.height * 0.025),
              SvgPicture.asset(
                "lib/assets/icons/signup.svg",
                height: size.height * 0.35,
              ),
              RoundedInputField(
                hintText: "Your Email",
                controller: _emailController,
                onChanged: (value) {},
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return "Please enter your email";
                  }
                  if (!RegExp(r'\S+@\S+\.\S+').hasMatch(value)) {
                    return "Enter a valid email address";
                  }
                  return null;
                },
              ),
              RoundedPasswordField(
                controller: _passwordController,
                onChanged: (value) {},
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return "Please enter a password";
                  }
                  if (value.length < 6) {
                    return "Password must be at least 6 characters";
                  }
                  return null;
                },
              ),
              RoundedPasswordField(
                hintText: "Confirm Password",
                controller: _confirmPasswordController,
                onChanged: (value) {},
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return "Please confirm your password";
                  }
                  if (value != _passwordController.text) {
                    return "Passwords do not match";
                  }
                  return null;
                },
              ),
              RoundedButton(
                text: "SIGN UP",
                press: _handleSignup,
              ),
              AlreadyHaveAnAccountCheck(
                login: false,
                press: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => LoginScreen()),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
