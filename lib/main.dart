import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

import 'core/network/api_client.dart';
import 'core/widgets/connection_gate.dart';
import 'core/widgets/update_gate.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_routes.dart';
import 'features/feed/data/feed_repository.dart';
import 'features/chat/models/chat_conversation.dart';
import 'features/chat/presentation/screens/chat_conversation_screen.dart';
import 'features/feed/models/feed_post.dart';
import 'features/world/presentation/screens/world_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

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
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    await NotificationService.instance.initialize(
      onNotificationClick: _handleNotificationClick,
    );
  } catch (e) {
    debugPrint('Firebase/Notification init notice: $e');
  }

  await ApiClient().init();

  if (ApiClient().isAuthenticated) {
    FeedRepository.preloadFeed().catchError((e) {
      debugPrint('Feed preload notice: $e');
      return <FeedPost>[];
    });
  }

  await NotificationService.instance.syncAfterLogin();

  runApp(const LovyDateApp());
}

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

  if (type == 'world_message') {
    navigator.pushNamedAndRemoveUntil(
      AuthRoutes.main,
      (route) => false,
      arguments: 2,
    );
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const WorldScreen()),
    );
    return;
  }
  if (type == 'chat' || type == 'message' || destinationType == 'chat') {
    if (conversationId != null && conversationId.isNotEmpty) {
      navigator.pushNamedAndRemoveUntil(
        AuthRoutes.main,
        (route) => false,
        arguments: 2,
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
      arguments: 2,
    );
    return;
  }

  if (type == 'match' || destinationType == 'matches') {
    if (conversationId != null && conversationId.isNotEmpty) {
      navigator.pushNamedAndRemoveUntil(
        AuthRoutes.main,
        (route) => false,
        arguments: 1,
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
      arguments: 1,
    );
    return;
  }

  if (type == 'feed' || type == 'comment' || destinationType == 'feed') {
    navigator.pushNamedAndRemoveUntil(
      AuthRoutes.main,
      (route) => false,
      arguments: 3,
    );
    return;
  }

  if (type == 'profile' || destinationType == 'profile') {
    navigator.pushNamedAndRemoveUntil(
      AuthRoutes.main,
      (route) => false,
      arguments: 4,
    );
    return;
  }

  navigator.pushNamedAndRemoveUntil(
    AuthRoutes.main,
    (route) => false,
    arguments: (type == 'like' || destinationType == 'matches') ? 1 : 0,
  );
}

class LovyDateApp extends StatelessWidget {
  const LovyDateApp({super.key});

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
      builder: (context, child) => UpdateGate(
        navigatorKey: navigatorKey,
        child: ConnectionGate(
          connection: ApiClient().connection,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}
