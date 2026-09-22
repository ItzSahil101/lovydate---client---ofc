import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';

class OnboardingHeader extends StatelessWidget {
  final int currentStep;
  final int totalSteps;
  final VoidCallback? onBack;

  const OnboardingHeader({
    super.key,
    required this.currentStep,
    this.totalSteps = 6,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        children: [
          Row(
            children: [
              if (onBack != null)
                IconButton(
                  onPressed: onBack,
                  icon: const Icon(
                    Icons.arrow_back,
                    color: AppColors.lovyText,
                    size: 24,
                  ),
                  splashRadius: 20,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                )
              else
                const SizedBox(width: 24),
              Expanded(
                child: Text(
                  '$currentStep / $totalSteps',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.lovyText,
                  ),
                ),
              ),
              const SizedBox(width: 24),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: List.generate(totalSteps, (index) {
              final isCompletedOrCurrent = index < currentStep;
              final isCurrent = index == currentStep - 1;

              return Expanded(
                child: Container(
                  height: 4,
                  margin: EdgeInsets.symmetric(
                    horizontal: index == 0 || index == totalSteps - 1 ? 2 : 3,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    gradient: isCompletedOrCurrent
                        ? (isCurrent ? AppColors.lovyGradient : null)
                        : null,
                    color: isCompletedOrCurrent
                        ? AppColors.lovyOrange
                        : const Color(0xFFEFE8E3),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
