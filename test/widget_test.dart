import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lovydate/core/network/api_client.dart';
import 'package:lovydate/core/widgets/lovy_google_button.dart';
import 'package:lovydate/core/widgets/lovy_outlined_button.dart';
import 'package:lovydate/core/widgets/lovy_primary_button.dart';
import 'package:lovydate/features/auth/auth_routes.dart';
import 'package:lovydate/features/auth/data/auth_repository.dart';
import 'package:lovydate/features/auth/presentation/screens/email_auth_screen.dart';
import 'package:lovydate/features/auth/presentation/screens/email_otp_screen.dart';
import 'package:lovydate/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:lovydate/features/auth/presentation/screens/splash_screen.dart';
import 'package:lovydate/features/auth/presentation/screens/welcome_screen.dart';
import 'package:lovydate/features/auth/presentation/widgets/heart_clipper.dart';
import 'package:lovydate/features/discover/data/discovery_repository.dart';
import 'package:lovydate/features/discover/models/discovery_candidate.dart';
import 'package:lovydate/features/discover/models/discovery_filters.dart';
import 'package:lovydate/features/discover/presentation/screens/discover_screen.dart';
import 'package:lovydate/features/feed/data/feed_repository.dart';
import 'package:lovydate/features/feed/models/feed_post.dart';
import 'package:lovydate/features/feed/models/post_comment.dart';
import 'package:lovydate/features/feed/presentation/screens/feed_screen.dart';
import 'package:lovydate/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:lovydate/features/onboarding/presentation/screens/profile_onboarding_screen.dart';
import 'package:lovydate/features/onboarding/data/onboarding_repository.dart';
import 'package:lovydate/features/onboarding/models/profile_draft.dart';
import 'package:lovydate/features/profile/data/profile_repository.dart';
import 'package:lovydate/features/profile/models/user_profile.dart';
import 'package:lovydate/features/profile/presentation/screens/profile_screen.dart';
import 'package:lovydate/features/matches/data/matches_repository.dart';
import 'package:lovydate/features/matches/models/match_candidate.dart';
import 'package:lovydate/features/matches/presentation/screens/matches_screen.dart';
import 'package:lovydate/features/main/presentation/screens/main_navigation_screen.dart';
import 'package:lovydate/features/chat/data/chat_repository.dart';
import 'package:lovydate/features/chat/models/chat_conversation.dart';
import 'package:lovydate/features/chat/models/chat_message.dart';
import 'package:lovydate/features/chat/presentation/screens/chat_list_screen.dart';
import 'package:lovydate/features/notifications/data/notification_repository.dart';
import 'package:lovydate/features/notifications/models/notification_item.dart';
import 'package:lovydate/features/notifications/presentation/screens/notifications_screen.dart';

class TestNotificationRepository implements NotificationRepository {
  List<NotificationItem> items = [
    const NotificationItem(
      id: 'notif_1',
      recipientId: 'my_id',
      senderId: 'usr_ananya',
      senderName: 'Ananya',
      senderAvatar: '',
      type: 'mention',
      message: 'Ananya mentioned you in a post',
      timeAgo: '5m ago',
      isRead: false,
    ),
    const NotificationItem(
      id: 'notif_2',
      recipientId: 'my_id',
      senderId: 'usr_rohit',
      senderName: 'Rohit',
      senderAvatar: '',
      type: 'like',
      message: 'Rohit liked your post',
      timeAgo: '1h ago',
      isRead: true,
    ),
  ];

  @override
  Future<List<NotificationItem>> fetchNotifications() async => items;

  @override
  Future<int> fetchUnreadCount() async => items.where((n) => !n.isRead).length;

  @override
  Future<bool> markAsRead(String notificationId) async {
    items = items
        .map((n) => n.id == notificationId ? n.copyWith(isRead: true) : n)
        .toList();
    return true;
  }

  @override
  Future<bool> markAllAsRead() async {
    items = items.map((n) => n.copyWith(isRead: true)).toList();
    return true;
  }
}

class TestAuthRepository implements AuthRepository {
  @override
  Future<AuthResult> signInWithGoogle() async {
    return const AuthResult(
      isNewUser: false,
      user: AuthUser(
        id: 'test_123',
        email: 'test@gmail.com',
        name: 'Alex Rivera',
      ),
    );
  }

