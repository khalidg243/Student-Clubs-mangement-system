import 'package:equatable/equatable.dart';

class Event extends Equatable {
  final String id;
  final String title;
  final String description;
  final String? participants;
  final DateTime requestDate;
  final DateTime eventDate;
  final String needs;
  final String club;
  final String status;
  final List<String>? uploadedUrls;

  // Existing new fields
  final String? location;
  final int? estimatedCost;
  final String? currency;

  // New field from Supabase
  final String? eventPoster;

  const Event({
    required this.id,
    required this.title,
    required this.description,
    this.participants,
    required this.requestDate,
    required this.eventDate,
    required this.needs,
    required this.club,
    required this.status,
    this.uploadedUrls,
    this.location,
    this.estimatedCost,
    this.currency,
    this.eventPoster, // Add the new field to the constructor
  });

  factory Event.fromJson(Map<String, dynamic> json) {
    return Event(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      participants: json['participants'] as String?,
      requestDate: DateTime.parse(json['request_date'] as String),
      eventDate: DateTime.parse(json['event_date'] as String),
      needs: json['needs'] as String,
      club: json['club'] as String,
      status: json['status'] as String,
      uploadedUrls: json['uploaded_urls'] != null
          ? List<String>.from(json['uploaded_urls'] as List<dynamic>)
          : null,
      location: json['location'] as String?,
      estimatedCost: json['estimated_cost'] as int?,
      currency: json['currency'] as String?,
      eventPoster: json['event_poster'] as String?, // Parse the new field
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'participants': participants,
        'request_date': requestDate.toIso8601String(),
        'event_date': eventDate.toIso8601String(),
        'needs': needs,
        'club': club,
        'status': status,
        'uploaded_urls': uploadedUrls,
        'location': location,
        'estimated_cost': estimatedCost,
        'currency': currency,
        'event_poster': eventPoster, // Add the new field to toJson
      };

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        participants,
        requestDate,
        eventDate,
        needs,
        club,
        status,
        uploadedUrls,
        location,
        estimatedCost,
        currency,
        eventPoster, // Add the new field to props
      ];
}
