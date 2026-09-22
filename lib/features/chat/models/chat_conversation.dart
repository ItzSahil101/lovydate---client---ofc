import '../../../../core/network/api_config.dart';

class ChatConversation {
  final String id;
  final String matchId;
  final bool isMatched;
  final String partnerUserId;
  final String partnerName;
  final String partnerPhotoUrl;
  final int partnerAge;
  final String partnerCity;
  final String partnerLastActiveAt;
  final bool partnerIsOnline;
  final String lastMessageContent;
  final String lastMessageType;
  final String lastMessageCreatedAt;
  final int unreadCount;
  final String? partnerLastReadMessageId;

  const ChatConversation({
    required this.id,
    this.matchId = '',
    this.isMatched = true,
    required this.partnerUserId,
    required this.partnerName,
    this.partnerPhotoUrl = '',
    this.partnerAge = 0,
    this.partnerCity = '',
    this.partnerLastActiveAt = '',
    this.partnerIsOnline = false,
    this.lastMessageContent = '',
    this.lastMessageType = 'text',
    this.lastMessageCreatedAt = '',
    this.unreadCount = 0,
    this.partnerLastReadMessageId,
  });

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    return ChatConversation(
      id: json['id']?.toString() ?? '',
      matchId: json['matchId']?.toString() ?? '',
      isMatched: json['isMatched'] != false,
      partnerUserId: json['partnerUserId']?.toString() ?? '',
      partnerName: json['partnerName']?.toString() ?? 'Match',
      partnerPhotoUrl: ApiConfig.resolveImageUrl(
        json['partnerPhotoUrl']?.toString(),
      ),
      partnerAge: json['partnerAge'] is int ? json['partnerAge'] : 0,
      partnerCity: json['partnerCity']?.toString() ?? '',
      partnerLastActiveAt: json['partnerLastActiveAt']?.toString() ?? '',
      partnerIsOnline: json['partnerIsOnline'] == true,
      lastMessageContent: json['lastMessageContent']?.toString() ?? '',
      lastMessageType: json['lastMessageType']?.toString() ?? 'text',
      lastMessageCreatedAt: json['lastMessageCreatedAt']?.toString() ?? '',
      unreadCount: json['unreadCount'] is int ? json['unreadCount'] : 0,
      partnerLastReadMessageId: json['partnerLastReadMessageId']?.toString(),
    );
  }

  String get timeAgo {
    if (lastMessageCreatedAt.isEmpty) return '';
    try {
      DateTime date;
      if (lastMessageCreatedAt.endsWith('Z') ||
          lastMessageCreatedAt.contains('+')) {
        date = DateTime.parse(lastMessageCreatedAt).toLocal();
      } else {
        date = DateTime.parse('${lastMessageCreatedAt}Z').toLocal();
      }
      final diff = DateTime.now().difference(date);
      if (diff.isNegative || diff.inMinutes < 1) return 'now';
      if (diff.inHours < 1) return '${diff.inMinutes}m';
      if (diff.inDays < 1) return '${diff.inHours}h';
      if (diff.inDays < 7) return '${diff.inDays}d';
      return '${(diff.inDays / 7).floor()}w';
    } catch (_) {
      return '';
    }
  }

  String get lastMessagePreview {
    if (lastMessageContent.isNotEmpty) return lastMessageContent;
    switch (lastMessageType) {
      case 'image':
        return 'Photo';
      case 'video':
        return 'Video';
      case 'audio':
        return 'Voice message';
      default:
        return 'Start chatting';
    }
  }

  String get activeStatus {
    if (partnerIsOnline) return 'Online';
    if (partnerLastActiveAt.isEmpty) return 'Offline';
    try {
      DateTime date;
      if (partnerLastActiveAt.endsWith('Z') ||
          partnerLastActiveAt.contains('+')) {
        date = DateTime.parse(partnerLastActiveAt).toLocal();
      } else {
        date = DateTime.parse('${partnerLastActiveAt}Z').toLocal();
      }
      final now = DateTime.now();
      final diff = now.difference(date);
      if (diff.isNegative || diff.inMinutes < 2) return 'Active just now';
      if (diff.inMinutes < 60) return 'Active ${diff.inMinutes}m ago';
      if (diff.inHours < 24) return 'Active ${diff.inHours}h ago';
      if (diff.inDays < 2) return 'Active yesterday';
      if (diff.inDays < 7) return 'Active ${diff.inDays}d ago';
      return 'Offline';
    } catch (_) {
      return 'Offline';
    }
  }
}
