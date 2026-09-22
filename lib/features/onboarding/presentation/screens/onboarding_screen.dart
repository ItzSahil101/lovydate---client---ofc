import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/lovy_primary_button.dart';
import '../../../auth/auth_routes.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final double heroHeight = (size.height * 0.44).clamp(280.0, 390.0);

    return Scaffold(
      backgroundColor: AppColors.lovyBackground,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: heroHeight,
              child: Image.asset(
                AppAssets.thunderlogoIcon,
                fit: BoxFit.contain,
                width: double.infinity,
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -20),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Column(
                  children: [
                    Text(
                      'Your story starts here. ❤️',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.fredoka(
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: AppColors.lovyText,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      "Let's set up your profile and help you find meaningful connections.",
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        color: AppColors.lovyMuted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
              child: LovyPrimaryButton(
                text: 'Start Profile Setup',
                onPressed: () {
                  Navigator.of(context).pushNamed(AuthRoutes.profileOnboarding);
                },
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}
