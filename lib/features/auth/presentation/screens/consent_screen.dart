import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../auth_routes.dart';

class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key});

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  bool _acceptedTerms = false;
  bool _acceptedSafety = false;
  bool _isSaving = false;

  bool get _canContinue => _acceptedTerms && _acceptedSafety;

  Future<void> _continue() async {
    if (!_canContinue || _isSaving) return;

    setState(() => _isSaving = true);

    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setBool('lovydate_consent_accepted', true);
      await prefs.setBool('lovydate_safety_accepted', true);

      if (!mounted) return;

      Navigator.of(context).pushReplacementNamed(AuthRoutes.welcome);
    } catch (_) {
      if (!mounted) return;

      setState(() => _isSaving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to save your acceptance. Please try again.'),
        ),
      );
    }
  }

  Future<void> _openLegalPage(String url) async {
    final uri = Uri.parse(url);

    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);

      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open the page.')),
        );
      }
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to open the page.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lovyBackground,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.lg,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - (AppSpacing.lg * 2),
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 16),

                      Center(
                        child: Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            color: AppColors.lovyOrange.withValues(alpha: 0.10),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.favorite_rounded,
                            color: AppColors.lovyOrange,
                            size: 46,
                          ),
                        ),
                      ),

                      const SizedBox(height: 30),

                      Text(
                        'Before you continue',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.fredoka(
                          fontSize: 30,
                          fontWeight: FontWeight.w600,
                          color: AppColors.lovyText,
                        ),
                      ),

                      const SizedBox(height: 12),

                      Text(
                        'A few things to know before joining LovyDate.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          height: 1.6,
                          color: AppColors.lovyMuted,
                        ),
                      ),

                      const SizedBox(height: 32),

                      _buildInfoTile(
                        Icons.verified_user_outlined,
                        'Your safety matters',
                        'Help us keep LovyDate respectful and safe for everyone.',
                      ),

                      const SizedBox(height: 16),

                      _buildInfoTile(
                        Icons.lock_outline_rounded,
                        'Your privacy matters',
                        'Understand how your information is handled before creating an account.',
                      ),

                      const SizedBox(height: 16),

                      _buildInfoTile(
                        Icons.block_rounded,
                        'Keep inappropriate content off LovyDate',
                        'Nudity, sexual content, harassment, hate, threats and illegal content are not allowed. Use Report and Block when needed.',
                      ),

                      const SizedBox(height: 26),

                      // Terms and Privacy acknowledgement
                      _buildCheckboxCard(
                        checked: _acceptedTerms,
                        onChanged: (value) {
                          setState(() {
                            _acceptedTerms = value ?? false;
                          });
                        },
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'I have read and agree to the ',
                              style: _checkboxTextStyle,
                            ),
                            _legalLink(
                              'Terms of Service',
                              () => _openLegalPage(
                                'https://lovydate.fun/privacy-policy',
                              ),
                            ),
                            Text(' and ', style: _checkboxTextStyle),
                            _legalLink(
                              'Privacy Policy',
                              () => _openLegalPage(
                                'https://lovydate.fun/privacy-policy',
                              ),
                            ),
                            Text('.', style: _checkboxTextStyle),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Community safety acknowledgement
                      _buildCheckboxCard(
                        checked: _acceptedSafety,
                        onChanged: (value) {
                          setState(() {
                            _acceptedSafety = value ?? false;
                          });
                        },
                        child: Text(
                          'I understand that inappropriate content is prohibited on LovyDate, and I will not upload or share nudity, sexual content, harassment, hate, threats or illegal material. I understand that online interactions carry risks and I should protect my personal information.',
                          style: _checkboxTextStyle,
                        ),
                      ),

                      const SizedBox(height: 24),

                      SizedBox(
                        height: 54,
                        child: FilledButton(
                          onPressed: _canContinue && !_isSaving
                              ? _continue
                              : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.lovyOrange,
                            disabledBackgroundColor: AppColors.lovyOrange
                                .withValues(alpha: 0.35),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 0,
                          ),
                          child: _isSaving
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  'Continue',
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      Text(
                        'Both acknowledgements are required to continue.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: AppColors.lovyMuted,
                        ),
                      ),

                      const SizedBox(height: 16),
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

  TextStyle get _checkboxTextStyle =>
      GoogleFonts.inter(fontSize: 12, height: 1.6, color: AppColors.lovyText);

  Widget _buildCheckboxCard({
    required bool checked,
    required ValueChanged<bool?> onChanged,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: checked ? AppColors.lovyOrange : AppColors.lovyBorder,
          width: checked ? 1.5 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: checked,
            activeColor: AppColors.lovyOrange,
            onChanged: onChanged,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: child,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile(IconData icon, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: AppColors.lovyOrange.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: AppColors.lovyOrange, size: 23),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lovyText,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  height: 1.5,
                  color: AppColors.lovyMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _legalLink(String text, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 13,
          color: AppColors.lovyOrange,
          fontWeight: FontWeight.w700,
          decoration: TextDecoration.underline,
        ),
      ),
    );
  }
}
