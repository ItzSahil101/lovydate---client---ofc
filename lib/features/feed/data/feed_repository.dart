import '../../../core/network/api_client.dart';
import '../../profile/models/user_profile.dart';
import '../models/feed_post.dart';
import '../models/post_comment.dart';
import 'package:flutter/foundation.dart';

class MentionUser {
  final String userId;
  final String displayName;
  final String avatarUrl;
  final int age;
  final String city;

  const MentionUser({
    required this.userId,
    required this.displayName,
    required this.avatarUrl,
    this.age = 0,
    this.city = '',
  });

  factory MentionUser.fromJson(Map<String, dynamic> json) {
    return MentionUser(
      userId: json['userId']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? '',
      avatarUrl: json['avatarUrl']?.toString() ?? '',
      age: json['age'] is num ? (json['age'] as num).toInt() : 0,
      city: json['city']?.toString() ?? '',
    );
  }
}

class FeedPage {
  final List<FeedPost> items;
  final bool hasMore;

  const FeedPage({required this.items, required this.hasMore});
}

class FeedRepository {
  final ApiClient _apiClient;
  String? lastErrorMessage;

  static List<FeedPost>? _cachedFeed;
  static DateTime? _cacheTimestamp;
  static const Duration cacheTtl = Duration(minutes: 5);

  static List<FeedPost>? get cachedFeed => _cachedFeed;

  static bool get isCacheValid {
    if (_cachedFeed == null || _cacheTimestamp == null) return false;
    return DateTime.now().difference(_cacheTimestamp!) < cacheTtl;
  }

  // Sort posts from newest to oldest.
  static List<FeedPost> _sortNewestFirst(List<FeedPost> posts) {
    posts.sort((a, b) {
      if (a.createdAt == null && b.createdAt == null) return 0;
      if (a.createdAt == null) return 1;
      if (b.createdAt == null) return -1;

      return b.createdAt!.compareTo(a.createdAt!);
    });

    return posts;
  }

  static void invalidateCache() {
    _cachedFeed = null;
    _cacheTimestamp = null;
  }

  static void updateCachedPost(FeedPost updatedPost) {
    if (_cachedFeed == null) return;

    final index = _cachedFeed!.indexWhere((p) => p.id == updatedPost.id);

    if (index != -1) {
      _cachedFeed![index] = updatedPost;
    }
  }

  static void addCachedPost(FeedPost newPost) {
    if (_cachedFeed == null) {
      _cachedFeed = [newPost];
      _cacheTimestamp = DateTime.now();
    } else {
      _cachedFeed!.insert(0, newPost);
    }
  }

  static void removeCachedPost(String postId) {
    _cachedFeed?.removeWhere((p) => p.id == postId);
  }

  /// Preload feed into memory cache.
  static Future<List<FeedPost>> preloadFeed({ApiClient? apiClient}) async {
    final client = apiClient ?? ApiClient();

    if (client.token == null || client.token!.isEmpty) {
      return [];
    }

    try {
      final response = await client.get('/feed');

      if (response.isSuccess && response.data != null) {
        List<dynamic> items = [];

        if (response.data is List) {
          items = response.data as List<dynamic>;
        } else if (response.data is Map<String, dynamic> &&
            response.data['items'] is List) {
          items = response.data['items'] as List<dynamic>;
        }

        final posts = _sortNewestFirst(
          items.map((item) {
            return FeedPost.fromJson(item as Map<String, dynamic>);
          }).toList(),
        );

        _cachedFeed = posts;
        _cacheTimestamp = DateTime.now();

        return List<FeedPost>.from(posts);
      }
    } catch (_) {}

    return _sortNewestFirst(List<FeedPost>.from(_cachedFeed ?? []));
  }

