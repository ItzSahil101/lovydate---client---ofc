import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/lovy_google_button.dart';
import '../../../../core/widgets/lovy_outlined_button.dart';
import '../../auth_routes.dart';
import '../../data/auth_repository.dart';

class WelcomeScreen extends StatefulWidget {
  final AuthRepository? authRepository;

  const WelcomeScreen({super.key, this.authRepository});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  late final AuthRepository _authRepository;
  Timer? _autoTransitionTimer;
  int _currentSlideIndex = 0;
  bool _isGoogleLoading = false;

  @override
  void initState() {
    super.initState();
    _authRepository = widget.authRepository ?? HttpAuthRepository();
    _startAutoTransition();
  }

  void _startAutoTransition() {
    _autoTransitionTimer = Timer(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      if (_currentSlideIndex == 0) {
        setState(() {
          _currentSlideIndex = 1;
        });
      }
    });
  }

  void _goToAuthSlide() {
    if (_currentSlideIndex != 1) {
      _autoTransitionTimer?.cancel();
      setState(() {
        _currentSlideIndex = 1;
      });
    }
  }

  @override
  void dispose() {
    _autoTransitionTimer?.cancel();
    super.dispose();
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isGoogleLoading = true);
    try {
      final result = await _authRepository.signInWithGoogle();
      if (!mounted) return;
      if (result.isNewUser) {
        Navigator.of(context).pushReplacementNamed(AuthRoutes.onboarding);
      } else {
        Navigator.of(context).pushReplacementNamed(AuthRoutes.discover);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  void _navigateToEmailAuth() {
    Navigator.of(context).pushNamed(AuthRoutes.emailAuth);
  }

  void _showTermsDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(child: Text(content)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(
              'Close',
              style: TextStyle(color: AppColors.lovyOrange),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _currentSlideIndex == 0
          ? AppColors.lovyOrange
          : AppColors.lovyBackground,
      body: GestureDetector(
        onHorizontalDragEnd: (details) {
          if (details.primaryVelocity != null &&
              details.primaryVelocity! < -50) {
            _goToAuthSlide();
          }
        },
        onTap: _currentSlideIndex == 0 ? _goToAuthSlide : null,
        child: AnimatedCrossFade(
          duration: const Duration(milliseconds: 600),
          firstCurve: Curves.easeOutCubic,
          secondCurve: Curves.easeInCubic,
          crossFadeState: _currentSlideIndex == 0
              ? CrossFadeState.showFirst
              : CrossFadeState.showSecond,
          firstChild: _buildMascotSlide(context),
          secondChild: _buildAuthSlide(context),
          layoutBuilder: (topChild, topChildKey, bottomChild, bottomChildKey) {
            return Stack(
              children: [
                Positioned.fill(key: bottomChildKey, child: bottomChild),
                Positioned.fill(key: topChildKey, child: topChild),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildMascotSlide(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final double bottomIllustrationHeight = size.height * 0.44;

    return Container(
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
    );
  }

  Widget _buildAuthSlide(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final double heroHeight = (size.height * 0.38).clamp(240.0, 330.0);

    return Scaffold(
      backgroundColor: AppColors.lovyBackground,
      body: Stack(
        children: [
          Positioned(
            top: 50,
            right: 28,
            child: Transform.rotate(
              angle: 0.35,
              child: Icon(
                Icons.favorite_rounded,
                size: 32,
                color: AppColors.lovyOrange.withValues(alpha: 0.16),
              ),
            ),
          ),
          Positioned(
            top: 130,
            left: 20,
            child: Transform.rotate(
              angle: -0.30,
              child: Icon(
                Icons.favorite_rounded,
                size: 26,
                color: AppColors.lovyOrange.withValues(alpha: 0.14),
              ),
            ),
          ),
          Positioned(
            top: 240,
            right: 18,
            child: Transform.rotate(
              angle: -0.40,
              child: Icon(
                Icons.favorite_rounded,
                size: 36,
                color: AppColors.lovyOrange.withValues(alpha: 0.12),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: AppSpacing.lg),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xl,
                            ),
                            child: Column(
                              children: [
                                Text(
                                  'Welcome to',
                                  style: GoogleFonts.fredoka(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.lovyText,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Image.asset(
                                  AppAssets.textmark,
                                  height: 110,
                                  fit: BoxFit.contain,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Where meaningful connections\nturn into beautiful relationships.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w400,
                                    color: AppColors.lovyMuted,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          SizedBox(
                            height: heroHeight,
                            width: double.infinity,
                            child: Image.asset(
                              AppAssets.coupleImage,
                              fit: BoxFit.cover,
                              alignment: Alignment.center,
                            ),
                          ),
                          Expanded(
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.xl,
                                AppSpacing.lg,
                                AppSpacing.xl,
                                AppSpacing.xl,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.lovyOrange.withValues(
                                      alpha: 0.08,
                                    ),
                                    blurRadius: 20,
                                    offset: const Offset(0, -4),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  LovyGoogleButton(
                                    isLoading: _isGoogleLoading,
                                    onPressed: _handleGoogleSignIn,
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: AppSpacing.sm,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Container(
                                            height: 1,
                                            color: AppColors.lovyBorder,
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.md,
                                          ),
                                          child: Text(
                                            'OR',
                                            style: GoogleFonts.inter(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.lovyMuted,
                                              letterSpacing: 1.0,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: Container(
                                            height: 1,
                                            color: AppColors.lovyBorder,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  LovyOutlinedButton(
                                    text: 'Continue with Email',
                                    icon: const Icon(
                                      Icons.mail_outline_rounded,
                                      size: 20,
                                      color: AppColors.lovyOrange,
                                    ),
                                    onPressed: _navigateToEmailAuth,
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                  RichText(
                                    textAlign: TextAlign.center,
                                    text: TextSpan(
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: AppColors.lovyMuted,
                                            height: 1.4,
                                          ),
                                      children: [
                                        const TextSpan(
                                          text:
                                              'By continuing, you agree to our ',
                                        ),
                                        TextSpan(
                                          text: 'Terms of Service',
                                          style: const TextStyle(
                                            color: AppColors.lovyOrange,
                                            fontWeight: FontWeight.w600,
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                          recognizer: TapGestureRecognizer()
                                            ..onTap = () => _showTermsDialog(
                                              'Terms of Service',
                                              'Welcome to LovyDate! By using our service, you agree to treat everyone with respect and kindness. Our community values genuine authenticity and safe dating experiences.',
                                            ),
                                        ),
                                        const TextSpan(text: '\nand '),
                                        TextSpan(
                                          text: 'Privacy Policy',
                                          style: const TextStyle(
                                            color: AppColors.lovyOrange,
                                            fontWeight: FontWeight.w600,
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                          recognizer: TapGestureRecognizer()
                                            ..onTap = () => _showTermsDialog(
                                              'Privacy Policy',
                                              'Your privacy is our utmost priority. We encrypt your personal data and never share your email address or personal contact details without your explicit consent.',
                                            ),
                                        ),
                                        const TextSpan(text: '.'),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
