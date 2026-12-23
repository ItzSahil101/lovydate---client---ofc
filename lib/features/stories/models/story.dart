import '../../../core/network/api_config.dart';

class Story {
  final String id;
  final String userId;
  final String displayName;
  final String avatarUrl;
  final String mediaType;
  final String caption;
  final String visibility;
  final bool viewed;
  final bool isMatch;
  final int reactionCount;
  final String? myReaction;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final int? durationSeconds;
  final String? moderationStatus;

  final String? musicTrackId;
  final int musicStartMs;
  final int? musicDurationMs;
  final int musicVolume;
  final bool originalAudioEnabled;
  final int originalAudioVolume;

  final String? lqipUrl;
  final String? previewUrl;
  final String? originalUrl;

  const Story({
    required this.id,
    required this.userId,
    this.displayName = '',
    this.avatarUrl = '',
    this.mediaType = 'image',
    this.caption = '',
    this.visibility = 'everyone',
    this.viewed = false,
    this.isMatch = false,
    this.reactionCount = 0,
    this.myReaction,
    this.createdAt,
    this.expiresAt,
    this.durationSeconds,
    this.moderationStatus,
    this.musicTrackId,
    this.musicStartMs = 0,
    this.musicDurationMs,
    this.musicVolume = 100,
    this.originalAudioEnabled = true,
    this.originalAudioVolume = 100,
    this.lqipUrl,
    this.previewUrl,
    this.originalUrl,
  });

  static String _resolveStoryUrl(String? path, String fallback) {
    if (path == null || path.isEmpty) return fallback;

    final uri = Uri.tryParse(path);
    if (uri != null && uri.hasScheme) return path;

    if (path.startsWith('/')) {
      return '${Uri.parse(ApiConfig.baseUrl).origin}$path';
    }

    return '${ApiConfig.baseUrl}/$path';
  }

  String get mediaUrl =>
      _resolveStoryUrl(originalUrl, '${ApiConfig.baseUrl}/stories/$id/media');

  String get mediaLqipUrl =>
      _resolveStoryUrl(lqipUrl, '${ApiConfig.baseUrl}/stories/$id/lqip');

  String get mediaPreviewUrl =>
      _resolveStoryUrl(previewUrl, '${ApiConfig.baseUrl}/stories/$id/preview');

  bool get isVideo => mediaType.toLowerCase() == 'video';

  factory Story.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic value) {
      if (value == null) return null;
      try {
        return DateTime.parse(value.toString());
      } catch (_) {
        return null;
      }
    }

    final mediaUrls = json['mediaUrls'] is Map
        ? Map<String, dynamic>.from(json['mediaUrls'] as Map)
        : <String, dynamic>{};

    return Story(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? '',
      avatarUrl: ApiConfig.resolveImageUrl(json['avatarUrl']?.toString()),
      mediaType: json['mediaType']?.toString() ?? 'image',
      caption: json['caption']?.toString() ?? '',
      visibility: json['visibility']?.toString() ?? 'everyone',
      viewed: json['viewed'] == true,
      isMatch: json['isMatch'] == true,
      reactionCount: json['reactionCount'] is num
          ? (json['reactionCount'] as num).toInt()
          : 0,
      myReaction: json['myReaction']?.toString(),
      createdAt: parseDate(json['createdAt']),
      expiresAt: parseDate(json['expiresAt']),
      durationSeconds: json['durationSeconds'] is num
          ? (json['durationSeconds'] as num).toInt()
          : null,
      moderationStatus: json['moderationStatus']?.toString(),
      musicTrackId: json['musicTrackId']?.toString(),
      musicStartMs: (json['musicStartMs'] as num?)?.toInt() ?? 0,
      musicDurationMs: (json['musicDurationMs'] as num?)?.toInt(),
      musicVolume: (json['musicVolume'] as num?)?.toInt() ?? 100,
      originalAudioEnabled: json['originalAudioEnabled'] is bool
          ? json['originalAudioEnabled'] as bool
          : json['originalAudioEnabled'] is String
              ? (json['originalAudioEnabled'] as String).trim().toLowerCase() == 'true'
              : true,
      originalAudioVolume:
          (json['originalAudioVolume'] as num?)?.toInt() ?? 100,
      lqipUrl: mediaUrls['lqip']?.toString(),
      previewUrl: mediaUrls['preview']?.toString(),
      originalUrl: mediaUrls['original']?.toString(),
    );
  }
}

class StoryUser {
  final String userId;
  final String displayName;
  final String avatarUrl;
  final List<Story> stories;

  const StoryUser({
    required this.userId,
    required this.displayName,
    required this.avatarUrl,
    required this.stories,
  });

  bool get hasUnviewedStories => stories.any((story) => !story.viewed);

  bool get isMatch => stories.any((story) => story.isMatch);
}

