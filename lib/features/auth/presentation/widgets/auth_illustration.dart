import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';

class AuthIllustration extends StatelessWidget {
  final IconData mainIcon;
  final IconData? badgeIcon;

  const AuthIllustration({
    super.key,
    this.mainIcon = Icons.mail_outline_rounded,
    this.badgeIcon = Icons.lock_rounded,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 120,
        height: 120,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.lovyOrange.withValues(alpha: 0.08),
              ),
            ),
            Container(
              width: 86,
              height: 86,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFFFF0E6), Color(0xFFFFE2D1)],
                ),
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.lovyOrange.withValues(alpha: 0.2),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.lovyOrange.withValues(alpha: 0.15),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Center(
                child: Icon(mainIcon, size: 42, color: AppColors.lovyOrange),
              ),
            ),
            if (badgeIcon != null)
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  decoration: BoxDecoration(
                    gradient: AppColors.lovyGradient,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.lovyOrange.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(badgeIcon, size: 16, color: Colors.white),
                ),
              ),
            Positioned(
              top: 4,
              left: 12,
              child: Icon(
                Icons.favorite_rounded,
                size: 16,
                color: AppColors.lovyOrangeLight.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
