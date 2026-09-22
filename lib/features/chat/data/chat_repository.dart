import '../../../core/network/api_client.dart';
import '../models/chat_conversation.dart';
import '../models/chat_message.dart';

class ChatRepository {
  final ApiClient _apiClient;

  ChatRepository({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  Future<List<ChatConversation>> fetchConversations() async {
    try {
      final response = await _apiClient.get('/chat');
      if (response.isSuccess && response.data != null) {
        List<dynamic> list = [];
        if (response.data is Map<String, dynamic> &&
            response.data['conversations'] is List) {
          list = response.data['conversations'] as List<dynamic>;
        } else if (response.data is List) {
          list = response.data as List<dynamic>;
        }
        return list
            .map((e) => ChatConversation.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<ChatConversation?> fetchConversationDetails(
    String conversationId,
  ) async {
    try {
      final response = await _apiClient.get('/chat/$conversationId');
      if (response.isSuccess &&
          response.data != null &&
          response.data is Map<String, dynamic>) {
        return ChatConversation.fromJson(response.data as Map<String, dynamic>);
      }
    } catch (_) {}
    return null;
  }

  Future<List<ChatMessage>> fetchMessages(
    String conversationId, {
    String currentUserId = '',
  }) async {
    try {
      final response = await _apiClient.get('/chat/$conversationId/messages');
      if (response.isSuccess && response.data != null) {
        List<dynamic> list = [];
        if (response.data is List) {
          list = response.data as List<dynamic>;
        } else if (response.data is Map<String, dynamic> &&
            response.data['items'] is List) {
          list = response.data['items'] as List<dynamic>;
        }
        return list
            .map(
              (e) => ChatMessage.fromJson(
                e as Map<String, dynamic>,
                currentUserId: currentUserId,
              ),
            )
            .toList();
      }
    } catch (_) {
      rethrow;
    }
    throw StateError('Messages could not be loaded');
  }

  Future<ChatMessage?> sendMessage(
    String conversationId,
    String content, {
    String? replyToMessageId,
    String currentUserId = '',
  }) async {
    try {
      final response = await _apiClient.post(
        '/chat/$conversationId/messages',
        body: {'content': content, 'replyToMessageId': ?replyToMessageId},
      );
      if (response.isSuccess &&
          response.data != null &&
          response.data is Map<String, dynamic>) {
        return ChatMessage.fromJson(
          response.data as Map<String, dynamic>,
          currentUserId: currentUserId,
        );
      }
    } catch (_) {}
    return null;
  }

  Future<ChatMessage?> sendAttachment(
    String conversationId,
    ChatMediaUpload upload, {
    String? replyToMessageId,
    String currentUserId = '',
    String caption = '',
  }) async {
    try {
      final response = await _apiClient.post(
        '/chat/$conversationId/messages',
        body: {
          'content': caption,
          'replyToMessageId': ?replyToMessageId,
          'type': upload.kind,
          'mediaUrl': upload.url,
          'mimeType': upload.mimeType,
          'sizeBytes': upload.sizeBytes,
          'durationSeconds': upload.durationSeconds,
        },
      );
      if (response.isSuccess && response.data is Map<String, dynamic>) {
        return ChatMessage.fromJson(
          response.data as Map<String, dynamic>,
          currentUserId: currentUserId,
        );
      }
    } catch (_) {}
    return null;
  }

  Future<ChatMessage?> reactToMessage(
    String conversationId,
    String messageId,
    String emoji, {
    String currentUserId = '',
  }) async {
    final response = await _apiClient.put(
      '/chat/$conversationId/messages/$messageId/reaction',
      body: {'emoji': emoji},
    );
    return response.isSuccess && response.data is Map<String, dynamic>
        ? ChatMessage.fromJson(
            response.data as Map<String, dynamic>,
            currentUserId: currentUserId,
          )
        : null;
  }

  Future<bool> deleteMessageForMe(
    String conversationId,
    String messageId,
  ) async {
    final response = await _apiClient.delete(
      '/chat/$conversationId/messages/$messageId',
    );
    return response.isSuccess;
  }

  Future<ChatMessage?> unsendMessage(
    String conversationId,
    String messageId, {
    String currentUserId = '',
  }) async {
    final response = await _apiClient.delete(
      '/chat/$conversationId/messages/$messageId/unsend',
    );
    return response.isSuccess && response.data is Map<String, dynamic>
        ? ChatMessage.fromJson(
            response.data as Map<String, dynamic>,
            currentUserId: currentUserId,
          )
        : null;
  }

  Future<bool> markRead(String conversationId, String lastMessageId) async {
    try {
      final response = await _apiClient.post(
        '/chat/$conversationId/read',
        body: {'lastMessageId': lastMessageId},
      );
      return response.isSuccess;
    } catch (_) {
      return false;
    }
  }
}