  FeedRepository({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  Future<FeedPost?> fetchPostById(String postId) async {
    try {
      final response = await _apiClient.get('/feed/$postId');

      if (response.isSuccess && response.data != null) {
        return FeedPost.fromJson(response.data as Map<String, dynamic>);
      }
    } catch (_) {}

    return null;
  }

  Future<List<FeedPost>> fetchFeed({bool forceRefresh = false}) async {
    if (!forceRefresh && isCacheValid && _cachedFeed != null) {
      return _sortNewestFirst(List<FeedPost>.from(_cachedFeed!));
    }

    try {
      final response = await _apiClient.get('/feed');

      if (response.isSuccess && response.data != null) {
        List<dynamic> items = [];

        if (response.data is List) {
          items = response.data as List<dynamic>;
        } else if (response.data is Map<String, dynamic> &&
            response.data['items'] is List) {
          items = response.data['items'] as List<dynamic>;
        }

        final posts = _sortNewestFirst(
          items.map((item) {
            return FeedPost.fromJson(item as Map<String, dynamic>);
          }).toList(),
        );

        _cachedFeed = posts;
        _cacheTimestamp = DateTime.now();

        return List<FeedPost>.from(posts);
      }
    } catch (_) {}

    return _sortNewestFirst(List<FeedPost>.from(_cachedFeed ?? []));
  }

  Future<FeedPage> fetchFeedPage({
    int page = 1,
    int limit = 15,
    bool forceRefresh = false,
  }) async {
    if (page == 1 && !forceRefresh && isCacheValid && _cachedFeed != null) {
      final cached = List<FeedPost>.from(_cachedFeed!);

      return FeedPage(
        items: cached.take(limit).toList(),
        hasMore: cached.length >= limit,
      );
    }

    try {
      final response = await _apiClient.get('/feed?limit=$limit&page=$page');

      if (!response.isSuccess || response.data == null) {
        lastErrorMessage =
            '${response.errorCode ?? 'API_ERROR'}: '
            '${response.errorMessage ?? 'No response data'}';
        debugPrint('FEED API ERROR: $lastErrorMessage');

        return FeedPage(
          items: page == 1 ? List<FeedPost>.from(_cachedFeed ?? []) : [],
          hasMore: false,
        );
      }

      final data = response.data;
      List<dynamic> rawItems = [];
      bool? serverHasMore;

      if (data is List) {
        rawItems = data;
      } else if (data is Map && data['items'] is List) {
        rawItems = data['items'] as List<dynamic>;
        serverHasMore = data['hasMore'] as bool?;
      }

      final posts = rawItems
          .map(
            (item) => FeedPost.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList();

      if (page == 1) {
        _cachedFeed = List<FeedPost>.from(posts);
        _cacheTimestamp = DateTime.now();
      } else {
        final combined = List<FeedPost>.from(_cachedFeed ?? []);
        final existingIds = combined.map((post) => post.id).toSet();

        for (final post in posts) {
          if (existingIds.add(post.id)) {
            combined.add(post);
          }
        }

        _cachedFeed = combined;
        _cacheTimestamp ??= DateTime.now();
      }

      lastErrorMessage = null;

      return FeedPage(
        items: posts,
        hasMore: serverHasMore ?? posts.length >= limit,
      );
    } catch (e, stackTrace) {
      lastErrorMessage = e.toString();
      debugPrint('FEED ERROR: $e');
      debugPrintStack(stackTrace: stackTrace);

      return FeedPage(
        items: page == 1 ? List<FeedPost>.from(_cachedFeed ?? []) : [],
        hasMore: false,
      );
    }
  }

  Future<bool> toggleLike(String postId) async {
    try {
      final response = await _apiClient.post('/feed/$postId/like');
      return response.isSuccess;
    } catch (_) {
      return false;
    }
  }

  Future<FeedPost?> createPost({
    required String content,
    required List<String> photos,
    String? locationName,
  }) async {
    lastErrorMessage = null;

    try {
      final response = await _apiClient.post(
        '/feed',
        body: {
          'content': content,
          'photos': photos,
          'locationName': locationName ?? '',
        },
      );

      if (response.isSuccess && response.data != null) {
        final post = FeedPost.fromJson(response.data as Map<String, dynamic>);

        addCachedPost(post);
        return post;
      }

      lastErrorMessage = response.errorMessage;
    } catch (error) {
      lastErrorMessage = error.toString();
    }

    return null;
  }

  Future<FeedPost?> createPoll({
    required String question,
    required List<String> options,
  }) async {
    lastErrorMessage = null;

    try {
      final response = await _apiClient.post(
        '/feed/polls',
        body: {'question': question, 'options': options},
      );

      if (response.isSuccess && response.data is Map) {
        final post = FeedPost.fromJson(
          Map<String, dynamic>.from(response.data as Map),
        );
        addCachedPost(post);
        return post;
      }

      lastErrorMessage = response.errorMessage;
    } catch (error) {
      lastErrorMessage = error.toString();
    }

    return null;
  }

  Future<FeedPoll?> voteOnPoll(String postId, String optionId) async {
    lastErrorMessage = null;

    try {
      final response = await _apiClient.post(
        '/feed/$postId/vote',
        body: {'optionId': optionId},
      );

      if (response.isSuccess && response.data is Map) {
        final data = Map<String, dynamic>.from(response.data as Map);
        final rawPoll = data['poll'];

        final poll = FeedPoll.fromJson(
          rawPoll is Map ? Map<String, dynamic>.from(rawPoll) : data,
        );

        final cachedPost = _cachedFeed
            ?.where((post) => post.id == postId)
            .firstOrNull;

        if (cachedPost != null) {
          updateCachedPost(cachedPost.copyWith(poll: poll));
        }

        return poll;
      }

      lastErrorMessage = response.errorMessage;
    } catch (error) {
      lastErrorMessage = error.toString();
    }

    return null;
  }

  Future<FeedPost?> editPost(
    String postId, {
    required String content,
    required List<String> photos,
    String? locationName,
  }) async {
    lastErrorMessage = null;

    try {
      final response = await _apiClient.put(
        '/feed/$postId',
        body: {
          'content': content,
          'photos': photos,
          'locationName': locationName ?? '',
        },
      );

      if (response.isSuccess && response.data != null) {
        final post = FeedPost.fromJson(response.data as Map<String, dynamic>);

        updateCachedPost(post);
        return post;
      }

      lastErrorMessage = response.errorMessage;
    } catch (error) {
      lastErrorMessage = error.toString();
    }

    return null;
  }

  Future<bool> deletePost(String postId) async {
    try {
      final response = await _apiClient.delete('/feed/$postId');

      if (response.isSuccess) {
        removeCachedPost(postId);
      }

      return response.isSuccess;
    } catch (_) {
      return false;
    }
  }

  Future<bool> reportPost(
    String postId, {
    String reason = 'Inappropriate content',
  }) async {
    try {
      final response = await _apiClient.post(
        '/feed/$postId/report',
        body: {'reason': reason},
      );

      return response.isSuccess;
    } catch (_) {
      return false;
    }
  }

  Future<List<PostComment>> fetchComments(String postId) async {
    try {
      final response = await _apiClient.get('/feed/$postId/comments');

      if (response.isSuccess && response.data is List) {
        return (response.data as List)
            .map(
              (comment) =>
                  PostComment.fromJson(comment as Map<String, dynamic>),
            )
            .toList();
      }
    } catch (_) {}

    return [];
  }

  Future<PostComment?> addComment(
    String postId,
    String text, {
    String? parentCommentId,
  }) async {
    try {
      final body = <String, dynamic>{'commentText': text};

      if (parentCommentId != null && parentCommentId.isNotEmpty) {
        body['parentCommentId'] = parentCommentId;
      }

      final response = await _apiClient.post(
        '/feed/$postId/comments',
        body: body,
      );

      if (response.isSuccess && response.data != null) {
        return PostComment.fromJson(response.data as Map<String, dynamic>);
      }
    } catch (_) {}

    return null;
  }

  Future<bool> deleteComment(String postId, String commentId) async {
    try {
      final response = await _apiClient.delete(
        '/feed/$postId/comments/$commentId',
      );

      return response.isSuccess;
    } catch (_) {
      return false;
    }
  }

  Future<List<MentionUser>> searchUsers(String query) async {
    try {
      final response = await _apiClient.get(
        '/profiles/search?q=${Uri.encodeComponent(query)}',
      );

      if (response.isSuccess && response.data is List) {
        return (response.data as List)
            .map((user) => MentionUser.fromJson(user as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}

    return [];
  }

  Future<UserProfile?> getProfileByName(String name) async {
    try {
      final response = await _apiClient.get(
        '/profiles/by-name/${Uri.encodeComponent(name)}',
      );

      if (response.isSuccess && response.data != null) {
        return UserProfile.fromJson(response.data as Map<String, dynamic>);
      }
    } catch (_) {}

    return null;
  }
}
