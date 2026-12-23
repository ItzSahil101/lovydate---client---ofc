import 'dart:convert';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../network/api_client.dart';
import 'app_events.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Background handler – top-level, @pragma('vm:entry-point') required.
// Runs in its own isolate; must not call any Flutter UI code.
// This is what fires when a DATA-ONLY FCM message arrives while the app is
// killed or in the background – the OS will not auto-display it, so we must
// show a local notification ourselves.
// ─────────────────────────────────────────────────────────────────────────────
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Android/iOS display notification-payload messages automatically while the
  // app is backgrounded. Rendering one locally here would show it twice.
  if (message.notification != null) return;

  await Firebase.initializeApp();

  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );

  final title =
      message.notification?.title ?? message.data['title']?.toString() ?? '';
  final body =
      message.notification?.body ?? message.data['body']?.toString() ?? '';

  if (title.isEmpty && body.isEmpty) return;

  await plugin.show(
    id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    title: title,
    body: body,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        NotificationService.channelId,
        NotificationService.channelName,
        channelDescription: NotificationService.channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
        playSound: true,
        enableVibration: true,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    ),
    payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
  );
}

// Top-level callback for background local-notification taps (required by
// flutter_local_notifications ≥ 9 when the app is not in the foreground).
@pragma('vm:entry-point')
void _onBackgroundLocalNotificationResponse(NotificationResponse response) {
  // Navigation is handled via FCM's onMessageOpenedApp / getInitialMessage.
  debugPrint('Background local notification tapped: ${response.payload}');
}

// ─────────────────────────────────────────────────────────────────────────────

class NotificationService {
  NotificationService._internal();
  static final NotificationService instance = NotificationService._internal();

  FirebaseMessaging? _fcm;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const String channelId = 'lovydate_notifications';
  static const String channelName = 'LovyDate Notifications';
  static const String channelDescription =
      'Notifications for new matches, messages, and social updates.';

  String? _fcmToken;
  String? get fcmToken => _fcmToken;
  String? _activeConversationId;

  bool isActiveConversation(String? conversationId) {
    return conversationId != null &&
        conversationId.isNotEmpty &&
        _activeConversationId == conversationId;
  }

  void setActiveConversation(String conversationId) {
    _activeConversationId = conversationId;
  }

  void clearActiveConversation(String conversationId) {
    if (_activeConversationId == conversationId) {
      _activeConversationId = null;
    }
  }

  Function(Map<String, dynamic> payload)? _onNotificationClick;

  FirebaseMessaging? _messagingIfAvailable() {
    if (_fcm != null) return _fcm;
    try {
      if (Firebase.apps.isEmpty) return null;
      _fcm = FirebaseMessaging.instance;
      return _fcm;
    } catch (e) {
      debugPrint('Firebase Messaging unavailable: $e');
      return null;
    }
  }

