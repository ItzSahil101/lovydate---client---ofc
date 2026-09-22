import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/lovy_primary_button.dart';
import '../../auth_routes.dart';
import '../../data/auth_repository.dart';
import '../widgets/auth_illustration.dart';
import '../widgets/otp_input.dart';

class EmailOtpScreen extends StatefulWidget {
  final String email;
  final String? password;
  final AuthRepository? authRepository;

  const EmailOtpScreen({
    super.key,
    required this.email,
    this.password,
    this.authRepository,
  });

  @override
  State<EmailOtpScreen> createState() => _EmailOtpScreenState();
}

class _EmailOtpScreenState extends State<EmailOtpScreen> {
  late final AuthRepository _authRepository;
  final GlobalKey<OtpInputState> _otpKey = GlobalKey<OtpInputState>();
  String _otpValue = '';
  bool _isVerifying = false;
  bool _isResending = false;
  int _secondsRemaining = 45;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _authRepository = widget.authRepository ?? HttpAuthRepository();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsRemaining = 45);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _maskEmail(String email) {
    if (!email.contains('@')) return email;
    final parts = email.split('@');
    final name = parts[0];
    final domain = parts[1];

    if (name.length <= 2) {
      return '$name***@$domain';
    }
    return '${name.substring(0, 2)}***@$domain';
  }

  Future<void> _handleVerify() async {
    final code = _otpValue.trim();
    if (code.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter the complete 6-digit code'),
          backgroundColor: Color(0xFFE53935),
        ),
      );
      return;
    }

    setState(() => _isVerifying = true);
    try {
      final res = await _authRepository.verifyEmailOtp(
        email: widget.email,
        otp: code,
        password: widget.password,
      );
      if (!mounted) return;

      if (res.isNewUser) {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(AuthRoutes.onboarding, (route) => false);
      } else {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(AuthRoutes.discover, (route) => false);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isVerifying = false);
      }
    }
  }

  Future<void> _handleResend() async {
    if (_secondsRemaining > 0 || _isResending) return;

    setState(() => _isResending = true);
    try {
      await _authRepository.resendEmailOtp(widget.email);
      if (!mounted) return;
      _startTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('A new verification code has been sent!'),
          backgroundColor: AppColors.lovyOrange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final formattedTime = '00:${_secondsRemaining.toString().padLeft(2, '0')}';

    return Scaffold(
      backgroundColor: AppColors.lovyBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.lovyBorderLight),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x08000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 16,
              color: AppColors.lovyText,
            ),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 20,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(height: AppSpacing.md),
                      const AuthIllustration(
                        mainIcon: Icons.mark_email_read_rounded,
                        badgeIcon: Icons.verified_user_rounded,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text(
                        'Check your inbox',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.displayMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.lovyText,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Enter the 6-digit code sent to\n${_maskEmail(widget.email)}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: AppColors.lovyMuted,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxl),
                      OtpInput(
                        key: _otpKey,
                        length: 6,
                        onChanged: (val) => _otpValue = val,
                        onCompleted: (val) {
                          _otpValue = val;
                          _handleVerify();
                        },
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      LovyPrimaryButton(
                        text: 'Verify & Continue',
                        isLoading: _isVerifying,
                        onPressed: _handleVerify,
                      ),
                      const Spacer(),
                      const SizedBox(height: AppSpacing.xl),
                      Center(
                        child: Column(
                          children: [
                            Text(
                              "Didn't receive the code?",
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: AppColors.lovyMuted),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            if (_secondsRemaining > 0)
                              Text(
                                'Resend in $formattedTime',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.lovyText,
                                    ),
                              )
                            else
                              TextButton(
                                onPressed: _isResending ? null : _handleResend,
                                child: _isResending
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                AppColors.lovyOrange,
                                              ),
                                        ),
                                      )
                                    : const Text(
                                        'Resend Code',
                                        style: TextStyle(
                                          color: AppColors.lovyOrange,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
