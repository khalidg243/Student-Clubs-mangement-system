import 'package:equatable/equatable.dart';

class PollOption extends Equatable {
  final String id;
  final String pollId; // The poll to which this option belongs
  final String optionText;
  final int voteCount;

  const PollOption({
    required this.id,
    required this.pollId,
    required this.optionText,
    this.voteCount = 0,
  });

  factory PollOption.fromJson(Map<String, dynamic> json) {
    return PollOption(
      id: json['id'] as String,
      pollId: json['poll_id'] as String,
      optionText: json['option_text'] as String,
      voteCount: json['vote_count'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'poll_id': pollId,
        'option_text': optionText,
        'vote_count': voteCount,
      };

  @override
  List<Object?> get props => [id, pollId, optionText, voteCount];
}
