import '../../../../core/network/api_config.dart';

class FeedPost {
  final String id;
  final String userId;
  final String authorName;
  final String authorAvatar;
  final bool isVerified;
  final String locationName;
  final String timeAgo;
  final String content;
  final List<String> photos;
  final int likesCount;
  final int commentsCount;
  final bool isLiked;
  final bool isEdited;

  const FeedPost({
    required this.id,
    required this.userId,
    required this.authorName,
    required this.authorAvatar,
    this.isVerified = false,
    required this.locationName,
    this.timeAgo = '',
    required this.content,
    this.photos = const [],
    this.likesCount = 0,
    this.commentsCount = 0,
    this.isLiked = false,
    this.isEdited = false,
  });

  factory FeedPost.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photos'];
    List<String> parsedPhotos = [];
    if (rawPhotos is List) {
      for (final p in rawPhotos) {
        if (p != null) {
          final resolved = ApiConfig.resolveImageUrl(p.toString());
          if (resolved.isNotEmpty) parsedPhotos.add(resolved);
        }
      }
    }

    String formattedTime = '';
    if (json['createdAt'] != null) {
      try {
        final date = DateTime.parse(json['createdAt'].toString());
        final diff = DateTime.now().difference(date);
        if (diff.inDays > 0) {
          formattedTime = '${diff.inDays}d ago';
        } else if (diff.inHours > 0) {
          formattedTime = '${diff.inHours}h ago';
        } else if (diff.inMinutes > 0) {
          formattedTime = '${diff.inMinutes}m ago';
        } else {
          formattedTime = 'Just now';
        }
      } catch (_) {}
    }

    return FeedPost(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      authorName: json['authorName']?.toString() ?? '',
      authorAvatar: ApiConfig.resolveImageUrl(json['authorAvatar']?.toString()),
      isVerified: json['isVerified'] == true,
      locationName: json['locationName']?.toString() ?? '',
      timeAgo: formattedTime,
      content: json['content']?.toString() ?? '',
      photos: parsedPhotos,
      likesCount: json['likesCount'] is int ? json['likesCount'] : 0,
      commentsCount: json['commentsCount'] is int ? json['commentsCount'] : 0,
      isLiked: json['isLiked'] == true,
      isEdited: json['isEdited'] == true,
    );
  }

  FeedPost copyWith({
    String? id,
    String? userId,
    String? authorName,
    String? authorAvatar,
    bool? isVerified,
    String? locationName,
    String? timeAgo,
    String? content,
    List<String>? photos,
    int? likesCount,
    int? commentsCount,
    bool? isLiked,
    bool? isEdited,
  }) {
    return FeedPost(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      authorName: authorName ?? this.authorName,
      authorAvatar: authorAvatar ?? this.authorAvatar,
      isVerified: isVerified ?? this.isVerified,
      locationName: locationName ?? this.locationName,
      timeAgo: timeAgo ?? this.timeAgo,
      content: content ?? this.content,
      photos: photos ?? this.photos,
      likesCount: likesCount ?? this.likesCount,
      commentsCount: commentsCount ?? this.commentsCount,
      isLiked: isLiked ?? this.isLiked,
      isEdited: isEdited ?? this.isEdited,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'authorName': authorName,
      'authorAvatar': authorAvatar,
      'isVerified': isVerified,
      'locationName': locationName,
      'timeAgo': timeAgo,
      'content': content,
      'photos': photos,
      'likesCount': likesCount,
      'commentsCount': commentsCount,
      'isLiked': isLiked,
      'isEdited': isEdited,
    };
  }
}
