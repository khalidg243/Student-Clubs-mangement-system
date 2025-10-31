import 'package:equatable/equatable.dart';

class Club extends Equatable {
  final int id;
  final String name;
  final String description;
  final String leader;
  final String? logo;

  const Club({
    required this.id,
    required this.name,
    required this.description,
    required this.leader,
    this.logo,
  });

  factory Club.fromJson(Map<String, dynamic> json) {
    return Club(
      id: json['id'] as int,
      name: json['name'] as String,
      description: json['description'] as String,
      leader: json['leader'] as String,
      logo: json['logo'] as String?, // nullable logo field
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'leader': leader,
        'logo': logo,
      };

  @override
  List<Object?> get props => [id, name, description, leader, logo];
}
