class ChatMessageReply {
  final String id;
  final String senderId;
  final String content;
  final String type;
  final bool isUnsent;
  const ChatMessageReply({
    required this.id,
    required this.senderId,
    required this.content,
    this.type = 'text',
    this.isUnsent = false,
  });
  factory ChatMessageReply.fromJson(Map<String, dynamic> json) =>
      ChatMessageReply(
        id: json['id']?.toString() ?? '',
        senderId: json['senderId']?.toString() ?? '',
        content: json['isUnsent'] == true
            ? ''
            : json['content']?.toString() ?? '',
        type: json['type']?.toString() ?? 'text',
        isUnsent: json['isUnsent'] == true,
      );
}

class ChatReaction {
  final String userId;
  final String emoji;
  const ChatReaction({required this.userId, required this.emoji});
  factory ChatReaction.fromJson(Map<String, dynamic> json) => ChatReaction(
    userId: json['userId']?.toString() ?? '',
    emoji: json['emoji']?.toString() ?? '',
  );
}

class ChatMessage {
  final String id;
  final String conversationId;
  final String senderId;
  final String content;
  final String type;
  final String mediaUrl;
  final String mimeType;
  final int sizeBytes;
  final int durationSeconds;
  final String createdAt;
  final bool isMe;
  final bool isSeen;
  final String seenAgo;
  final bool isUnsent;
  final ChatMessageReply? replyTo;
  final List<ChatReaction> reactions;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.content,
    this.type = 'text',
    this.mediaUrl = '',
    this.mimeType = '',
    this.sizeBytes = 0,
    this.durationSeconds = 0,
    required this.createdAt,
    this.isMe = false,
    this.isSeen = false,
    this.seenAgo = '',
    this.isUnsent = false,
    this.replyTo,
    this.reactions = const [],
  });

  factory ChatMessage.fromJson(
    Map<String, dynamic> json, {
    String currentUserId = '',
  }) {
    final sender = json['senderId']?.toString() ?? '';
    return ChatMessage(
      id: json['id']?.toString() ?? '',
      conversationId: json['conversationId']?.toString() ?? '',
      senderId: sender,
      content: json['isUnsent'] == true
          ? ''
          : json['content']?.toString() ?? '',
      type: json['type']?.toString() ?? 'text',
      mediaUrl: json['isUnsent'] == true
          ? ''
          : json['mediaUrl']?.toString() ?? '',
      mimeType: json['mimeType']?.toString() ?? '',
      sizeBytes: _asInt(json['sizeBytes']),
      durationSeconds: _asInt(json['durationSeconds']),
      createdAt: json['createdAt']?.toString() ?? '',
      isMe: currentUserId.isNotEmpty && sender == currentUserId,
      isSeen: json['isSeen'] == true,
      seenAgo: json['seenAgo']?.toString() ?? '',
      isUnsent: json['isUnsent'] == true,
      replyTo:
          json['isUnsent'] != true && json['replyTo'] is Map<String, dynamic>
          ? ChatMessageReply.fromJson(json['replyTo'] as Map<String, dynamic>)
          : null,
      reactions: json['isUnsent'] != true && json['reactions'] is List
          ? (json['reactions'] as List)
                .whereType<Map<String, dynamic>>()
                .map(ChatReaction.fromJson)
                .toList()
          : const [],
    );
  }

  String get formattedTime {
    if (createdAt.isEmpty) return '';
    try {
      final date = DateTime.parse(createdAt).toLocal();
      final hour = date.hour > 12
          ? date.hour - 12
          : (date.hour == 0 ? 12 : date.hour);
      final minute = date.minute.toString().padLeft(2, '0');
      final period = date.hour >= 12 ? 'PM' : 'AM';
      return '$hour:$minute $period';
    } catch (_) {
      return '';
    }
  }

  ChatMessage copyWith({
    String? id,
    String? conversationId,
    String? senderId,
    String? content,
    String? type,
    String? mediaUrl,
    String? mimeType,
    int? sizeBytes,
    int? durationSeconds,
    String? createdAt,
    bool? isMe,
    bool? isSeen,
    String? seenAgo,
    bool? isUnsent,
    ChatMessageReply? replyTo,
    List<ChatReaction>? reactions,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      senderId: senderId ?? this.senderId,
      content: content ?? this.content,
      type: type ?? this.type,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      createdAt: createdAt ?? this.createdAt,
      isMe: isMe ?? this.isMe,
      isSeen: isSeen ?? this.isSeen,
      seenAgo: seenAgo ?? this.seenAgo,
      isUnsent: isUnsent ?? this.isUnsent,
      replyTo: replyTo ?? this.replyTo,
      reactions: reactions ?? this.reactions,
    );
  }

  static int _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
