import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_config.dart';
import 'connection_recovery.dart';

class ApiResponse<T> {
  final bool isSuccess;
  final T? data;
  final String? errorCode;
  final String? errorMessage;

  ApiResponse({
    required this.isSuccess,
    this.data,
    this.errorCode,
    this.errorMessage,
  });
}

class ChatMediaUpload {
  final String url;
  final String kind;
  final String mimeType;
  final int sizeBytes;
  final int? durationSeconds;

  const ChatMediaUpload({
    required this.url,
    required this.kind,
    required this.mimeType,
    required this.sizeBytes,
    this.durationSeconds,
  });
}

class SavedAccount {
  final String userId;
  final String email;
  final String displayName;
  final String avatarUrl;
  final String accessToken;
  final String refreshToken;

  const SavedAccount({
    required this.userId,
    required this.email,
    required this.displayName,
    required this.avatarUrl,
    required this.accessToken,
    required this.refreshToken,
  });

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'email': email,
    'displayName': displayName,
    'avatarUrl': avatarUrl,
    'accessToken': accessToken,
    'refreshToken': refreshToken,
  };

  factory SavedAccount.fromJson(Map<String, dynamic> json) => SavedAccount(
    userId: json['userId']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    displayName: json['displayName']?.toString() ?? '',
    avatarUrl: json['avatarUrl']?.toString() ?? '',
    accessToken: json['accessToken']?.toString() ?? '',
    refreshToken: json['refreshToken']?.toString() ?? '',
  );
}

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;
  ApiClient._internal();

  final http.Client _client = http.Client();
  late final ConnectionRecovery connection = ConnectionRecovery(
    probe: _probeConnection,
  );
  String? _accessToken;
  bool _hasDiscoveredHost = false;
  Future<bool>? _refreshFuture;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _accessToken = prefs.getString('access_token');
    await discoverActiveHost();
  }

  Future<void> discoverActiveHost() async {
    if (_hasDiscoveredHost) return;

    for (final base in ApiConfig.candidateUrls) {
      try {
        final uri = Uri.parse(base.replaceAll('/api/v1', '/health/live'));
        final res = await _client
            .get(uri)
            .timeout(const Duration(milliseconds: 1500));
        if (res.statusCode == 200) {
          ApiConfig.setBaseUrl(base);
          _hasDiscoveredHost = true;
          return;
        }
      } catch (_) {}
    }

    // No host responded - fall back to the primary production URL so all
    // subsequent requests still go somewhere (they may fail gracefully with
    // network errors instead of crashing on a null baseUrl).
    ApiConfig.setBaseUrl(ApiConfig.candidateUrls.first);
    _hasDiscoveredHost = true;
  }

  Future<bool> _probeConnection() async {
    await discoverActiveHost();
    final uri = Uri.parse(
      ApiConfig.baseUrl.replaceAll('/api/v1', '/health/live'),
    );
    final response = await _client
        .get(uri)
        .timeout(const Duration(milliseconds: 1500));
    return response.statusCode == 200;
  }

  Future<void> setTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _accessToken = accessToken;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', accessToken);
    await prefs.setString('refresh_token', refreshToken);
    await _updateSavedAccountTokens(accessToken, refreshToken);
    // Notify any listener that wants to run after a token is available
    // (e.g. FCM token sync). Fire-and-forget via microtask.
    if (_onTokensSet != null) {
      Future.microtask(() => _onTokensSet?.call());
    }
  }

  // Callback invoked every time setTokens() completes successfully.
  // Register this from NotificationService after initialization.
  VoidCallback? _onTokensSet;

  void registerOnTokensSet(VoidCallback callback) {
    _onTokensSet = callback;
  }

  Future<void> clearTokens() async {
    _accessToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
  }

  Future<List<SavedAccount>> getSavedAccounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('saved_accounts_list_v1');
      if (str == null || str.isEmpty) return [];
      final list = jsonDecode(str) as List<dynamic>;
      return list
          .map((item) => SavedAccount.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveAccountProfile({
    required String userId,
    required String email,
    required String displayName,
    required String avatarUrl,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final currentAccess =
          prefs.getString('access_token') ?? _accessToken ?? '';
      final currentRefresh = prefs.getString('refresh_token') ?? '';
      if (currentAccess.isEmpty) return;

      final accounts = await getSavedAccounts();
      final updated = accounts
          .where((a) => a.userId != userId && a.email != email)
          .toList();

      updated.insert(
        0,
        SavedAccount(
          userId: userId,
          email: email,
          displayName: displayName,
          avatarUrl: avatarUrl,
          accessToken: currentAccess,
          refreshToken: currentRefresh,
        ),
      );

      // Max 3 stored accounts
      final clamped = updated.take(3).toList();
      await prefs.setString(
        'saved_accounts_list_v1',
        jsonEncode(clamped.map((a) => a.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<bool> switchAccount(SavedAccount account) async {
    await setTokens(
      accessToken: account.accessToken,
      refreshToken: account.refreshToken,
    );

    if (_isTokenExpired(account.accessToken)) {
      final refreshed = await _tryRefreshToken();
      if (!refreshed) {
        await clearTokens();
        return false;
      }
    }

    // Refresh its position and persist any token rotation.
    await saveAccountProfile(
      userId: account.userId,
      email: account.email,
      displayName: account.displayName,
      avatarUrl: account.avatarUrl,
    );
    return true;
  }

  Future<void> _updateSavedAccountTokens(
    String accessToken,
    String refreshToken,
  ) async {
    try {
      final userId = _tokenPayload(accessToken)?['userId']?.toString();
      if (userId == null || userId.isEmpty) return;
      final prefs = await SharedPreferences.getInstance();
      final accounts = await getSavedAccounts();
      final index = accounts.indexWhere((account) => account.userId == userId);
      if (index < 0) return;
      final old = accounts[index];
      accounts[index] = SavedAccount(
        userId: old.userId,
        email: old.email,
        displayName: old.displayName,
        avatarUrl: old.avatarUrl,
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
      await prefs.setString(
        'saved_accounts_list_v1',
        jsonEncode(accounts.map((account) => account.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> removeSavedAccount(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final accounts = await getSavedAccounts();
      final updated = accounts.where((a) => a.userId != userId).toList();
      await prefs.setString(
        'saved_accounts_list_v1',
        jsonEncode(updated.map((a) => a.toJson()).toList()),
      );
    } catch (_) {}
  }

  String? get accessToken => _accessToken;

  String? get token => _accessToken;

  bool get isAuthenticated =>
      _accessToken != null &&
      _accessToken!.isNotEmpty &&
      !_isTokenExpired(_accessToken!);

  String? get currentUserId {
    final map = _tokenPayload(_accessToken);
    return map?['userId']?.toString() ??
        map?['id']?.toString() ??
        map?['sub']?.toString();
  }

  String? get currentUserEmail =>
      _tokenPayload(_accessToken)?['email']?.toString();

  Map<String, dynamic>? _tokenPayload(String? token) {
    if (token == null || token.isEmpty) return null;
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final payload = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      final decoded = jsonDecode(payload);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  bool _isTokenExpired(String token) {
    final exp = _tokenPayload(token)?['exp'];
    if (exp is! num) return true;
    final expiry = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
    return expiry.isBefore(DateTime.now().add(const Duration(seconds: 30)));
  }

  Map<String, String> _headers({Map<String, String>? extra}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (_accessToken != null) {
      headers['Authorization'] = 'Bearer $_accessToken';
    }
    if (extra != null) {
      headers.addAll(extra);
    }
    return headers;
  }

  Future<bool> _tryRefreshToken() async {
    final activeRefresh = _refreshFuture;
    if (activeRefresh != null) return activeRefresh;

    final refresh = _performRefreshToken();
    _refreshFuture = refresh;
    try {
      return await refresh;
    } finally {
      if (identical(_refreshFuture, refresh)) _refreshFuture = null;
    }
  }

  Future<bool> _performRefreshToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString('refresh_token');
      if (refreshToken == null || refreshToken.isEmpty) {
        return false;
      }

      if (!_hasDiscoveredHost) await discoverActiveHost();

      final uri = Uri.parse('${ApiConfig.baseUrl}/auth/refresh');
      final res = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({'refreshToken': refreshToken}),
          )
          .timeout(const Duration(seconds: 8));

      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = jsonDecode(res.body);
        final data = body['data'] ?? body;
        final newAccess = data['accessToken']?.toString();
        final newRefresh = data['refreshToken']?.toString() ?? refreshToken;
        if (newAccess != null) {
          await setTokens(accessToken: newAccess, refreshToken: newRefresh);
          return true;
        }
      }

      if (res.statusCode == 401 || res.statusCode == 403) {
        await clearTokens();
      }
    } catch (_) {}

    return false;
  }

  Future<ApiResponse<dynamic>> get(
    String path, {
    Map<String, String>? queryParams,
    bool retryOn401 = true,
  }) async {
    if (!_hasDiscoveredHost) await discoverActiveHost();
    try {
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}$path',
      ).replace(queryParameters: queryParams);
      final response = await _client
          .get(uri, headers: _headers())
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 401 && retryOn401) {
        final refreshed = await _tryRefreshToken();
        if (refreshed) {
          return await get(path, queryParams: queryParams, retryOn401: false);
        }
      }

      return _parseResponse(response);
    } catch (e) {
      return ApiResponse(isSuccess: false, errorMessage: 'Network error: $e');
    }
  }

  Future<ApiResponse<Uint8List>> getBytes(
    String path, {
    bool retryOn401 = true,
  }) async {
    if (!_hasDiscoveredHost) await discoverActiveHost();

    try {
      final parsedUri = Uri.parse(path);
      final baseUri = Uri.parse(ApiConfig.baseUrl);
      final uri = parsedUri.hasScheme
          ? parsedUri
          : Uri.parse('${ApiConfig.baseUrl}$path');

      if (uri.origin != baseUri.origin) {
        return ApiResponse(
          isSuccess: false,
          errorMessage: 'Media URL host is not trusted',
        );
      }

      final response = await _client
          .get(uri, headers: _headers())
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 401 && retryOn401) {
        final refreshed = await _tryRefreshToken();
        if (refreshed) {
          return await getBytes(path, retryOn401: false);
        }
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ApiResponse(isSuccess: true, data: response.bodyBytes);
      }

      return ApiResponse(
        isSuccess: false,
        errorMessage: 'Media request failed: ${response.statusCode}',
      );
    } catch (e) {
      return ApiResponse(
        isSuccess: false,
        errorMessage: 'Media loading error: $e',
      );
    }
  }

  Future<ApiResponse<dynamic>> post(
    String path, {
    dynamic body,
    String? idempotencyKey,
    bool retryOn401 = true,
  }) async {
    if (!_hasDiscoveredHost) await discoverActiveHost();
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}$path');
      final extra = idempotencyKey != null
          ? {'Idempotency-Key': idempotencyKey}
          : null;
      final response = await _client
          .post(
            uri,
            headers: _headers(extra: extra),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 401 && retryOn401) {
        final refreshed = await _tryRefreshToken();
        if (refreshed) {
          return await post(
            path,
            body: body,
            idempotencyKey: idempotencyKey,
            retryOn401: false,
          );
        }
      }

      return _parseResponse(response);
    } catch (e) {
      return ApiResponse(isSuccess: false, errorMessage: 'Network error: $e');
    }
  }

  Future<ApiResponse<dynamic>> put(
    String path, {
    dynamic body,
    bool retryOn401 = true,
  }) async {
    if (!_hasDiscoveredHost) await discoverActiveHost();
    try {
      final parsedUri = Uri.parse(path);
      final baseUri = Uri.parse(ApiConfig.baseUrl);
      final uri = parsedUri.hasScheme
          ? parsedUri
          : Uri.parse('${ApiConfig.baseUrl}$path');

      if (uri.origin != baseUri.origin) {
        return ApiResponse(
          isSuccess: false,
          errorMessage: 'Media URL host is not trusted',
        );
      }

      final response = await _client
          .put(
            uri,
            headers: _headers(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 401 && retryOn401) {
        final refreshed = await _tryRefreshToken();
        if (refreshed) {
          return await put(path, body: body, retryOn401: false);
        }
      }

      return _parseResponse(response);
    } catch (e) {
      return ApiResponse(isSuccess: false, errorMessage: 'Network error: $e');
    }
  }

  Future<ApiResponse<dynamic>> patch(
    String path, {
    dynamic body,
    bool retryOn401 = true,
  }) async {
    if (!_hasDiscoveredHost) await discoverActiveHost();
    try {
      final parsedUri = Uri.parse(path);
      final baseUri = Uri.parse(ApiConfig.baseUrl);
      final uri = parsedUri.hasScheme
          ? parsedUri
          : Uri.parse('${ApiConfig.baseUrl}$path');

      if (uri.origin != baseUri.origin) {
        return ApiResponse(
          isSuccess: false,
          errorMessage: 'Media URL host is not trusted',
        );
      }

      final response = await _client
          .patch(
            uri,
            headers: _headers(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 401 && retryOn401) {
        final refreshed = await _tryRefreshToken();
        if (refreshed) {
          return await patch(path, body: body, retryOn401: false);
        }
      }

      return _parseResponse(response);
    } catch (e) {
      return ApiResponse(isSuccess: false, errorMessage: 'Network error: $e');
    }
  }

  Future<ApiResponse<dynamic>> delete(
    String path, {
    dynamic body,
    bool retryOn401 = true,
  }) async {
    if (!_hasDiscoveredHost) await discoverActiveHost();
    try {
      final parsedUri = Uri.parse(path);
      final baseUri = Uri.parse(ApiConfig.baseUrl);
      final uri = parsedUri.hasScheme
          ? parsedUri
          : Uri.parse('${ApiConfig.baseUrl}$path');

      if (uri.origin != baseUri.origin) {
        return ApiResponse(
          isSuccess: false,
          errorMessage: 'Media URL host is not trusted',
        );
      }

      final response = await _client
          .delete(
            uri,
            headers: _headers(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(ApiConfig.timeout);

      if (response.statusCode == 401 && retryOn401) {
        final refreshed = await _tryRefreshToken();
        if (refreshed) {
          return await delete(path, body: body, retryOn401: false);
        }
      }

      return _parseResponse(response);
    } catch (e) {
      return ApiResponse(isSuccess: false, errorMessage: 'Network error: $e');
    }
  }

  Future<ApiResponse<String>> uploadPhoto(
    XFile file, {
    bool forFeed = false,
    bool retryOn401 = true,
  }) async {
    if (!_hasDiscoveredHost) await discoverActiveHost();
    try {
      final endpoint = forFeed ? '/media/feed-upload' : '/media/upload';
      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
      final request = http.MultipartRequest('POST', uri);
      request.headers['Accept'] = 'application/json';

      if (_accessToken != null) {
        request.headers['Authorization'] = 'Bearer $_accessToken';
      }

      final bytes = await file.readAsBytes();
      request.files.add(
        http.MultipartFile.fromBytes(
          'photo',
          bytes,
          filename: file.name.isNotEmpty ? file.name : 'upload.jpg',
          contentType: _imageMediaType(file),
        ),
      );

      final streamedResponse = await _client
          .send(request)
          .timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 401 && retryOn401) {
        final refreshed = await _tryRefreshToken();
        if (refreshed) {
          return await uploadPhoto(file, forFeed: forFeed, retryOn401: false);
        }
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final dynamic body = jsonDecode(response.body);
        final url = body['data']?['url']?.toString() ?? body['url']?.toString();
        if (url != null) {
          return ApiResponse(isSuccess: true, data: url);
        }
      }
      try {
        final dynamic body = jsonDecode(response.body);
        final error = body is Map<String, dynamic> ? body['error'] : null;
        return ApiResponse(
          isSuccess: false,
          errorCode: error is Map ? error['code']?.toString() : null,
          errorMessage: error is Map
              ? error['message']?.toString()
              : 'Upload failed (${response.statusCode})',
        );
      } catch (_) {
        return ApiResponse(
          isSuccess: false,
          errorMessage: 'Upload failed (${response.statusCode})',
        );
      }
    } catch (e) {
      return ApiResponse(isSuccess: false, errorMessage: e.toString());
    }
  }

  Future<ApiResponse<ChatMediaUpload>> uploadChatMedia(
    XFile file, {
    Duration? duration,
    bool retryOn401 = true,
  }) async {
    if (!_hasDiscoveredHost) await discoverActiveHost();
    try {
      final bytes = await file.readAsBytes();
      if (bytes.length > 50 * 1024 * 1024) {
        return ApiResponse(
          isSuccess: false,
          errorCode: 'FILE_TOO_LARGE',
          errorMessage: 'Chat media must be 50 MB or smaller.',
        );
      }

      final uri = Uri.parse('${ApiConfig.baseUrl}/media/chat-upload');
      final request = http.MultipartRequest('POST', uri)
        ..headers['Accept'] = 'application/json';
      if (_accessToken != null) {
        request.headers['Authorization'] = 'Bearer $_accessToken';
      }
      if (duration != null) {
        request.fields['durationSeconds'] =
            ((duration.inMilliseconds / 1000).ceil()).toString();
      }
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: file.name.isNotEmpty ? file.name : 'chat-media',
          contentType: _chatMediaType(file),
        ),
      );

      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode == 401 && retryOn401) {
        final refreshed = await _tryRefreshToken();
        if (refreshed) {
          return await uploadChatMedia(
            file,
            duration: duration,
            retryOn401: false,
          );
        }
      }
      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = decoded['data'] ?? decoded;
        return ApiResponse(
          isSuccess: true,
          data: ChatMediaUpload(
            url: data['url']?.toString() ?? '',
            kind: data['kind']?.toString() ?? 'file',
            mimeType: data['mimetype']?.toString() ?? '',
            sizeBytes: (data['size'] as num?)?.toInt() ?? bytes.length,
            durationSeconds: (data['durationSeconds'] as num?)?.toInt(),
          ),
        );
      }

      final error = decoded is Map<String, dynamic> ? decoded['error'] : null;
      return ApiResponse(
        isSuccess: false,
        errorCode: error is Map ? error['code']?.toString() : 'UPLOAD_FAILED',
        errorMessage: error is Map
            ? error['message']?.toString()
            : 'Upload failed (${response.statusCode})',
      );
    } catch (e) {
      return ApiResponse(isSuccess: false, errorMessage: 'Upload failed: $e');
    }
  }

  Future<ApiResponse<dynamic>> uploadStoryMedia(
    XFile file, {
    Duration? duration,
    String caption = '',
    String? musicTrackId,
    int musicStartMs = 0,
    int? musicDurationMs,
    int musicVolume = 100,
    bool originalAudioEnabled = true,
    int originalAudioVolume = 100,
    String visibility = 'everyone',
    List<String> allowedViewerIds = const [],
    bool retryOn401 = true,
  }) async {
    if (!_hasDiscoveredHost) await discoverActiveHost();

    if (!['everyone', 'matches', 'selected'].contains(visibility)) {
      return ApiResponse(
        isSuccess: false,
        errorCode: 'INVALID_VISIBILITY',
        errorMessage: 'Invalid story visibility.',
      );
    }

    if (visibility == 'selected' && allowedViewerIds.isEmpty) {
      return ApiResponse(
        isSuccess: false,
        errorCode: 'VIEWERS_REQUIRED',
        errorMessage: 'Select at least one viewer.',
      );
    }

    if (visibility != 'selected' && allowedViewerIds.isNotEmpty) {
      return ApiResponse(
        isSuccess: false,
        errorCode: 'INVALID_VIEWERS',
        errorMessage: 'Viewer selection is only valid for selected visibility.',
      );
    }

    try {
      final bytes = await file.readAsBytes();

      if (bytes.length > 50 * 1024 * 1024) {
        return ApiResponse(
          isSuccess: false,
          errorCode: 'FILE_TOO_LARGE',
          errorMessage: 'Story media must be 50 MB or smaller.',
        );
      }

      if (duration != null && duration.inMilliseconds > 40000) {
        return ApiResponse(
          isSuccess: false,
          errorCode: 'STORY_TOO_LONG',
          errorMessage: 'Story videos cannot exceed 40 seconds.',
        );
      }

      final uri = Uri.parse('${ApiConfig.baseUrl}/stories/upload');
      final request = http.MultipartRequest('POST', uri)
        ..headers['Accept'] = 'application/json';

      if (_accessToken != null) {
        request.headers['Authorization'] = 'Bearer $_accessToken';
      }

      request.fields['caption'] = caption;
      request.fields['visibility'] = visibility;

      if (allowedViewerIds.isNotEmpty) {
        request.fields['allowedViewerIds'] = jsonEncode(allowedViewerIds);
      }

      if (duration != null) {
        request.fields['durationSeconds'] =
            ((duration.inMilliseconds / 1000).ceil()).toString();
      }
      if (musicTrackId != null) {
        request.fields['musicTrackId'] = musicTrackId;
        request.fields['musicStartMs'] = musicStartMs.toString();
        if (musicDurationMs != null) {
          request.fields['musicDurationMs'] = musicDurationMs.toString();
        }
        request.fields['musicVolume'] = musicVolume.toString();
      }
      request.fields['originalAudioEnabled'] = originalAudioEnabled.toString();
      request.fields['originalAudioVolume'] = originalAudioVolume.toString();

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: file.name.isNotEmpty ? file.name : 'story-media',
          contentType: _chatMediaType(file),
        ),
      );

      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);

      if (response.statusCode == 401 && retryOn401) {
        final refreshed = await _tryRefreshToken();
        if (refreshed) {
          return await uploadStoryMedia(
            file,
            duration: duration,
            caption: caption,
            musicTrackId: musicTrackId,
            musicStartMs: musicStartMs,
            musicDurationMs: musicDurationMs,
            musicVolume: musicVolume,
            originalAudioEnabled: originalAudioEnabled,
            originalAudioVolume: originalAudioVolume,
            visibility: visibility,
            allowedViewerIds: allowedViewerIds,
            retryOn401: false,
          );
        }
      }

      final dynamic decoded = jsonDecode(response.body);
      final audioData = decoded is Map ? (decoded['data'] ?? decoded) : null;
      if (audioData is Map) {
      }


      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ApiResponse(
          isSuccess: true,
          data: decoded is Map ? (decoded['data'] ?? decoded) : decoded,
        );
      }

      final error = decoded is Map ? decoded['error'] : null;
      return ApiResponse(
        isSuccess: false,
        errorCode: error is Map ? error['code']?.toString() : 'UPLOAD_FAILED',
        errorMessage: error is Map
            ? error['message']?.toString()
            : 'Story upload failed (${response.statusCode})',
      );
    } catch (e) {
      return ApiResponse(
        isSuccess: false,
        errorMessage: 'Story upload failed: $e',
      );
    }
  }

  MediaType _imageMediaType(XFile file) {
    final declaredType = file.mimeType?.toLowerCase();

    const supportedTypes = {
      'image/jpeg': 'jpeg',
      'image/jpg': 'jpeg',
      'image/png': 'png',
      'image/webp': 'webp',
      'image/gif': 'gif',
      'image/tiff': 'tiff',
      'image/tif': 'tiff',
      'image/x-tiff': 'tiff',
    };

    final declaredSubtype = supportedTypes[declaredType];

    if (declaredSubtype != null) {
      return MediaType('image', declaredSubtype);
    }

    final name = (file.name.isNotEmpty ? file.name : file.path).toLowerCase();

    if (name.endsWith('.png')) return MediaType('image', 'png');
    if (name.endsWith('.webp')) return MediaType('image', 'webp');
    if (name.endsWith('.gif')) return MediaType('image', 'gif');
    if (name.endsWith('.tif') || name.endsWith('.tiff')) {
      return MediaType('image', 'tiff');
    }

    return MediaType('image', 'jpeg');
  }

  MediaType _chatMediaType(XFile file) {
    final declared = file.mimeType?.toLowerCase();
    if (declared != null &&
        (declared.startsWith('image/') ||
            declared.startsWith('audio/') ||
            declared.startsWith('video/'))) {
      return MediaType.parse(declared);
    }

    final name = (file.name.isNotEmpty ? file.name : file.path).toLowerCase();
    if (name.endsWith('.png')) return MediaType('image', 'png');
    if (name.endsWith('.webp')) return MediaType('image', 'webp');
    if (name.endsWith('.gif')) return MediaType('image', 'gif');
    if (name.endsWith('.mp4') || name.endsWith('.m4v')) {
      return MediaType('video', 'mp4');
    }
    if (name.endsWith('.mov')) return MediaType('video', 'quicktime');
    if (name.endsWith('.mp3')) return MediaType('audio', 'mpeg');
    if (name.endsWith('.wav')) return MediaType('audio', 'wav');
    if (name.endsWith('.ogg')) return MediaType('audio', 'ogg');
    if (name.endsWith('.m4a') || name.endsWith('.aac')) {
      return MediaType('audio', 'mp4');
    }
    return MediaType('image', 'jpeg');
  }

  ApiResponse<dynamic> _parseResponse(http.Response response) {
    try {
      final dynamic body = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ApiResponse(isSuccess: true, data: body['data'] ?? body);
      } else {
        final errorObj = body is Map<String, dynamic> ? body['error'] : null;
        return ApiResponse(
          isSuccess: false,
          errorCode: errorObj?['code']?.toString() ?? 'API_ERROR',
          errorMessage:
              errorObj?['message']?.toString() ??
              'Request failed (${response.statusCode})',
        );
      }
    } catch (_) {
      return ApiResponse(
        isSuccess: response.statusCode >= 200 && response.statusCode < 300,
        errorMessage: 'Response status ${response.statusCode}',
      );
    }
  }
}