  Future<void> initialize({
    Function(Map<String, dynamic> payload)? onNotificationClick,
  }) async {
    _onNotificationClick = onNotificationClick;

    try {
      final fcm = _messagingIfAvailable();
      if (fcm == null) return;

      // ── 1. Register background handler (must be first) ─────────────────
      FirebaseMessaging.onBackgroundMessage(
        _firebaseMessagingBackgroundHandler,
      );

      // ── 2. Request permission ──────────────────────────────────────────
      final settings = await fcm.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      debugPrint('Notification auth: ${settings.authorizationStatus}');

      // ── 3. iOS foreground presentation ────────────────────────────────
      // Foreground messages are rendered by showLocalNotification below.
      // Keep the OS presentation disabled so iOS does not render a second one.
      if (!kIsWeb && Platform.isIOS) {
        await fcm.setForegroundNotificationPresentationOptions(
          alert: false,
          badge: false,
          sound: false,
        );
      }

      // ── 4. Initialise local-notifications ─────────────────────────────
      await _localNotifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) {
            try {
              final data = jsonDecode(payload) as Map<String, dynamic>;
              _onNotificationClick?.call(data);
            } catch (_) {}
          }
        },
        onDidReceiveBackgroundNotificationResponse:
            _onBackgroundLocalNotificationResponse,
      );

      // ── 5. Create Android high-priority channel ────────────────────────
      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              channelId,
              channelName,
              description: channelDescription,
              importance: Importance.max,
              playSound: true,
              enableVibration: true,
            ),
          );

      // ── 6. Get & sync FCM token ────────────────────────────────────────
      _fcmToken = await fcm.getToken();
      if (_fcmToken != null) {
        debugPrint('FCM token obtained');
        await syncDeviceToken(_fcmToken!);
      }
      fcm.onTokenRefresh.listen((newToken) async {
        _fcmToken = newToken;
        await syncDeviceToken(newToken);
      });

      // Register hook so every future login (setTokens) re-syncs the token.
      ApiClient().registerOnTokensSet(() => syncAfterLogin());

      // ── 7. Foreground messages ─────────────────────────────────────────
      // FCM does NOT auto-display notifications while the app is in the
      // foreground – we must call showLocalNotification ourselves.
      FirebaseMessaging.onMessage.listen((RemoteMessage msg) async {
        debugPrint('FCM foreground: ${msg.notification?.title}');
        final eventType = msg.data['type']?.toString();
        final isChatMessage = eventType == 'chat' || eventType == 'message';
        if (eventType == 'match') {
          AppEvents.matchCreated();
        } else if (isChatMessage) {
          AppEvents.emit(AppEvent.conversationsChanged);
        }

        if (isChatMessage &&
            isActiveConversation(msg.data['conversationId']?.toString())) {
          return;
        }

        if (isChatMessage) {
          await Future<void>.delayed(const Duration(milliseconds: 1200));
          if (isActiveConversation(msg.data['conversationId']?.toString())) {
            return;
          }
        }

        final title =
            msg.notification?.title ?? msg.data['title']?.toString() ?? '';
        final body =
            msg.notification?.body ?? msg.data['body']?.toString() ?? '';
        if (title.isNotEmpty || body.isNotEmpty) {
          showLocalNotification(title: title, body: body, payload: msg.data);
        }
      });

      // ── 8. Background tap (app was in background, not terminated) ─────
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage msg) {
        debugPrint('FCM background tap: ${msg.data}');
        _onNotificationClick?.call(msg.data);
      });

      // ── 9. Terminated tap (notification cold-started the app) ─────────
      final initial = await fcm.getInitialMessage();
      if (initial != null) {
        debugPrint('FCM terminated tap: ${initial.data}');
        // Delay so the widget tree is mounted before we try to navigate.
        Future.delayed(const Duration(milliseconds: 600), () {
          _onNotificationClick?.call(initial.data);
        });
      }
    } catch (e) {
      debugPrint('NotificationService init error: $e');
    }
  }

  // ── Public helpers ────────────────────────────────────────────────────────

  /// Re-sync the FCM token after login. Call this right after ApiClient.init()
  /// in main.dart and whenever the user signs in.
  Future<void> syncAfterLogin() async {
    try {
      final fcm = _messagingIfAvailable();
      if (fcm == null) return;
      final token = _fcmToken ?? await fcm.getToken();
      if (token != null) {
        _fcmToken = token;
        await syncDeviceToken(token);
      }
    } catch (e) {
      debugPrint('[FCM] Login token sync failed: $e');
    }
  }

  void setOnNotificationClick(Function(Map<String, dynamic> payload) handler) {
    _onNotificationClick = handler;
  }

  Future<void> syncDeviceToken(String token) async {
    try {
      final client = ApiClient();
      final accessToken = client.accessToken;
      if (accessToken == null || accessToken.isEmpty) {
        // Not logged in yet — syncAfterLogin() will retry after login.
        return;
      }
      final platform = kIsWeb
          ? 'web'
          : Platform.isAndroid
          ? 'android'
          : 'ios';
      await client.post(
        '/notifications/device-token',
        body: {'deviceToken': token, 'platform': platform},
      );
      debugPrint('FCM token synced to server');
    } catch (e) {
      debugPrint('[FCM] Device token registration failed: $e');
    }
  }

  Future<void> showLocalNotification({
    required String title,
    required String body,
    Map<String, dynamic>? payload,
  }) async {
    if (title.isEmpty && body.isEmpty) return;
    try {
      await _localNotifications.show(
        id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            playSound: true,
            enableVibration: true,
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: payload != null ? jsonEncode(payload) : null,
      );
    } catch (e) {
      debugPrint('Failed to show local notification: $e');
    }
  }
}
