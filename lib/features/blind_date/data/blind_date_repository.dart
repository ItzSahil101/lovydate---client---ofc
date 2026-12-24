import '../../../core/network/api_client.dart';
import '../models/blind_date_models.dart';

class BlindDateRepository {
  final ApiClient _api = ApiClient();

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  List<dynamic> _list(dynamic value) {
    if (value is List) return value;
    if (value is Map && value['items'] is List) {
      return value['items'] as List;
    }
    return const [];
  }

  Future<BlindDateSession?> getActiveSession() async {
    final response = await _api.get('/world/blind-date/session');
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to load active call.');
    }

    final root = _map(response.data);

    // The API can return {success: true, data: null} when no session exists.
    if (root.containsKey('data') && root['data'] == null) return null;

    final raw = root.containsKey('session')
        ? root['session']
        : root.containsKey('activeSession')
        ? root['activeSession']
        : root.containsKey('data')
        ? root['data']
        : response.data;

    if (raw == null || raw == false) return null;
    if (raw is! Map) return null;

    final sessionData = Map<String, dynamic>.from(raw);
    final id = (sessionData['id'] ?? sessionData['sessionId'] ?? '')
        .toString()
        .trim();

    if (id.isEmpty) return null;

    return BlindDateSession.fromJson(sessionData);
  }

  Future<BlindDateSession?> joinQueue() async {
    final response = await _api.post('/world/blind-date/queue');
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to find a match.');
    }
    final data = _map(response.data);
    if (data['matched'] == false || data['status'] == 'waiting') return null;
    if (data['id'] == null && data['sessionId'] == null) return null;
    return BlindDateSession.fromJson(data);
  }

  Future<int> getQueueCount() async {
    final response = await _api.get('/world/blind-date/queue/count');
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to load match count.');
    }

    final root = _map(response.data);
    final data = _map(root['data']);
    final raw = root['count'] ?? data['count'];
    return raw is num ? raw.toInt() : int.tryParse('$raw') ?? 0;
  }

  Future<void> leaveQueue() async {
    final response = await _api.delete('/world/blind-date/queue');
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to leave matchmaking.');
    }
  }

  Future<void> acceptSession(String sessionId) async {
    if (sessionId.trim().isEmpty) {
      throw StateError('Cannot accept a session without a session ID.');
    }
    final response = await _api.post(
      '/world/blind-date/session/$sessionId/accept',
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to accept call.');
    }
  }

  Future<void> endSession(String sessionId) async {
    if (sessionId.trim().isEmpty) {
      throw StateError('Cannot end a session without a session ID.');
    }
    final response = await _api.delete('/world/blind-date/session/$sessionId');
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to end call.');
    }
  }

  Future<List<Map<String, dynamic>>> getOutgoingInvitations() async {
    final response = await _api.get('/world/blind-date/invitations/outgoing');
    if (!response.isSuccess) {
      throw Exception(
        response.errorMessage ?? 'Unable to load sent invitations.',
      );
    }
    return _list(
      response.data,
    ).whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
  }

  Future<List<BlindDateInvitation>> getIncomingInvitations() async {
    final response = await _api.get('/world/blind-date/invitations');
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to load invitations.');
    }
    return _list(response.data)
        .whereType<Map>()
        .map(
          (item) =>
              BlindDateInvitation.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<String> inviteMember(String receiverId) async {
    final response = await _api.post(
      '/world/blind-date/invitations',
      body: {'receiverId': receiverId},
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to send invitation.');
    }
    final data = _map(response.data);
    final invitationId = data['invitationId']?.toString() ?? '';
    if (invitationId.isEmpty) {
      throw StateError('Server did not return an invitation ID.');
    }
    return invitationId;
  }

  Future<void> respondToInvitation(String invitationId, String action) async {
    final response = await _api.patch(
      '/world/blind-date/invitations/$invitationId',
      body: {'action': action},
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to respond.');
    }
  }

  Future<void> cancelInvitation(String invitationId) async {
    final response = await _api.delete(
      '/world/blind-date/invitations/$invitationId',
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to cancel invitation.');
    }
  }

  Future<void> sendMessage(String sessionId, String content) async {
    if (sessionId.trim().isEmpty) {
      throw StateError('Cannot send a message without a session ID.');
    }
    final response = await _api.post(
      '/world/blind-date/session/$sessionId/messages',
      body: {'content': content},
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to send message.');
    }
  }

  Future<void> blockPartner(String partnerUserId) async {
    if (partnerUserId.isEmpty) {
      throw Exception('Partner information is unavailable.');
    }
    final response = await _api.post(
      '/blocks',
      body: {'targetUserId': partnerUserId},
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to block this user.');
    }
  }

  Future<void> reportPartner(
    String partnerUserId,
    String reason,
    String? details,
  ) async {
    if (partnerUserId.isEmpty) {
      throw Exception('Partner information is unavailable.');
    }
    final response = await _api.post(
      '/reports',
      body: {
        'targetUserId': partnerUserId,
        'reason': reason,
        'details': details,
      },
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to submit report.');
    }
  }

  Future<void> requestPartnerProfile(String sessionId) async {
    final response = await _api.post(
      '/world/blind-date/session/$sessionId/profile-request',
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to request profile.');
    }
  }

  Future<Map<String, dynamic>> getPartnerProfile(String sessionId) async {
    final response = await _api.get(
      '/world/blind-date/session/$sessionId/partner-profile',
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Unable to load profile.');
    }
    return _map(response.data);
  }
}
