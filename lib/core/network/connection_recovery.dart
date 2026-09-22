import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Shared by API reads and the app's connection screen. A single reconnect
/// check wakes pending reads; writes are never replayed automatically.
class ConnectionRecovery extends ChangeNotifier {
  final Future<bool> Function() probe;
  final Duration retryDelay;
  bool _isOffline = false;
  bool _disposed = false;
  Timer? _retryTimer;
  Future<void>? _activeCheck;
  Completer<void>? _reconnected;

  ConnectionRecovery({
    required this.probe,
    this.retryDelay = const Duration(seconds: 5),
  });

  bool get isOffline => _isOffline;

  static bool isConnectionError(Object error) =>
      error is http.ClientException || error is TimeoutException;

  void reportFailure() {
    if (_disposed) return;
    _reconnected ??= Completer<void>();
    if (!_isOffline) {
      _isOffline = true;
      notifyListeners();
    }
    _scheduleRetry();
  }

  void reportSuccess() {
    if (_disposed) return;
    _retryTimer?.cancel();
    _retryTimer = null;
    final waiting = _reconnected;
    _reconnected = null;
    waiting?.complete();
    if (_isOffline) {
      _isOffline = false;
      notifyListeners();
    }
  }

  void _scheduleRetry() {
    if (_disposed || !_isOffline || _retryTimer != null) return;
    _retryTimer = Timer(retryDelay, () {
      _retryTimer = null;
      retryNow();
    });
  }

  Future<void> retryNow() {
    if (_disposed || !_isOffline) return Future.value();
    return _activeCheck ??= _checkConnection().whenComplete(() {
      _activeCheck = null;
      _scheduleRetry();
    });
  }

  Future<void> _checkConnection() async {
    _retryTimer?.cancel();
    _retryTimer = null;
    try {
      if (await probe()) reportSuccess();
    } catch (_) {
      // Stay on the connection screen and try again after the retry interval.
    }
  }

  Future<T> retryRead<T>(Future<T> Function() request) async {
    while (!_disposed) {
      if (_isOffline) await _reconnected!.future;
      if (_disposed) break;
      try {
        final result = await request();
        reportSuccess();
        return result;
      } catch (error) {
        if (!isConnectionError(error)) rethrow;
        reportFailure();
      }
    }
    throw StateError('Connection recovery was disposed');
  }

  @override
  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _reconnected?.complete();
    _reconnected = null;
    super.dispose();
  }
}
