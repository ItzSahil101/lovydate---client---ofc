import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'core/network/api_client.dart';
import 'core/widgets/connection_gate.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_routes.dart';
import 'features/feed/data/feed_repository.dart';

import 'features/chat/models/chat_conversation.dart';
import 'features/chat/presentation/screens/chat_conversation_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep system controls legible and give SafeArea a consistent light surface
  // on gesture-navigation and legacy three-button Android devices.
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
    ),
  );

  try {
    await Firebase.initializeApp();
    await NotificationService.instance.initialize(
      onNotificationClick: _handleNotificationClick,
    );
  } catch (e) {
    debugPrint('Firebase/Notification init notice: $e');
  }

  // Init ApiClient AFTER notification service so the access-token is loaded
  // from shared prefs before we attempt to sync the FCM token.
  await ApiClient().init();

  // Preload feed before app launch with 5-minute TTL if user is already logged in
  if (ApiClient().isAuthenticated) {
    FeedRepository.preloadFeed().catchError((e) {
      debugPrint('Feed preload notice: $e');
      return <dynamic>[];
    });
  }

  // If a token was obtained before the access-token was ready, sync it now.
  await NotificationService.instance.syncAfterLogin();

  runApp(const LovyDateApp());
}

/// Global notification-click handler.
/// Navigates directly to the relevant screen based on the payload.
void _handleNotificationClick(Map<String, dynamic> payload) {
  debugPrint('Notification tapped with payload: $payload');
  final navigator = LovyDateApp.navigatorKey.currentState;
  if (navigator == null) return;

  final type = payload['type']?.toString().toLowerCase() ?? '';
  final destinationType =
      payload['destinationType']?.toString().toLowerCase() ?? '';
  final conversationId =
      payload['conversationId']?.toString() ?? payload['entityId']?.toString();
  final senderId =
      payload['senderId']?.toString() ?? payload['partnerId']?.toString() ?? '';
  final partnerName = payload['partnerName']?.toString() ?? 'Match';
  final partnerPhotoUrl = payload['partnerPhotoUrl']?.toString() ?? '';

  // 1. Direct message / Chat notification
  if (type == 'chat' || type == 'message' || destinationType == 'chat') {
    if (conversationId != null && conversationId.isNotEmpty) {
      navigator.pushNamedAndRemoveUntil(
        AuthRoutes.main,
        (route) => false,
        arguments: 2, // Chat tab
      );
      navigator.push(
        MaterialPageRoute(
          builder: (_) => ChatConversationScreen(
            conversation: ChatConversation(
              id: conversationId,
              partnerUserId: senderId,
              partnerName: partnerName,
              partnerPhotoUrl: partnerPhotoUrl,
            ),
          ),
        ),
      );
      return;
    }

    navigator.pushNamedAndRemoveUntil(
      AuthRoutes.main,
      (route) => false,
      arguments: 2, // Chat tab
    );
    return;
  }

  // 2. New Match notification
  if (type == 'match' || destinationType == 'matches') {
    if (conversationId != null && conversationId.isNotEmpty) {
      navigator.pushNamedAndRemoveUntil(
        AuthRoutes.main,
        (route) => false,
        arguments: 1, // Matches tab
      );
      navigator.push(
        MaterialPageRoute(
          builder: (_) => ChatConversationScreen(
            conversation: ChatConversation(
              id: conversationId,
              partnerUserId: senderId,
              partnerName: partnerName,
              partnerPhotoUrl: partnerPhotoUrl,
            ),
          ),
        ),
      );
      return;
    }

    navigator.pushNamedAndRemoveUntil(
      AuthRoutes.main,
      (route) => false,
      arguments: 1, // Matches tab
    );
    return;
  }

  // 3. Community Feed notification
  if (type == 'feed' || type == 'comment' || destinationType == 'feed') {
    navigator.pushNamedAndRemoveUntil(
      AuthRoutes.main,
      (route) => false,
      arguments: 3, // Feed tab
    );
    return;
  }

  // 4. Profile notification
  if (type == 'profile' || destinationType == 'profile') {
    navigator.pushNamedAndRemoveUntil(
      AuthRoutes.main,
      (route) => false,
      arguments: 4, // Profile tab
    );
    return;
  }

  // 5. Default / Discovery / Likes
  navigator.pushNamedAndRemoveUntil(
    AuthRoutes.main,
    (route) => false,
    arguments: (type == 'like' || destinationType == 'matches') ? 1 : 0,
  );
}

class LovyDateApp extends StatelessWidget {
  const LovyDateApp({super.key});

  /// A global navigator key so notification taps can trigger navigation
  /// even when the app is cold-started by a notification.
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LovyDate',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      navigatorKey: navigatorKey,
      initialRoute: AuthRoutes.splash,
      onGenerateRoute: AuthRoutes.onGenerateRoute,
      builder: (context, child) => ConnectionGate(
        connection: ApiClient().connection,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
