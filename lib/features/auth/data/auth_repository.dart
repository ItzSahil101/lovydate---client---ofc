import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/network/api_client.dart';

class AuthUser {
  final String id;
  final String email;
  final String? name;

  const AuthUser({required this.id, required this.email, this.name});
}

class AuthResult {
  final bool isNewUser;
  final AuthUser user;

  const AuthResult({required this.isNewUser, required this.user});
}

class EmailAuthResponse {
  final bool requiresOtp;
  final bool isNewUser;
  final AuthResult? authResult;
  final String? otpCode;

  const EmailAuthResponse({
    required this.requiresOtp,
    this.isNewUser = false,
    this.authResult,
    this.otpCode,
  });
}

abstract class AuthRepository {
  Future<AuthResult> signInWithGoogle();
  Future<EmailAuthResponse> authenticateEmail({
    required String email,
    required String password,
  });
  Future<String?> sendEmailOtp(String email);
  Future<AuthResult> verifyEmailOtp({
    required String email,
    required String otp,
    String? password,
  });
  Future<String?> resendEmailOtp(String email);
  Future<String?> requestPasswordReset(String email);
  Future<AuthResult> resetPasswordAndLogin({
    required String email,
    required String code,
    required String newPassword,
  });
}

class HttpAuthRepository implements AuthRepository {
  static Future<void>? _googleSignInInitialization;

  final ApiClient _apiClient;
  final FirebaseAuth? firebaseAuth;

  HttpAuthRepository({ApiClient? apiClient, this.firebaseAuth})
    : _apiClient = apiClient ?? ApiClient();

  @override
  Future<AuthResult> signInWithGoogle() async {
    try {
      final auth = firebaseAuth ?? FirebaseAuth.instance;
      final UserCredential firebaseCredential;

      if (kIsWeb) {
        firebaseCredential = await auth.signInWithPopup(GoogleAuthProvider());
      } else {
        final googleSignIn = GoogleSignIn.instance;
        _googleSignInInitialization ??= googleSignIn.initialize();
        await _googleSignInInitialization;

        if (!googleSignIn.supportsAuthenticate()) {
          throw Exception('Google sign in is not supported on this device');
        }

        // Start each button press with account selection. This also makes it
        // possible to choose another Google account after signing out of LovyDate.
        await googleSignIn.signOut();
        final googleUser = await googleSignIn.authenticate();
        final googleAuthentication = googleUser.authentication;
        final googleIdToken = googleAuthentication.idToken;
        if (googleIdToken == null || googleIdToken.isEmpty) {
          throw Exception('Google did not return a valid identity token');
        }

        final googleCredential = GoogleAuthProvider.credential(
          idToken: googleIdToken,
        );
        firebaseCredential = await auth.signInWithCredential(googleCredential);
      }

      final idToken = await firebaseCredential.user?.getIdToken(true);
      if (idToken == null || idToken.isEmpty) {
        throw Exception('Google did not return a valid identity token');
      }

      final response = await _apiClient.post(
        '/auth/google',
        body: {'idToken': idToken},
      );
      if (!response.isSuccess || response.data is! Map<String, dynamic>) {
        throw Exception(response.errorMessage ?? 'Google sign in failed');
      }

      final data = response.data as Map<String, dynamic>;
      final userObj = data['user'];
      final accessToken = data['accessToken']?.toString();
      final refreshToken = data['refreshToken']?.toString();
      if (userObj is! Map<String, dynamic> ||
          accessToken == null ||
          accessToken.isEmpty ||
          refreshToken == null ||
          refreshToken.isEmpty) {
        throw Exception('The server returned an invalid sign-in response');
      }
      await _apiClient.setTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
      return AuthResult(
        isNewUser: data['isNewUser'] == true,
        user: AuthUser(
          id: userObj['id']?.toString() ?? firebaseCredential.user!.uid,
          email:
              userObj['email']?.toString() ??
              firebaseCredential.user!.email ??
              '',
          name:
              userObj['name']?.toString() ??
              firebaseCredential.user!.displayName,
        ),
      );
    } on GoogleSignInException catch (error, stackTrace) {
      debugPrint('GOOGLE SIGN-IN ERROR CODE: ${error.code}');
      debugPrint('GOOGLE SIGN-IN ERROR DESCRIPTION: ${error.description}');
      debugPrint('GOOGLE SIGN-IN STACK: $stackTrace');

      switch (error.code) {
        case GoogleSignInExceptionCode.canceled:
          throw Exception('Google sign in was cancelled');

        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          throw Exception('Google sign in is not configured for this app yet');

        default:
          throw Exception(error.description ?? 'Google sign in failed');
      }
    } on FirebaseAuthException catch (error) {
      if (error.code == 'web-context-canceled' ||
          error.code == 'popup-closed-by-user' ||
          error.code == 'canceled') {
        throw Exception('Google sign in was cancelled');
      }
      throw Exception(error.message ?? 'Google sign in failed');
    }
  }

