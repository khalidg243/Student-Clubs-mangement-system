import 'package:equatable/equatable.dart';

class Poll extends Equatable {
  final String id;
  final String postId; // The post that this poll belongs to
  final String question;
  final DateTime? expiresAt; // Nullable; poll expiration date
  final DateTime createdAt;

  const Poll({
    required this.id,
    required this.postId,
    required this.question,
    this.expiresAt,
    required this.createdAt,
  });

  factory Poll.fromJson(Map<String, dynamic> json) {
    return Poll(
      id: json['id'] as String,
      postId: json['post_id'] as String,
      question: json['question'] as String,
      expiresAt: json['expires_at'] != null
          ? DateTime.parse(json['expires_at'])
          : null,
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'post_id': postId,
        'question': question,
        'expires_at': expiresAt?.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
      };

  @override
  List<Object?> get props => [id, postId, question, expiresAt, createdAt];
}
