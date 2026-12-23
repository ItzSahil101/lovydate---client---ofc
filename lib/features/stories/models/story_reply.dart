class StoryReply {
  final String id;
  final String storyId;
  final String senderId;
  final String senderName;
  final String message;
  final String moderationStatus;
  final DateTime? createdAt;

  const StoryReply({
    required this.id,
    required this.storyId,
    required this.senderId,
    required this.senderName,
    required this.message,
    this.moderationStatus = '',
    this.createdAt,
  });

  factory StoryReply.fromJson(Map<String, dynamic> json) {
    DateTime? createdAt;
    try {
      if (json['createdAt'] != null) {
        createdAt = DateTime.parse(json['createdAt'].toString());
      }
    } catch (_) {}

    return StoryReply(
      id: json['id']?.toString() ?? '',
      storyId: json['storyId']?.toString() ?? '',
      senderId: json['senderId']?.toString() ?? '',
      senderName: json['senderName']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      moderationStatus: json['moderationStatus']?.toString() ?? '',
      createdAt: createdAt,
    );
  }
}
