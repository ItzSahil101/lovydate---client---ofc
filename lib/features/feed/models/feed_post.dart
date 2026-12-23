import '../../../core/network/api_config.dart';

class FeedPollOption {
  final String id;
  final String text;
  final int voteCount;
  final double percentage;

  const FeedPollOption({
    required this.id,
    required this.text,
    this.voteCount = 0,
    this.percentage = 0,
  });

  factory FeedPollOption.fromJson(Map<String, dynamic> json) {
    return FeedPollOption(
      id: json['id']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      voteCount: json['voteCount'] is num
          ? (json['voteCount'] as num).toInt()
          : 0,
      percentage: json['percentage'] is num
          ? (json['percentage'] as num).toDouble()
          : 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'voteCount': voteCount,
    'percentage': percentage,
  };
}

class FeedPoll {
  final bool hasVoted;
  final String? selectedOptionId;
  final int totalVotes;
  final List<FeedPollOption> options;

  const FeedPoll({
    required this.hasVoted,
    this.selectedOptionId,
    this.totalVotes = 0,
    this.options = const [],
  });

  factory FeedPoll.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    return FeedPoll(
      hasVoted: json['hasVoted'] == true,
      selectedOptionId: json['selectedOptionId']?.toString(),
      totalVotes: json['totalVotes'] is num
          ? (json['totalVotes'] as num).toInt()
          : 0,
      options: rawOptions is List
          ? rawOptions
                .whereType<Map>()
                .map(
                  (item) =>
                      FeedPollOption.fromJson(Map<String, dynamic>.from(item)),
                )
                .toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
    'hasVoted': hasVoted,
    'selectedOptionId': selectedOptionId,
    'totalVotes': totalVotes,
    'options': options.map((option) => option.toJson()).toList(),
  };
}

class FeedPost {
  final String id;
  final String userId;
  final DateTime? createdAt;
  final String authorName;
  final String authorCity;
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
  final FeedPoll? poll;

  const FeedPost({
    required this.id,
    required this.userId,
    this.createdAt,
    required this.authorName,
    this.authorCity = '',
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
    this.poll,
  });

  factory FeedPost.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photos'];
    final List<String> parsedPhotos = [];

    if (rawPhotos is List) {
      for (final photo in rawPhotos) {
        if (photo != null) {
          final resolved = ApiConfig.resolveImageUrl(photo.toString());
          if (resolved.isNotEmpty) parsedPhotos.add(resolved);
        }
      }
    }

    DateTime? createdAt;
    String formattedTime = '';

    if (json['createdAt'] != null) {
      try {
        createdAt = DateTime.parse(json['createdAt'].toString());
        final diff = DateTime.now().difference(createdAt);

        if (diff.inDays > 0) {
          formattedTime = '${diff.inDays}d ago';
        } else if (diff.inHours > 0) {
          formattedTime = '${diff.inHours}h ago';
        } else if (diff.inMinutes > 0) {
          formattedTime = '${diff.inMinutes}m ago';
        } else {
          formattedTime = 'Just now';
        }
      } catch (_) {
        createdAt = null;
      }
    }

    final rawPoll = json['poll'];

    return FeedPost(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      createdAt: createdAt,
      authorName: json['authorName']?.toString() ?? '',
      authorCity: json['authorCity']?.toString() ?? '',
      authorAvatar: ApiConfig.resolveImageUrl(json['authorAvatar']?.toString()),
      isVerified: json['isVerified'] == true,
      locationName: json['locationName']?.toString() ?? '',
      timeAgo: formattedTime,
      content: json['content']?.toString() ?? '',
      photos: parsedPhotos,
      likesCount: json['likesCount'] is num
          ? (json['likesCount'] as num).toInt()
          : 0,
      commentsCount: json['commentsCount'] is num
          ? (json['commentsCount'] as num).toInt()
          : 0,
      isLiked: json['isLiked'] == true,
      isEdited: json['isEdited'] == true,
      poll: rawPoll is Map
          ? FeedPoll.fromJson(Map<String, dynamic>.from(rawPoll))
          : null,
    );
  }

  FeedPost copyWith({
    String? id,
    String? userId,
    DateTime? createdAt,
    String? authorName,
    String? authorCity,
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
    FeedPoll? poll,
  }) {
    return FeedPost(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      authorName: authorName ?? this.authorName,
      authorCity: authorCity ?? this.authorCity,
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
      poll: poll ?? this.poll,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'createdAt': createdAt?.toIso8601String(),
      'authorName': authorName,
      'authorCity': authorCity,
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
      'poll': poll?.toJson(),
    };
  }
}
