import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:logger/logger.dart';

import '../models/post.dart';
import '../models/poll.dart';
import '../models/poll_option.dart';

/// Parses a raw JSON list into Post models off the main isolate.
List<Post> _parsePosts(List<Map<String, dynamic>> data) {
  return data.map((json) => Post.fromJson(json)).toList();
}

class FeedState extends ChangeNotifier {
  final Logger _logger = Logger();
  final SupabaseClient supabase = Supabase.instance.client;
  final _uuid = const Uuid();

  List<Post> _posts = [];
  List<Post> get posts => _posts;

  bool _isLoading = false;
  bool get isLoading => _isLoading;
  set isLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  /// Initialize the feed by fetching existing posts and subscribing to realtime updates.
  void initFeed() {
    // Fetch existing posts
    fetchPosts();

    // Subscribe to realtime updates
    supabase
        .from('posts')
        .stream(primaryKey: ['id'])
        .listen((_) {
      fetchPosts(); // Re-fetch posts on changes
    });
  }

  /// Fetch all posts once, parsing them in a background isolate.
 Future<void> fetchPosts() async {
  final user = supabase.auth.currentUser;
  if (user == null) {
    // If no user is signed in, clear the list and bail out.
    _posts = [];
    notifyListeners();
    return;
  }

  isLoading = true;
  notifyListeners();

  try {
    // 1) Get all club_id values where this user is an accepted member:
    final membershipRows = await supabase
        .from('club_membership')
        .select('club_id')
        .eq('user_id', user.id)
        .eq('type', 'accepted');

    // Extract those club_ids into a Dart List<int>:
    final clubIds = (membershipRows as List)
        .map((row) => row['club_id'] as int)
        .toList();

    // 2) Always include club_id = 0 so “ALL” posts show to everyone:
    if (!clubIds.contains(0)) {
      clubIds.insert(0, 0);
    }

    // 3) Fetch posts whose club_id is in our combined list, 
    //    newest first:
  // ↓ Remove <Map<String, dynamic>> here:
final data = await supabase
    .from('posts')
    .select(r'''
      id,
      user_id,
      content,
      created_at,
      is_poll,
      mediaUrls,
      club_id,
      users (
        name,
        profile_picture
      )
    ''')
    .in_('club_id', clubIds)
    .order('created_at', ascending: false);

// Then cast to List<Map<String, dynamic>>:


    // 4) Parse each JSON row off the main thread:
    final list = (data as List).cast<Map<String, dynamic>>();
    final parsed = await compute<List<Map<String, dynamic>>, List<Post>>(
      _parsePosts,
      list,
    );
    _posts = parsed;
  } catch (error) {
    _logger.e('Error fetching posts: $error');
  } finally {
    isLoading = false;
    notifyListeners();
  }
}



  /// Add a new post and update the local state.
  Future<void> addPost(Post post) async {
    try {
            final inserted = await supabase
          .from('posts')
          .insert(post.toJson())
          .select(r'''
            id,
            user_id,
            content,
            created_at,
            is_poll,
            mediaUrls,
            club_id,
            users (
              name,
              profile_picture
            )
          ''')
          .single() as Map<String, dynamic>;

      final newPost = Post.fromJson(inserted);
      _posts.insert(0, newPost);
      notifyListeners();
    } catch (error) {
      _logger.e('Error adding post: $error');
      rethrow;
    }
  }

  /// Fetch a poll for a given postId.
  Future<Poll?> fetchPoll(String postId) async {
    try {
      final response = await supabase
          .from('polls')
          .select()
          .eq('post_id', postId)
          .single();
      if (response == null) return null;
      return Poll.fromJson(response);
    } catch (error) {
      _logger.e('Error fetching poll: $error');
      return null;
    }
  }

  /// Fetch poll options for a given pollId.
  Future<List<PollOption>> fetchPollOptions(String pollId) async {
    try {
      final response = await supabase
          .from('poll_options')
          .select()
          .eq('poll_id', pollId)
          .order('order_index', ascending: true);
      if (response == null) return [];
      return (response as List)
          .map((json) => PollOption.fromJson(json))
          .toList();
    } catch (error) {
      _logger.e('Error fetching poll options: $error');
      return [];
    }
  }

  /// Fetch both poll and its options for a given postId.
  Future<Map<String, dynamic>?> fetchPollData(String postId) async {
    final poll = await fetchPoll(postId);
    if (poll == null) return null;
    final options = await fetchPollOptions(poll.id);
    return {'poll': poll, 'options': options};
  }

  /// Insert a poll and poll options into Supabase.
  Future<void> insertPoll({
    required String postId,
    required String question,
    required List<String> options,
  }) async {
    final pollId = _uuid.v4();

    final pollData = {
      "id": pollId,
      "post_id": postId,
      "question": question,
      "expires_at": null,
      "created_at": DateTime.now().toIso8601String(),
    };

    try {
      await supabase.from('polls').insert(pollData).select().single();
      for (var i = 0; i < options.length; i++) {
        final optionData = {
          "id": _uuid.v4(),
          "poll_id": pollId,
          "option_text": options[i],
          "vote_count": 0,
          "order_index": i,
        };
        await supabase.from('poll_options').insert(optionData).select().single();
      }
    } catch (error) {
      _logger.e('Error inserting poll: $error');
      rethrow;
    }
  }

  /// Vote on a poll option by incrementing its vote count.
    /// Returns true if the current user already has a vote for this poll.
  Future<bool> hasUserVoted(String pollId) async {
    final user = supabase.auth.currentUser;
    if (user == null) return false;

    // Grab at most one matching vote
    final response = await supabase
      .from('poll_votes')
      .select()              // get all columns (we only care if any row exists)
      .eq('poll_id', pollId)
      .eq('user_id', user.id)
      .limit(1);

    final votes = response as List<dynamic>;
    return votes.isNotEmpty;
  }

 Future<void> voteOnOption(String optionId) async {
  final supabase = this.supabase;
  final user = supabase.auth.currentUser;
  if (user == null) {
    throw StateError('Must be signed in to vote');
  }

  try {
    // 1️⃣ Find the poll for this option
    final optRow = await supabase
      .from('poll_options')
      .select('poll_id')
      .eq('id', optionId)
      .maybeSingle();          // returns Map<String,dynamic> or null

    if (optRow == null) {
      throw StateError('Option not found');
    }
    final pollId = optRow['poll_id'] as String;

    // 2️⃣ Insert vote – if the user already voted, or RLS blocks it, this will throw
    await supabase
      .from('poll_votes')
      .insert({
        'poll_id':   pollId,
        'option_id': optionId,
        'user_id':   user.id,
      });

    // 3️⃣ Increment the option’s count via your RPC
    await supabase
      .rpc('increment_poll_option', params: {'opt_id': optionId});

    // 4️⃣ Finally, let any UI listening to FeedState know to refresh
    notifyListeners();

  } catch (e, st) {
    _logger.e('Error voting on option $optionId', e, st);
    rethrow;  // or handle gracefully
  }
}}