  @override
  Future<EmailAuthResponse> authenticateEmail({
    required String email,
    required String password,
  }) async {
    final response = await _apiClient.post(
      '/auth/email/request-code',
      body: {'email': email, 'password': password},
    );

    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Authentication failed');
    }

    final data = response.data as Map<String, dynamic>? ?? {};
    final requiresOtp = data['requiresOtp'] != false;
    final isNewUser = data['isNewUser'] == true;

    if (!requiresOtp && data['accessToken'] != null) {
      await _apiClient.setTokens(
        accessToken: data['accessToken'],
        refreshToken: data['refreshToken'],
      );
      final userObj = data['user'] as Map<String, dynamic>? ?? {};
      return EmailAuthResponse(
        requiresOtp: false,
        isNewUser: false,
        authResult: AuthResult(
          isNewUser: false,
          user: AuthUser(
            id: userObj['id']?.toString() ?? '',
            email: userObj['email']?.toString() ?? email,
          ),
        ),
      );
    }

    return EmailAuthResponse(requiresOtp: true, isNewUser: isNewUser);
  }

  @override
  Future<String?> sendEmailOtp(String email) async {
    final response = await _apiClient.post(
      '/auth/email/request-code',
      body: {'email': email},
    );
    if (!response.isSuccess) {
      throw Exception(
        response.errorMessage ?? 'Failed to send verification code',
      );
    }
    return null;
  }

  @override
  Future<AuthResult> verifyEmailOtp({
    required String email,
    required String otp,
    String? password,
  }) async {
    final body = <String, dynamic>{'email': email, 'code': otp};
    if (password != null) {
      body['password'] = password;
    }

    final response = await _apiClient.post(
      '/auth/email/verify-code',
      body: body,
    );

    if (response.isSuccess && response.data != null) {
      final data = response.data as Map<String, dynamic>;
      final userObj = data['user'] as Map<String, dynamic>;
      await _apiClient.setTokens(
        accessToken: data['accessToken'],
        refreshToken: data['refreshToken'],
      );
      return AuthResult(
        isNewUser: data['isNewUser'] == true,
        user: AuthUser(id: userObj['id'], email: userObj['email']),
      );
    }

    throw Exception(response.errorMessage ?? 'Invalid verification code');
  }

  @override
  Future<String?> resendEmailOtp(String email) async {
    return sendEmailOtp(email);
  }

  @override
  Future<String?> requestPasswordReset(String email) async {
    final response = await _apiClient.post(
      '/auth/forgot-password/request',
      body: {'email': email},
    );
    if (!response.isSuccess) {
      throw Exception(response.errorMessage ?? 'Failed to send reset code');
    }
    return null;
  }

  @override
  Future<AuthResult> resetPasswordAndLogin({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    final response = await _apiClient.post(
      '/auth/forgot-password/reset',
      body: {'email': email, 'code': code, 'newPassword': newPassword},
    );

    if (response.isSuccess && response.data != null) {
      final data = response.data as Map<String, dynamic>;
      final userObj = data['user'] as Map<String, dynamic>;
      await _apiClient.setTokens(
        accessToken: data['accessToken'],
        refreshToken: data['refreshToken'],
      );
      return AuthResult(
        isNewUser: false,
        user: AuthUser(id: userObj['id'], email: userObj['email']),
      );
    }

    throw Exception(response.errorMessage ?? 'Password reset failed');
  }
}
