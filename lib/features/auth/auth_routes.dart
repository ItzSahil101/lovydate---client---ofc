import 'package:flutter/material.dart';
import '../../core/navigation/app_route_names.dart';
import '../blind_date/presentation/screens/blind_date_screen.dart';
import '../chat/models/chat_conversation.dart';
import '../chat/presentation/screens/chat_conversation_screen.dart';
import '../stories/data/stories_repository.dart';
import '../stories/models/story.dart';
import '../stories/presentation/screens/story_viewer_screen.dart';

import '../main/presentation/screens/main_navigation_screen.dart';
import '../onboarding/presentation/screens/location_permission_screen.dart';
import '../onboarding/presentation/screens/onboarding_screen.dart';
import '../onboarding/presentation/screens/profile_onboarding_screen.dart';

import 'presentation/screens/consent_screen.dart';
import 'presentation/screens/email_auth_screen.dart';
import 'presentation/screens/email_otp_screen.dart';
import 'presentation/screens/forgot_password_screen.dart';
import 'presentation/screens/splash_screen.dart';
import 'presentation/screens/welcome_screen.dart';

class AuthRoutes {
  static const String splash = '/';
  static const String consent = '/consent';
  static const String welcome = '/welcome';
  static const String emailAuth = '/email-auth';
  static const String emailOtp = '/email-otp';
  static const String forgotPassword = '/forgot-password';
  static const String onboarding = '/onboarding';
  static const String profileOnboarding = '/profile-onboarding';
  static const String locationPermission = '/location-permission';
  static const String main = '/main';
  static const String discover = '/discover';
  static const String matches = '/matches';
  static const String feed = '/feed';
  static const String profile = '/profile';

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case splash:
        return _smoothRoute(const SplashScreen(), settings);

      case consent:
        return _smoothRoute(const ConsentScreen(), settings);

      case welcome:
        return _smoothRoute(const WelcomeScreen(), settings);

      case emailAuth:
        return _smoothRoute(const EmailAuthScreen(), settings);

      case emailOtp:
        String email = 'user@example.com';
        String? password;

        if (settings.arguments is String) {
          email = settings.arguments as String;
        } else if (settings.arguments is Map<String, dynamic>) {
          final map = settings.arguments as Map<String, dynamic>;
          email = map['email']?.toString() ?? 'user@example.com';
          password = map['password']?.toString();
        }

        return _smoothRoute(
          EmailOtpScreen(email: email, password: password),
          settings,
        );

      case forgotPassword:
        return _smoothRoute(const ForgotPasswordScreen(), settings);

      case onboarding:
        return _smoothRoute(const OnboardingScreen(), settings);

      case profileOnboarding:
        return _smoothRoute(const ProfileOnboardingScreen(), settings);

      case locationPermission:
        return _smoothRoute(const LocationPermissionScreen(), settings);

      case main:
      case discover:
        final initialIndex = settings.arguments is int
            ? settings.arguments as int
            : 0;

        return _smoothRoute(
          MainNavigationScreen(initialIndex: initialIndex),
          settings,
        );

      case matches:
        return _smoothRoute(
          const MainNavigationScreen(initialIndex: 1),
          settings,
        );

      case feed:
        return _smoothRoute(
          const MainNavigationScreen(initialIndex: 3),
          settings,
        );

      case profile:
        return _smoothRoute(
          const MainNavigationScreen(initialIndex: 4),
          settings,
        );
      case AppRouteNames.blindDate:
        return _smoothRoute(const BlindDateScreen(), settings);
      case AppRouteNames.chatConversation:
        return _smoothRoute(
          ChatConversationScreen(
            conversation: settings.arguments as ChatConversation,
          ),
          settings,
        );

      case AppRouteNames.storyViewer:
        final args = settings.arguments as Map<String, dynamic>;
        return _smoothRoute(
          StoryViewerScreen(
            storyUsers: args['storyUsers'] as List<StoryUser>,
            initialUserIndex: args['initialUserIndex'] as int,
            currentUserId: args['currentUserId'] as String,
            repository: args['repository'] as StoriesRepository?,
          ),
          settings,
        );

      default:
        return _smoothRoute(const WelcomeScreen(), settings);
    }
  }

  static PageRouteBuilder _smoothRoute(Widget page, RouteSettings settings) {
    return PageRouteBuilder(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );

        return FadeTransition(opacity: curved, child: child);
      },
      transitionDuration: const Duration(milliseconds: 200),
    );
  }
}
