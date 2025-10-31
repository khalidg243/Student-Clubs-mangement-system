// lib/components/rounded_password_field.dart

import 'package:digital_club_mangement/components/text_field_container.dart';
import 'package:digital_club_mangement/constants.dart';
import 'package:flutter/material.dart';

class RoundedPasswordField extends StatefulWidget {
  final ValueChanged<String> onChanged;
  final String hintText;
  final TextEditingController? controller;
  final String? Function(String?)? validator;

  const RoundedPasswordField({
    super.key,
    required this.onChanged,
    this.hintText = "Password",
    this.controller,
    this.validator,
  });

  @override
  // ignore: library_private_types_in_public_api
  _RoundedPasswordFieldState createState() => _RoundedPasswordFieldState();
}

class _RoundedPasswordFieldState extends State<RoundedPasswordField> {
  bool _obscureText = true;

  @override
  Widget build(BuildContext context) {
    return TextFieldContainer(
      child: TextFormField(
        controller: widget.controller,
        obscureText: _obscureText,
        onChanged: widget.onChanged,
        validator: widget.validator,
        decoration: InputDecoration(
          hintText: widget.hintText,
          icon: const Icon(Icons.lock, color: kPrimaryColor),
          border: InputBorder.none,
          suffixIcon: IconButton(
            icon: Icon(
              _obscureText ? Icons.visibility_off : Icons.visibility,
              color: kPrimaryColor,
            ),
            onPressed: () => setState(() {
              _obscureText = !_obscureText;
            }),
          ),
        ),
      ),
    );
  }
}
