import '../../../core/network/api_client.dart';
import '../models/world_member.dart';
import '../models/world_message.dart';

class WorldRepository {
  final ApiClient _api = ApiClient();

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return {};
  }

  Future<Map<String, dynamic>> fetchNotificationSettings() async {
    final response = await _api.get('/world/notification-settings');
    if (!response.isSuccess) {
      throw Exception(
        response.errorMessage ?? 'Unable to load notification settings.',
      );
    }
    final data = _map(response.data);
    return _map(data['settings'] ?? data);
  }

  Future<Map<String, dynamic>> updateNotificationSettings({
    bool? enabled,
    String? muteDuration,
  }) async {
    final response = await _api.put(
      '/world/notification-settings',
      body: {'enabled': ?enabled, 'muteDuration': ?muteDuration},
    );
    if (!response.isSuccess) {
      throw Exception(
        response.errorMessage ?? 'Unable to update notification settings.',
      );
    }
    final data = _map(response.data);
    return _map(data['settings'] ?? data);
  }

  Future<WorldMember> joinWorld() async {
    final response = await _api.post('/world/join');
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to join World.');
    }
    return WorldMember.fromJson(_map(response.data));
  }

  Future<List<WorldMessage>> fetchMessages() async {
    final response = await _api.get('/world/messages');
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to load messages.');
    }

    final data = _map(response.data);
    final raw = data['messages'];
    if (raw is! List) return [];

    return raw
        .whereType<Map>()
        .map((item) => WorldMessage.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<List<Map<String, dynamic>>> reactToMessage(
    String messageId,
    String emoji,
  ) async {
    final response = await _api.put(
      '/world/messages/$messageId/reaction',
      body: {'emoji': emoji},
    );
    if (!response.isSuccess) {
      throw Exception(
        response.errorMessage ?? 'Reaction could not be updated.',
      );
    }
    final data = _map(response.data);
    final raw = data['reactions'];
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> deleteMessageForMe(String messageId) async {
    final response = await _api.delete('/world/messages/$messageId');
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Message could not be deleted.');
    }
  }

  Future<Map<String, dynamic>> requestProfile(String anonymousId) async {
    final response = await _api.post(
      '/world/profile-requests',
      body: {'anonymousId': anonymousId},
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Request could not be sent.');
    }
    return _map(response.data);
  }

  Future<List<Map<String, dynamic>>> fetchIncomingRequests() async {
    final response = await _api.get('/world/profile-requests');
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to load requests.');
    }
    final data = _map(response.data);
    final raw = response.data is List ? response.data : data['requests'];
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<List<Map<String, dynamic>>> fetchOutgoingRequests() async {
    final response = await _api.get('/world/profile-requests/outgoing');
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to load sent requests.');
    }
    final data = _map(response.data);
    final raw = response.data is List ? response.data : data['requests'];
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> cancelOutgoingRequest(String requestId) async {
    final response = await _api.delete('/world/profile-requests/$requestId');
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to cancel request.');
    }
  }

  Future<void> respondToRequest(String requestId, String action) async {
    final response = await _api.patch(
      '/world/profile-requests/$requestId',
      body: {'action': action},
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to update request.');
    }
  }

  Future<Map<String, dynamic>> fetchConsentedProfile(String anonymousId) async {
    final response = await _api.get(
      '/world/profile/${Uri.encodeComponent(anonymousId)}',
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Profile is not available.');
    }
    return _map(response.data);
  }

  Future<List<Map<String, dynamic>>> fetchSharedProfiles() async {
    final response = await _api.get('/world/shared-profiles');
    if (!response.isSuccess) {
      throw Exception(
        response.errorMessage ?? 'Unable to load shared profiles.',
      );
    }

    final data = _map(response.data);
    final raw = response.data is List
        ? response.data
        : data['sharedProfiles'] ?? data['profiles'];

    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> reportMember(
    String anonymousId,
    String reason, {
    String? details,
  }) async {
    final response = await _api.post(
      '/world/members/${Uri.encodeComponent(anonymousId)}/report',
      body: {
        'reason': reason,
        if (details != null && details.isNotEmpty) 'details': details,
      },
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Report could not be sent.');
    }
  }
}
