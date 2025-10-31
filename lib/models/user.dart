import 'package:equatable/equatable.dart';

class User extends Equatable {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String passwordHash;
  final String? profilePicture;
  final String role;
  final String? title;
  final DateTime createdAt;

  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.passwordHash,
    this.profilePicture,
    required this.role,
    this.title,
    required this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String,
      passwordHash: json['password_hash'] as String,
      profilePicture: json['profile_picture'] as String?,
      role: json['role'] as String,
      title: json['title'] as String?,
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'password_hash': passwordHash,
        'profile_picture': profilePicture,
        'role': role,
        'title': title,
        'created_at': createdAt.toIso8601String(),
      };

  @override
  List<Object?> get props => [
        id,
        name,
        email,
        phone,
        passwordHash,
        profilePicture,
        role,
        title,
        createdAt,
      ];
}