  @override
  Future<EmailAuthResponse> authenticateEmail({
    required String email,
    required String password,
  }) async {
    return const EmailAuthResponse(
      requiresOtp: true,
      isNewUser: true,
      otpCode: '123456',
    );
  }

  @override
  Future<String?> sendEmailOtp(String email) async {
    return '123456';
  }

  @override
  Future<AuthResult> verifyEmailOtp({
    required String email,
    required String otp,
    String? password,
  }) async {
    return AuthResult(
      isNewUser: true,
      user: AuthUser(id: 'usr_test', email: email),
    );
  }

  @override
  Future<String?> resendEmailOtp(String email) async {
    return '123456';
  }

  @override
  Future<String?> requestPasswordReset(String email) async {
    return '123456';
  }

  @override
  Future<AuthResult> resetPasswordAndLogin({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    return AuthResult(
      isNewUser: false,
      user: AuthUser(id: 'usr_reset', email: email),
    );
  }
}

class RejectedOnboardingRepository extends OnboardingRepository {
  bool sessionCleared = false;

  @override
  Future<OnboardingSaveResult> saveBasicInfo(ProfileDraft draft) async {
    return const OnboardingSaveResult(
      isSuccess: false,
      errorCode: 'SESSION_INVALID',
    );
  }

  @override
  Future<void> clearSession() async {
    sessionCleared = true;
  }
}

class TestDiscoveryRepository extends DiscoveryRepository {
  final List<DiscoveryCandidate> _mockList;
  final List<String> likedCandidateIds = [];
  final List<String> passedCandidateIds = [];
  TestDiscoveryRepository([this._mockList = const []]);

  @override
  Future<List<DiscoveryCandidate>> fetchFeed({
    DiscoveryFilters? filters,
  }) async {
    return _mockList;
  }

  @override
  Future<LikeResult> sendLike(String candidateId) async {
    likedCandidateIds.add(candidateId);
    return const LikeResult(isSuccess: true);
  }

  @override
  Future<ApiResponse<dynamic>> sendPass(String candidateId) async {
    passedCandidateIds.add(candidateId);
    return ApiResponse(isSuccess: true);
  }
}

class TestProfileRepository extends ProfileRepository {
  final UserProfile? _mockProfile;
  TestProfileRepository([this._mockProfile]);

  @override
  Future<UserProfile?> fetchMyProfile() async {
    return _mockProfile ??
        const UserProfile(
          id: 'usr_sameer',
          displayName: 'Sameer',
          age: 24,
          dateOfBirth: '2002-04-15',
          gender: 'Male',
          city: 'Mumbai',
          bio:
              'Love travelling, good coffee and deep conversations. Looking for someone who’s kind, honest and adventurous.',
          photos: [],
          interests: [
            'Travel',
            'Music',
            'Photography',
            'Hiking',
            'Reading',
            'Coffee',
            'Movies',
          ],
          likesCount: 128,
          matchesCount: 23,
          conversationsCount: 14,
          occupation: 'Software Engineer',
          heightCm: 178,
          smoking: 'Non-smoker',
          drinking: 'Socially',
          pets: 'Dog lover',
          completionPercentage: 70,
        );
  }

  @override
  Future<UserProfile?> getCachedProfile() async {
    return fetchMyProfile();
  }

  @override
  Future<bool> updateMyProfile(Map<String, dynamic> patch) async {
    return true;
  }

  @override
  Future<UserProfile?> fetchUserProfile(String userId) async {
    return fetchMyProfile();
  }
}

class TestFeedRepository extends FeedRepository {
  final List<FeedPost> _posts;
  TestFeedRepository([this._posts = const []]);

