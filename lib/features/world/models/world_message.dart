class WorldMessage {
  final String id;
  final String senderId;
  final String content;
  final String anonymousId;
  final String publicId;
  final String displayName;
  final String? profilePhotoUrl;
  final String ageRange;
  final int? age;
  final bool isMine;
  final String? gender;
  final String? countryCode;
  final DateTime createdAt;
  final bool isConsented;
  final String requestStatus;
  final bool isUnsent;
  final bool isSystem;
  final Map<String, dynamic>? profile;
  final List<Map<String, dynamic>> reactions;
  final Map<String, dynamic>? replyTo;

  const WorldMessage({
    required this.id,
    this.senderId = '',
    required this.content,
    required this.anonymousId,
    this.publicId = '',
    this.displayName = '',
    this.profilePhotoUrl,
    required this.ageRange,
    required this.createdAt,
    this.age,
    this.isMine = false,
    this.gender,
    this.countryCode,
    this.isConsented = false,
    this.requestStatus = 'none',
    this.isUnsent = false,
    this.isSystem = false,
    this.profile,
    this.reactions = const [],
    this.replyTo,
  });

  factory WorldMessage.fromJson(Map<String, dynamic> json) {
    final hints = json['hints'] is Map
        ? Map<String, dynamic>.from(json['hints'] as Map)
        : <String, dynamic>{};
    final rawProfile = json['profile'];
    final rawReactions = json['reactions'];
    final rawReply = json['replyTo'];

    return WorldMessage(
      id: json['id']?.toString() ?? '',
      senderId: (json['senderId'] ?? json['userId'])?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      anonymousId: json['anonymousId']?.toString() ?? 'World-Unknown',
      publicId: json['publicId']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? '',
      profilePhotoUrl: json['profilePhotoUrl']?.toString(),
      age: int.tryParse(json['age']?.toString() ?? ''),
      isMine:
          json['isMine'] == true ||
          json['isMine']?.toString().toLowerCase() == 'true',
      ageRange:
          json['ageRange']?.toString() ??
          hints['ageRange']?.toString() ??
          json['ageGroup']?.toString() ??
          '',
      gender: (json['gender'] ?? hints['gender'])?.toString(),
      countryCode: (json['countryCode'] ?? hints['countryCode'])?.toString(),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      isConsented: json['isConsented'] == true,
      requestStatus: json['requestStatus']?.toString() ?? 'none',
      isUnsent: json['isUnsent'] == true,
      isSystem:
          json['isSystem'] == true ||
          json['messageType']?.toString() == 'system',
      profile: rawProfile is Map ? Map<String, dynamic>.from(rawProfile) : null,
      reactions: rawReactions is List
          ? rawReactions
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList()
          : const [],
      replyTo: rawReply is Map ? Map<String, dynamic>.from(rawReply) : null,
    );
  }

  WorldMessage copyWith({
    String? content,
    bool? isUnsent,
    List<Map<String, dynamic>>? reactions,
    Map<String, dynamic>? replyTo,
    bool clearReplyTo = false,
  }) {
    return WorldMessage(
      id: id,
      senderId: senderId,
      content: content ?? this.content,
      anonymousId: anonymousId,
      publicId: publicId,
      displayName: displayName,
      profilePhotoUrl: profilePhotoUrl,
      ageRange: ageRange,
      age: age,
      isMine: isMine,
      gender: gender,
      countryCode: countryCode,
      createdAt: createdAt,
      isConsented: isConsented,
      requestStatus: requestStatus,
      isUnsent: isUnsent ?? this.isUnsent,
      isSystem: isSystem,
      profile: profile,
      reactions: reactions ?? this.reactions,
      replyTo: clearReplyTo ? null : (replyTo ?? this.replyTo),
    );
  }
}
