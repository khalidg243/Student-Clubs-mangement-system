import 'package:equatable/equatable.dart';

class Post extends Equatable {
  final String id;
  final String userId;
  final String content;
  final List<String> mediaUrls;
  final bool isPoll;
  final DateTime createdAt;

  // user info
  final String userName;
  final String? userProfilePicture;

  // just the club ID
  final int clubId;

  const Post({
    required this.id,
    required this.userId,
    required this.content,
    this.mediaUrls = const [],
    this.isPoll = false,
    required this.createdAt,
    required this.userName,
    this.userProfilePicture,
    required this.clubId,
  });
factory Post.fromJson(Map<String, dynamic> json) {
  // parse mediaUrls array, if any
  final media = (json['mediaUrls'] as List<dynamic>?)
      ?.map((e) => e as String)
      .toList();

  // parse user sub‐object
  final userMap = json['users'] as Map<String, dynamic>?;

  // robustly parse club_id: if it's an int use it, if num (e.g. BigInt) .toInt(), otherwise default 0
  final rawClub = json['club_id'];
  final int parsedClubId = rawClub is int
      ? rawClub
      : (rawClub is num ? rawClub.toInt() : 0);

  return Post(
    id: json['id'] as String,
    userId: json['user_id'] as String,
    content: json['content'] as String,
    mediaUrls: media ?? [],
    isPoll: json['is_poll'] as bool? ?? false,
    createdAt: DateTime.parse(json['created_at'] as String),
    userName: userMap?['name'] as String? ?? 'Unknown',
    userProfilePicture: userMap?['profile_picture'] as String?,
    clubId: parsedClubId,  // use the safely parsed int
  );
}


  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'content': content,
        'mediaUrls': mediaUrls,
        'is_poll': isPoll,
        'created_at': createdAt.toIso8601String(),
        'club_id': clubId,
      };

  @override
  List<Object?> get props => [
        id,
        userId,
        content,
        mediaUrls,
        isPoll,
        createdAt,
        userName,
        userProfilePicture,
        clubId,
      ];
}