  @override
  Future<List<FeedPost>> fetchFeed() async {
    if (_posts.isNotEmpty) return _posts;
    return const [
      FeedPost(
        id: 'post_1',
        userId: 'usr_1',
        authorName: 'Sameer',
        authorAvatar:
            'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=800',
        locationName: 'Mumbai, India',
        timeAgo: '2h ago',
        content:
            'Sunsets, good music and even better company.\n#WeekendVibes 🌅',
        photos: [
          'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=1200',
        ],
        likesCount: 128,
        commentsCount: 24,
        isLiked: false,
      ),
      FeedPost(
        id: 'post_2',
        userId: 'usr_2',
        authorName: 'Ananya',
        authorAvatar:
            'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=800',
        locationName: 'Pune, India',
        timeAgo: '4h ago',
        content: 'Little joys from today ✨',
        photos: [
          'https://images.unsplash.com/photo-1514432324607-a09d9b4aefdd?w=600',
          'https://images.unsplash.com/photo-1513694203232-719a280e022f?w=600',
          'https://images.unsplash.com/photo-1552053831-71594a27632d?w=600',
        ],
        likesCount: 96,
        commentsCount: 18,
        isLiked: false,
      ),
    ];
  }

  @override
  Future<bool> toggleLike(String postId) async {
    return true;
  }

  @override
  Future<FeedPost?> createPost({
    required String content,
    required List<String> photos,
    String? locationName,
  }) async {
    return FeedPost(
      id: 'post_new',
      userId: 'usr_me',
      authorName: 'Sameer',
      authorAvatar:
          'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=800',
      locationName: locationName ?? 'Mumbai, India',
      timeAgo: 'Just now',
      content: content,
      photos: photos,
      likesCount: 0,
      commentsCount: 0,
      isLiked: false,
    );
  }

  @override
  Future<bool> deletePost(String postId) async {
    return true;
  }

  @override
  Future<bool> reportPost(
    String postId, {
    String reason = 'Inappropriate content',
  }) async {
    return true;
  }

  @override
  Future<List<PostComment>> fetchComments(String postId) async {
    return const [
      PostComment(
        id: 'c_1',
        userId: 'u_1',
        authorName: 'Riya',
        authorAvatar: '',
        commentText: 'Awesome capture! 🔥',
        timeAgo: '1h ago',
      ),
    ];
  }

  @override
  Future<PostComment?> addComment(
    String postId,
    String text, {
    String? parentCommentId,
  }) async {
    return PostComment(
      id: 'c_new',
      userId: 'u_me',
      authorName: 'Sameer',
      authorAvatar: '',
      commentText: text,
      timeAgo: 'Just now',
      parentCommentId: parentCommentId,
    );
  }

  @override
  Future<bool> deleteComment(String postId, String commentId) async {
    return true;
  }
}

class TestMatchesRepository extends MatchesRepository {
  final MatchesSummary _summary;

  TestMatchesRepository([
    this._summary = const MatchesSummary(
      incomingLikes: [
        MatchCandidate(
          userId: 'u_1',
          displayName: 'Ananya',
          age: 24,
          city: 'Pune',
          countryCode: 'India',
        ),
      ],
      mutualMatches: [
        MatchCandidate(
          userId: 'u_2',
          displayName: 'Sameer',
          age: 24,
          city: 'Mumbai',
          countryCode: 'India',
          isOnline: true,
        ),
      ],
      outgoingLikes: [
        MatchCandidate(
          userId: 'u_3',
          displayName: 'Priya',
          age: 24,
          city: 'Mumbai',
          countryCode: 'India',
        ),
      ],
    ),
  ]);

  @override
  Future<MatchesSummary> fetchMatchesSummary() async {
    return _summary;
  }
}

class TestChatRepository extends ChatRepository {
  final List<ChatConversation> _conversations;
  final List<ChatMessage> _messages;

  TestChatRepository([
    this._conversations = const [
      ChatConversation(
        id: 'c_1',
        matchId: 'm_1',
        partnerUserId: 'usr_ananya',
        partnerName: 'Ananya',
        partnerAge: 24,
        partnerCity: 'Pune',
        partnerIsOnline: true,
        lastMessageContent: 'Hey! Loved your photography posts!',
        lastMessageCreatedAt: '2026-09-01T01:00:00Z',
        unreadCount: 2,
      ),
    ],
    this._messages = const [
      ChatMessage(
        id: 'msg_1',
        conversationId: 'c_1',
        senderId: 'usr_ananya',
        content: 'Hey! Loved your photography posts!',
        createdAt: '2026-09-01T01:00:00Z',
        isMe: false,
      ),
    ],
  ]);

  @override
  Future<List<ChatConversation>> fetchConversations() async {
    return _conversations;
  }

