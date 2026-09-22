import 'package:flutter/foundation.dart';

class ApiConfig {
  static String _activeBaseUrl = 'https://server.lovydate.fun/api/v1';

  static String get baseUrl => _activeBaseUrl;

  static void setBaseUrl(String url) {
    _activeBaseUrl = url;
  }

  static const String serverHost = 'server.lovydate.fun';

  static List<String> get candidateUrls {
    return [
      'https://server.lovydate.fun/api/v1',
      if (kDebugMode) ...[
        'http://10.0.2.2:5000/api/v1',
        'http://127.0.0.1:5000/api/v1',
        'http://localhost:5000/api/v1',
      ],
    ];
  }

  static const Duration timeout = Duration(seconds: 10);

  static String resolveImageUrl(String? url) {
    if (url == null || url.trim().isEmpty) return '';
    final trimmed = url.trim();

    // MinIO direct access is private; route through server media proxy
    if (trimmed.contains('minio.lovydate.fun/images/')) {
      final key = trimmed.split('/').last;
      return '$baseUrl/media/$key';
    }

    if (trimmed.startsWith('/media/') || trimmed.startsWith('/uploads/')) {
      final cleanBase = baseUrl.endsWith('/api/v1')
          ? baseUrl.substring(0, baseUrl.length - 7)
          : baseUrl;
      return '$cleanBase$trimmed';
    }

    if (trimmed.startsWith('media/') || trimmed.startsWith('uploads/')) {
      final cleanBase = baseUrl.endsWith('/api/v1')
          ? baseUrl.substring(0, baseUrl.length - 7)
          : baseUrl;
      return '$cleanBase/$trimmed';
    }

    return trimmed;
  }
}
