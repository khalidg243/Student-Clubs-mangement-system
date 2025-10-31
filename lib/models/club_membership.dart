import 'package:equatable/equatable.dart';

class ClubApplication extends Equatable {
  final int id;
  final DateTime createdAt;
  final String? clubId;
  final String? userId;
  final String type;

  const ClubApplication({
    required this.id,
    required this.createdAt,
    this.clubId,
    this.userId,
    required this.type,
  });

  factory ClubApplication.fromJson(Map<String, dynamic> json) {
    return ClubApplication(
      id: json['id'] as int,
      createdAt: DateTime.parse(json['created_at'] as String),
      clubId: json['club_id'] as String?,
      userId: json['user_id'] as String?,
      type: (json['type'] as String?) ?? 'pending',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'created_at': createdAt.toIso8601String(),
        'club_id': clubId,
        'user_id': userId,
        'type': type,
      };

  @override
  List<Object?> get props => [id, createdAt, clubId, userId, type];
}
