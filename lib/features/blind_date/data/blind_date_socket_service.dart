import 'dart:async';

import '../../world/data/world_socket_service.dart';

class BlindDateSocketService {
  final WorldSocketService _worldSocket = WorldSocketService();

  Stream<Map<String, dynamic>> get events => _worldSocket.blindDateEvents;

  void sendSignal({
    required String sessionId,
    required Map<String, dynamic> signal,
  }) {
    _worldSocket.emitBlindDateEvent('blind-date:signal', {
      'sessionId': sessionId,
      'signal': signal,
    });
  }

  void sendMessage({required String sessionId, required String content}) {
    _worldSocket.emitBlindDateEvent('blind-date:message', {
      'sessionId': sessionId,
      'content': content,
    });
  }

  void endCall(String sessionId) {
    _worldSocket.emitBlindDateEvent('blind-date:end', {'sessionId': sessionId});
  }

  StreamSubscription<Map<String, dynamic>> listen(
    void Function(Map<String, dynamic>) onEvent,
  ) {
    return events.listen(onEvent);
  }
}
