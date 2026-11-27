import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../auth_routes.dart';

class SplashScreen extends StatefulWidget {
  final ApiClient? apiClient;
  final Duration delay;
  final Future<ApiResponse<dynamic>> Function(ApiClient client)?
  onboardingLoader;

  const SplashScreen({
    super.key,
    this.apiClient,
    this.delay = const Duration(milliseconds: 1400),
    this.onboardingLoader,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _navigationTimer;
  bool _connectionFailed = false;

  @override
  void initState() {
    super.initState();
    _navigationTimer = Timer(widget.delay, _checkSessionAndNavigate);
  }

  Future<void> _navigateToGuestEntry() async {
    final prefs = await SharedPreferences.getInstance();

    final hasAccepted = prefs.getBool('lovydate_consent_accepted') ?? false;

    if (!mounted) return;

    Navigator.of(context).pushReplacementNamed(
      hasAccepted ? AuthRoutes.welcome : AuthRoutes.consent,
    );
  }

  Future<void> _checkSessionAndNavigate() async {
    if (!mounted) return;

    if (_connectionFailed) {
      setState(() => _connectionFailed = false);
    }

    final client = widget.apiClient ?? ApiClient();
    final token = client.accessToken;

    // No saved session: check whether the user has accepted consent.
    if (token == null || token.isEmpty) {
      await _navigateToGuestEntry();
      return;
    }

    try {
      final res =
          await (widget.onboardingLoader?.call(client) ??
              client.get('/onboarding'));

      if (!mounted) return;

      if (res.isSuccess && res.data != null) {
        final dynamic data = res.data;

        final bool isCompleted =
            data is Map<String, dynamic> && data['onboardingCompleted'] == true;

        if (isCompleted) {
          Navigator.of(context).pushReplacementNamed(AuthRoutes.discover);
          return;
        } else {
          Navigator.of(context).pushReplacementNamed(AuthRoutes.onboarding);
          return;
        }
      }

      if (res.errorCode == 'UNAUTHORIZED' ||
          res.errorCode == 'SESSION_INVALID' ||
          res.errorCode == 'ACCOUNT_INACTIVE') {
        await client.clearTokens();

        if (!mounted) return;

        await _navigateToGuestEntry();
        return;
      }
    } catch (_) {
      // The response below handles transport and server failures.
    }

    if (mounted) {
      setState(() => _connectionFailed = true);
    }
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_connectionFailed) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.wifi_off_rounded, size: 40),
                  const SizedBox(height: 20),
                  const Text(
                    'Unable to connect right now. Your session is saved.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _checkSessionAndNavigate,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final size = MediaQuery.of(context).size;
    final double bottomIllustrationHeight = size.height * 0.44;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFF7A28), Color(0xFFFF5C26), Color(0xFFFF4124)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: 70,
              right: 35,
              child: Transform.rotate(
                angle: 0.32,
                child: Icon(
                  Icons.favorite_rounded,
                  size: 26,
                  color: Colors.white.withValues(alpha: 0.35),
                ),
              ),
            ),
            Positioned(
              top: 140,
              left: 30,
              child: Transform.rotate(
                angle: -0.28,
                child: Icon(
                  Icons.favorite_rounded,
                  size: 22,
                  color: Colors.white.withValues(alpha: 0.30),
                ),
              ),
            ),
            Positioned(
              top: 260,
              right: 28,
              child: Transform.rotate(
                angle: 0.45,
                child: Icon(
                  Icons.favorite_rounded,
                  size: 34,
                  color: Colors.white.withValues(alpha: 0.25),
                ),
              ),
            ),
            Positioned(
              top: 370,
              left: 24,
              child: Transform.rotate(
                angle: -0.38,
                child: Icon(
                  Icons.favorite_rounded,
                  size: 42,
                  color: Colors.white.withValues(alpha: 0.20),
                ),
              ),
            ),
            Positioned(
              top: 480,
              right: 40,
              child: Transform.rotate(
                angle: -0.15,
                child: Icon(
                  Icons.favorite_rounded,
                  size: 28,
                  color: Colors.white.withValues(alpha: 0.18),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: bottomIllustrationHeight,
              child: ShaderMask(
                shaderCallback: (rect) {
                  return const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black54, Colors.black],
                    stops: [0.0, 0.2, 1.0],
                  ).createShader(rect);
                },
                blendMode: BlendMode.dstIn,
                child: Image.asset(
                  AppAssets.loginscreenBottom,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  SizedBox(
                    height: 300,
                    child: Image.asset(
                      AppAssets.onboardIcon,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'LovyDate',
                    style: GoogleFonts.fredoka(
                      fontSize: 54,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xl,
                    ),
                    child: Text(
                      'Real people. Genuine connections.\nFind your love story.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        color: const Color(0xFFFFF0E6),
                        fontWeight: FontWeight.w400,
                        fontSize: 15,
                        height: 1.45,
                      ),
                    ),
                  ),
                  const Spacer(flex: 5),
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 24,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 6,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 6,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
