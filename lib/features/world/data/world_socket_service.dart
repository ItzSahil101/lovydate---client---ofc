import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import '../../../core/network/api_client.dart';
import '../../../core/network/api_config.dart';

class WorldSocketService {
  static socket_io.Socket? _socket;
  static final StreamController<Map<String, dynamic>> _blindDateController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get blindDateEvents =>
      _blindDateController.stream;

  bool get isConnected => _socket?.connected ?? false;

  void connect({
    required void Function() onConnected,
    required void Function() onDisconnected,
    required void Function(dynamic) onMessage,
    required void Function(String) onMessageUnsent,
    required void Function(dynamic) onMessageUpdated,
    required void Function(int) onOnlineCount,
    required void Function(dynamic) onProfileRequestAccepted,
    required void Function() onProfileRequestReceived,
    required void Function(String) onError,
    required void Function(dynamic) onWarning,
  }) {
    disconnect();

    final token = ApiClient().accessToken;
    if (token == null || token.isEmpty) {
      onError('Please sign in again to use World.');
      return;
    }

    final serverUrl = Uri.parse(ApiConfig.baseUrl).origin;

    final socket = socket_io.io(
      serverUrl,
      socket_io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .enableReconnection()
          .setAuth({'token': token})
          .build(),
    );

    _socket = socket;

    socket.onConnect((_) {
      socket.emit('join:world');
    });

    socket.on('world:joined', (_) {
      onConnected();
    });

    socket.on('world:new-message', onMessage);
    socket.on('world:warning', onWarning);

    socket.on('world:message-updated', onMessageUpdated);

    socket.on('world:message-unsent', (data) {
      if (data is Map) {
        final id = data['id']?.toString();
        if (id != null && id.isNotEmpty) onMessageUnsent(id);
      }
    });

    socket.on('world:online-count', (data) {
      if (data is Map) {
        final count = data['count'];
        if (count is num) onOnlineCount(count.toInt());
      }
    });
    socket.on('world:profile-request-accepted', (data) {
      onProfileRequestAccepted(data);
    });

    socket.on('world:profile-request-received', (_) {
      onProfileRequestReceived();
    });

    socket.on('world:error', (data) {
      final message = data is Map ? data['message']?.toString() : null;
      onError(message ?? 'World connection error.');
    });

    const blindDateEventNames = [
      'blind-date:invitation',
      'blind-date:invitation-rejected',
      'blind-date:invitation-accepted',
      'blind-date:invitation-cancelled',
      'blind-date:matched',
      'blind-date:accepted',
      'blind-date:acceptance-updated',
      'blind-date:partner-accepted',
      'blind-date:ended',
      'blind-date:message',
      'blind-date:profile-request',
      'blind-date:signal',
    ];

    for (final eventName in blindDateEventNames) {
      socket.on(eventName, (data) {
        _blindDateController.add({'event': eventName, 'data': data});
      });
    }
    socket.onConnectError((_) {
      onError('Could not connect to World. Retrying...');
    });

    socket.onDisconnect((_) {
      onDisconnected();
    });

    socket.connect();
  }

  void sendMessage(String content, {String? replyToMessageId}) {
    if (!isConnected) {
      throw StateError('World is not connected.');
    }
    _socket!.emit('send:world-message', {
      'content': content,
      if (replyToMessageId != null) 'replyToMessageId': replyToMessageId,
    });
  }

  void reactToMessage(String messageId, String emoji) {
    if (!isConnected) {
      throw StateError('World is not connected.');
    }
    _socket!.emit('react:world-message', {
      'messageId': messageId,
      'emoji': emoji,
    });
  }

  void unsendMessage(String messageId) {
    if (!isConnected) {
      throw StateError('World is not connected.');
    }
    _socket!.emit('unsend:world-message', {'messageId': messageId});
  }

  void emitBlindDateEvent(String event, Map<String, dynamic> payload) {
    if (!isConnected) {
      throw StateError('World connection is not active.');
    }
    _socket!.emit(event, payload);
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }
}
