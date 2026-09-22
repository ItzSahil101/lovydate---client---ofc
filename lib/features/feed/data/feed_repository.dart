import '../../../core/network/api_client.dart';
import '../../profile/models/user_profile.dart';
import '../models/feed_post.dart';
import '../models/post_comment.dart';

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
      age: json['age'] is int ? json['age'] : 0,
      city: json['city']?.toString() ?? '',
    );
  }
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

  /// Preload feed into memory cache before app launches with 5-minute TTL.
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

        final posts = items
            .map((item) => FeedPost.fromJson(item as Map<String, dynamic>))
            .toList();
        _cachedFeed = posts;
        _cacheTimestamp = DateTime.now();
        return posts;
      }
    } catch (_) {}
    return _cachedFeed ?? [];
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
      return List<FeedPost>.from(_cachedFeed!);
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

        final posts = items
            .map((item) => FeedPost.fromJson(item as Map<String, dynamic>))
            .toList();
        _cachedFeed = posts;
        _cacheTimestamp = DateTime.now();
        return posts;
      }
    } catch (_) {}
    return _cachedFeed ?? [];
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

  Future<bool> reportPost(String postId, {String reason = 'Inappropriate content'}) async {
    try {
      final response = await _apiClient.post('/feed/$postId/report', body: {
        'reason': reason,
      });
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
            .map((c) => PostComment.fromJson(c as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<PostComment?> addComment(String postId, String text, {String? parentCommentId}) async {
    try {
      final body = <String, dynamic>{
        'commentText': text,
      };
      if (parentCommentId != null && parentCommentId.isNotEmpty) {
        body['parentCommentId'] = parentCommentId;
      }
      final response = await _apiClient.post('/feed/$postId/comments', body: body);
      if (response.isSuccess && response.data != null) {
        return PostComment.fromJson(response.data as Map<String, dynamic>);
      }
    } catch (_) {}
    return null;
  }

  Future<bool> deleteComment(String postId, String commentId) async {
    try {
      final response = await _apiClient.delete('/feed/$postId/comments/$commentId');
      return response.isSuccess;
    } catch (_) {
      return false;
    }
  }

  Future<List<MentionUser>> searchUsers(String query) async {
    try {
      final response = await _apiClient.get('/profiles/search?q=${Uri.encodeComponent(query)}');
      if (response.isSuccess && response.data is List) {
        return (response.data as List)
            .map((u) => MentionUser.fromJson(u as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<UserProfile?> getProfileByName(String name) async {
    try {
      final response = await _apiClient.get('/profiles/by-name/${Uri.encodeComponent(name)}');
      if (response.isSuccess && response.data != null) {
        return UserProfile.fromJson(response.data as Map<String, dynamic>);
      }
    } catch (_) {}
    return null;
  }
}
