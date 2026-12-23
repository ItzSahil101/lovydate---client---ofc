import '../../../core/network/api_config.dart';

class NotificationItem {
  final String id;
  final String recipientId;
  final String senderId;
  final String senderName;
  final String senderAvatar;
  final String type; // 'like', 'comment', 'mention', 'match'
  final String? entityId;
  final String message;
  final bool isRead;
  final String timeAgo;
  final DateTime? createdAt;

  const NotificationItem({
    required this.id,
    required this.recipientId,
    required this.senderId,
    required this.senderName,
    required this.senderAvatar,
    required this.type,
    this.entityId,
    required this.message,
    this.isRead = false,
    this.timeAgo = '',
    this.createdAt,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    String formattedTime = '';
    DateTime? dt;
    if (json['createdAt'] != null) {
      try {
        dt = DateTime.parse(json['createdAt'].toString()).toLocal();
        final diff = DateTime.now().difference(dt);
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

    return NotificationItem(
      id: json['id']?.toString() ?? '',
      recipientId: json['recipientId']?.toString() ?? '',
      senderId: json['senderId']?.toString() ?? '',
      senderName: json['type']?.toString() == 'world_message'
          ? 'Lovy World'
          : (json['senderName']?.toString() ?? 'Someone'),
      senderAvatar: json['type']?.toString() == 'world_message'
          ? ''
          : ApiConfig.resolveImageUrl(json['senderAvatar']?.toString()),
      type: json['type']?.toString() ?? 'mention',
      entityId: json['entityId']?.toString(),
      message: json['message']?.toString() ?? '',
      isRead: json['isRead'] == true,
      timeAgo: formattedTime,
      createdAt: dt,
    );
  }

  NotificationItem copyWith({
    String? id,
    String? recipientId,
    String? senderId,
    String? senderName,
    String? senderAvatar,
    String? type,
    String? entityId,
    String? message,
    bool? isRead,
    String? timeAgo,
    DateTime? createdAt,
  }) {
    return NotificationItem(
      id: id ?? this.id,
      recipientId: recipientId ?? this.recipientId,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderAvatar: senderAvatar ?? this.senderAvatar,
      type: type ?? this.type,
      entityId: entityId ?? this.entityId,
      message: message ?? this.message,
      isRead: isRead ?? this.isRead,
      timeAgo: timeAgo ?? this.timeAgo,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