  @override
  Future<List<ChatMessage>> fetchMessages(
    String conversationId, {
    String currentUserId = '',
  }) async {
    return _messages;
  }

  @override
  Future<ChatMessage?> sendMessage(
    String conversationId,
    String content, {
    String? replyToMessageId,
    String currentUserId = '',
  }) async {
    return ChatMessage(
      id: 'msg_new',
      conversationId: conversationId,
      senderId: currentUserId,
      content: content,
      createdAt: '2026-09-01T01:05:00Z',
      isMe: true,
    );
  }

  @override
  Future<bool> markRead(String conversationId, String lastMessageId) async {
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('SplashScreen renders tagline and indicators', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: AuthRoutes.onGenerateRoute,
        home: const SplashScreen(),
      ),
    );

    expect(
      find.textContaining('Real people. Genuine connections.'),
      findsOneWidget,
    );
    expect(find.textContaining('Find your love story.'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpAndSettle();

    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  testWidgets('SplashScreen clears a session rejected by the backend', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final client = ApiClient();
    await client.setTokens(
      accessToken: 'stored-access-token',
      refreshToken: 'stored-refresh-token',
    );

    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: AuthRoutes.onGenerateRoute,
        home: SplashScreen(
          apiClient: client,
          delay: Duration.zero,
          onboardingLoader: (_) async => ApiResponse(
            isSuccess: false,
            errorCode: 'SESSION_INVALID',
            errorMessage: 'Your session is no longer valid.',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(client.accessToken, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('access_token'), isNull);
    expect(prefs.getString('refresh_token'), isNull);
  });

  testWidgets('SplashScreen keeps credentials after a server failure', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final client = ApiClient();
    await client.setTokens(
      accessToken: 'stored-access-token',
      refreshToken: 'stored-refresh-token',
    );

    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: AuthRoutes.onGenerateRoute,
        home: SplashScreen(
          apiClient: client,
          delay: Duration.zero,
          onboardingLoader: (_) async => ApiResponse(
            isSuccess: false,
            errorCode: 'INTERNAL_ERROR',
            errorMessage: 'Request failed (500)',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(
      find.text('Unable to connect right now. Your session is saved.'),
      findsOneWidget,
    );
    expect(client.accessToken, 'stored-access-token');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('access_token'), 'stored-access-token');
    expect(prefs.getString('refresh_token'), 'stored-refresh-token');
  });

  testWidgets('WelcomeScreen renders mascot slide and swipes to auth slide', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: WelcomeScreen(authRepository: TestAuthRepository())),
    );

    expect(
      find.textContaining('Real people. Genuine connections.'),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pumpAndSettle();

    expect(find.byType(LovyGoogleButton), findsOneWidget);
    expect(find.byType(LovyOutlinedButton), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with Email'), findsOneWidget);
    expect(find.text('Welcome to'), findsOneWidget);
    expect(find.textContaining('Where meaningful connections'), findsOneWidget);
  });

  testWidgets('WelcomeScreen opens Terms of Service dialog', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: WelcomeScreen(authRepository: TestAuthRepository())),
    );

    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pumpAndSettle();

    final richTextFinder = find.byWidgetPredicate(
      (widget) =>
          widget is RichText &&
          widget.text.toPlainText().contains('Terms of Service'),
    );
    expect(richTextFinder, findsOneWidget);

    final richText = tester.widget<RichText>(richTextFinder);
    final textSpan = richText.text as TextSpan;

    TextSpan? findTermsSpan(InlineSpan span) {
      if (span is TextSpan) {
        if (span.text == 'Terms of Service' && span.recognizer != null) {
          return span;
        }
        if (span.children != null) {
          for (final child in span.children!) {
            final result = findTermsSpan(child);
            if (result != null) return result;
          }
        }
      }
      return null;
    }

    final termsSpan = findTermsSpan(textSpan);
    expect(termsSpan, isNotNull);

    (termsSpan!.recognizer as TapGestureRecognizer).onTap!();
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Terms of Service'), findsWidgets);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('EmailAuthScreen validates email and password fields', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: (settings) {
          if (settings.name == AuthRoutes.emailOtp) {
            String email = 'user@example.com';
            String? password;
            if (settings.arguments is String) {
              email = settings.arguments as String;
            } else if (settings.arguments is Map) {
              email = (settings.arguments as Map)['email']?.toString() ?? email;
              password = (settings.arguments as Map)['password']?.toString();
            }
            return MaterialPageRoute(
              builder: (_) => EmailOtpScreen(
                email: email,
                password: password,
                authRepository: TestAuthRepository(),
              ),
            );
          }
          return AuthRoutes.onGenerateRoute(settings);
        },
        home: EmailAuthScreen(authRepository: TestAuthRepository()),
      ),
    );

    expect(find.text('Continue with Email'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pump();

    expect(find.text('Please enter your email address'), findsOneWidget);

    final textFormFields = find.byType(TextFormField);
    expect(textFormFields, findsNWidgets(2));

    await tester.enterText(textFormFields.at(0), 'invalid-email');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pump();

    expect(find.text('Please enter a valid email address'), findsOneWidget);

    await tester.enterText(textFormFields.at(0), 'test@lovydate.com');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pump();

    expect(find.text('Please enter your password'), findsOneWidget);

    await tester.enterText(textFormFields.at(1), '123');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pump();

    expect(find.text('Password must be at least 6 characters'), findsOneWidget);

    await tester.enterText(textFormFields.at(1), 'secret123');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(find.text('Check your inbox'), findsOneWidget);
  });

  testWidgets(
    'EmailOtpScreen displays masked email and verifies code to Onboarding',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          onGenerateRoute: AuthRoutes.onGenerateRoute,
          home: EmailOtpScreen(
            email: 'sameer@lovydate.com',
            authRepository: TestAuthRepository(),
          ),
        ),
      );

      expect(find.text('Check your inbox'), findsOneWidget);
      expect(find.textContaining('sa***@lovydate.com'), findsOneWidget);
      expect(find.byType(LovyPrimaryButton), findsOneWidget);
      expect(find.text('Verify & Continue'), findsOneWidget);

      final textFields = find.byType(TextField);
      expect(textFields, findsNWidgets(6));

      for (int i = 0; i < 6; i++) {
        await tester.enterText(textFields.at(i), '$i');
      }

      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(find.text('Your story starts here. ❤️'), findsOneWidget);
    },
  );

  testWidgets('OnboardingScreen starts 6-step profile onboarding flow', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: AuthRoutes.onGenerateRoute,
        home: const OnboardingScreen(),
      ),
    );

    expect(find.text('Your story starts here. ❤️'), findsOneWidget);
    expect(find.text('Start Profile Setup'), findsOneWidget);

    await tester.tap(find.text('Start Profile Setup'));
    await tester.pumpAndSettle();

    expect(find.byType(ProfileOnboardingScreen), findsOneWidget);
    expect(find.text('1 / 6'), findsOneWidget);
    expect(find.text('Your name'), findsOneWidget);
  });

  testWidgets('ProfileOnboardingScreen exits when its session is rejected', (
    WidgetTester tester,
  ) async {
    final repository = RejectedOnboardingRepository();
    final draft = ProfileDraft(
      name: 'Alex',
      birthDay: 1,
      birthMonth: 1,
      birthYear: 2000,
      gender: 'Man',
    );

    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: AuthRoutes.onGenerateRoute,
        home: ProfileOnboardingScreen(
          onboardingRepository: repository,
          initialDraft: draft,
        ),
      ),
    );

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(repository.sessionCleared, isTrue);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(
      find.text('Could not save this step. Please try again.'),
      findsNothing,
    );
  });

  testWidgets('DiscoverScreen renders top bar, banner, and candidate card', (
    WidgetTester tester,
  ) async {
    const candidate = DiscoveryCandidate(
      id: 'usr_ananya',
      displayName: 'Ananya',
      age: 24,
      city: 'Kathmandu',
      distanceKm: 4,
      isVerified: true,
      photos: [
        'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=800',
      ],
      interests: ['Coffee', 'Travel', 'Music', 'Photography', 'Hiking'],
    );

    SharedPreferences.setMockInitialValues({
      'has_seen_discover_guidance': true,
    });
    await tester.pumpWidget(
      MaterialApp(
        home: DiscoverScreen(
          discoveryRepository: TestDiscoveryRepository([candidate]),
          profileRepository: TestProfileRepository(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Ananya, 24'), findsOneWidget);
    expect(find.text('4 km away'), findsOneWidget);
    expect(find.text('Discover'), findsOneWidget);
    expect(find.text('Matches'), findsWidgets);
    expect(find.text('Chat'), findsOneWidget);
  });

  testWidgets('Discover swipes left to ignore and right to like', (
    WidgetTester tester,
  ) async {
    const first = DiscoveryCandidate(
      id: 'usr_left',
      displayName: 'Left Candidate',
      age: 24,
      photos: [],
      interests: [],
    );
    const second = DiscoveryCandidate(
      id: 'usr_right',
      displayName: 'Right Candidate',
      age: 25,
      photos: [],
      interests: [],
    );
    final repository = TestDiscoveryRepository([first, second]);
    SharedPreferences.setMockInitialValues({
      'has_seen_discover_guidance': true,
    });

    await tester.pumpWidget(
      MaterialApp(
        home: DiscoverScreen(
          discoveryRepository: repository,
          profileRepository: TestProfileRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.text('Left Candidate, 24'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(repository.passedCandidateIds, ['usr_left']);
    expect(repository.likedCandidateIds, isEmpty);

    await tester.drag(find.text('Right Candidate, 25'), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(repository.likedCandidateIds, ['usr_right']);
  });

  testWidgets(
    'DiscoverScreen opens DiscoveryFilterSheet when filter icon is tapped',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'has_seen_discover_guidance': true,
      });
      await tester.pumpWidget(
        MaterialApp(
          home: DiscoverScreen(
            discoveryRepository: TestDiscoveryRepository([]),
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Discovery Filters'));
      await tester.pumpAndSettle();

      expect(find.text('Discovery Filters'), findsOneWidget);
      expect(find.text('Show me'), findsOneWidget);
      expect(find.text('Women'), findsOneWidget);
      expect(find.text('Men'), findsOneWidget);
      expect(find.text('Everyone'), findsOneWidget);
      expect(find.text('Age range'), findsOneWidget);
      expect(find.text('Maximum distance'), findsOneWidget);
      expect(find.text('Apply Filters'), findsOneWidget);

      await tester.tap(find.text('Apply Filters'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(find.text('No Profiles to show !!'), findsOneWidget);
    },
  );

  testWidgets('DiscoverScreen renders empty state when no profiles exist', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'has_seen_discover_guidance': true,
    });
    await tester.pumpWidget(
      MaterialApp(
        home: DiscoverScreen(discoveryRepository: TestDiscoveryRepository([])),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('No Profiles to show !!'), findsOneWidget);
    expect(find.text('Refresh Candidates'), findsOneWidget);
  });

  testWidgets(
    'ProfileScreen renders hero card, stats, completion banner, about me, and photos',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ProfileScreen(profileRepository: TestProfileRepository()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Sameer'), findsOneWidget);
      expect(find.text('Mumbai • 24 • Male'), findsOneWidget);
      expect(find.text('128'), findsOneWidget);
      expect(find.text('Likes'), findsOneWidget);
      expect(find.text('23'), findsOneWidget);
      expect(find.text('Matches'), findsWidgets);
      expect(find.text('14'), findsOneWidget);
      expect(find.text('Conversations'), findsOneWidget);
      expect(find.text('Complete your profile'), findsOneWidget);
      expect(find.text('70%'), findsOneWidget);
      expect(find.text('About me'), findsOneWidget);
      expect(find.text('Software Engineer'), findsOneWidget);
      expect(find.text('My photos (0/6)'), findsOneWidget);
      expect(find.text('Add photo'), findsOneWidget);
      expect(find.text('Interests'), findsOneWidget);
      expect(find.text('Travel'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
    },
  );

  testWidgets('FeedScreen renders post cards, likes, comments and fab', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(home: FeedScreen(feedRepository: TestFeedRepository())),
    );

    await tester.pumpAndSettle();

    expect(find.text('Sameer'), findsOneWidget);
    final sunsetFinder = find.byWidgetPredicate(
      (w) =>
          w is RichText && w.text.toPlainText().contains('Sunsets, good music'),
    );
    expect(sunsetFinder, findsOneWidget);
    expect(find.text('128'), findsOneWidget);
    expect(find.text('24'), findsOneWidget);
    expect(find.text('Feed'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);

    await tester.tap(find.text('128'));
    await tester.pump();
    expect(find.text('129'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    expect(find.text('Create Post'), findsOneWidget);
    expect(find.text('Share Post'), findsOneWidget);
  });

  testWidgets(
    'MatchesScreen renders incoming likes, already friends, and you liked sections',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MatchesScreen(matchesRepository: TestMatchesRepository()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Matches'), findsWidgets);
      expect(find.text('Incoming Likes'), findsOneWidget);
      expect(find.text('Ananya, 24'), findsOneWidget);
      expect(find.text('Pune, India'), findsOneWidget);
      expect(find.text('Mutual Matches'), findsOneWidget);
      expect(find.text('Sameer'), findsOneWidget);
      expect(find.text('You Liked'), findsOneWidget);
      expect(find.text('Priya, 24'), findsOneWidget);
    },
  );

  testWidgets(
    'MatchesScreen renders professional empty state when no matches exist',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MatchesScreen(
            matchesRepository: TestMatchesRepository(const MatchesSummary()),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('No Matches Yet'), findsOneWidget);
      expect(find.textContaining('Start swiping on Discover'), findsOneWidget);
    },
  );

  testWidgets('HeartClipper creates valid non-empty path', (
    WidgetTester tester,
  ) async {
    final clipper = HeartClipper();
    final path = clipper.getClip(const Size(100, 100));
    expect(path.getBounds().isEmpty, isFalse);
    expect(clipper.shouldReclip(HeartClipper()), isFalse);
  });

  testWidgets(
    'MainNavigationScreen switches tabs smoothly without route jumps',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: MainNavigationScreen(initialIndex: 0)),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Discover'), findsWidgets);
      expect(find.text('Matches'), findsWidgets);
      expect(find.text('Feed'), findsWidgets);
      expect(find.text('Profile'), findsWidgets);

      await tester.tap(find.text('Matches').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('No Matches Yet'), findsOneWidget);
    },
  );

  testWidgets(
    'ChatListScreen renders conversations, unread badge, and opens ChatConversationScreen',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(home: ChatListScreen(chatRepository: TestChatRepository())),
      );

      await tester.pumpAndSettle();

      expect(find.text('Ananya'), findsOneWidget);
      expect(find.text('Hey! Loved your photography posts!'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);

      await tester.tap(find.text('Ananya'));
      await tester.pumpAndSettle();

      expect(find.text('Online'), findsOneWidget);
      expect(find.text('Hey! Loved your photography posts!'), findsOneWidget);
    },
  );

  testWidgets(
    'ForgotPasswordScreen completes reset flow with OTP and new password',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          onGenerateRoute: AuthRoutes.onGenerateRoute,
          home: ForgotPasswordScreen(authRepository: TestAuthRepository()),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Forgot Password? 🔒'), findsOneWidget);
      expect(find.text('Send Reset Code'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'test@gmail.com');
      await tester.tap(find.text('Send Reset Code'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Create New Password 🔑'), findsOneWidget);
      expect(find.text('Reset Password & Login'), findsOneWidget);

      final textFields = find.byType(TextField);
      expect(textFields, findsNWidgets(3));

      await tester.enterText(textFields.at(0), '123456');
      await tester.enterText(textFields.at(1), 'NewSecurePassword123');
      await tester.enterText(textFields.at(2), 'NewSecurePassword123');

      await tester.tap(find.text('Reset Password & Login'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('Password reset successfully! Welcome back.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('NotificationsScreen renders items, unread badges, and tabs', (
    WidgetTester tester,
  ) async {
    final notifRepo = TestNotificationRepository();
    await tester.pumpWidget(
      MaterialApp(home: NotificationsScreen(notificationRepository: notifRepo)),
    );

    await tester.pumpAndSettle();

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('1 new'), findsOneWidget);
    expect(find.text('Mark all read'), findsOneWidget);
    expect(find.textContaining('Ananya', findRichText: true), findsOneWidget);
    expect(
      find.textContaining('mentioned you in a post', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('Rohit', findRichText: true), findsOneWidget);

    await tester.tap(find.text('Mentions'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Ananya', findRichText: true), findsOneWidget);
    expect(find.textContaining('Rohit', findRichText: true), findsNothing);

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();

    expect(find.text('1 new'), findsNothing);
  });
}
