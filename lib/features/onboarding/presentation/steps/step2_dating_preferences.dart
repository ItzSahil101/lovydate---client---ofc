import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../models/profile_draft.dart';

class Step2DatingPreferences extends StatelessWidget {
  final ProfileDraft draft;
  final ValueChanged<VoidCallback> onDraftUpdated;

  const Step2DatingPreferences({
    super.key,
    required this.draft,
    required this.onDraftUpdated,
  });

  void _toggleInterestedIn(String option) {
    onDraftUpdated(() {
      if (option == 'Everyone') {
        if (draft.interestedIn.contains('Everyone')) {
          draft.interestedIn.clear();
        } else {
          draft.interestedIn = ['Women', 'Men', 'Non-binary', 'Everyone'];
        }
      } else {
        if (draft.interestedIn.contains(option)) {
          draft.interestedIn.remove(option);
          draft.interestedIn.remove('Everyone');
        } else {
          draft.interestedIn.add(option);
          if (draft.interestedIn.contains('Women') &&
              draft.interestedIn.contains('Men') &&
              draft.interestedIn.contains('Non-binary')) {
            draft.interestedIn.add('Everyone');
          }
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final relationshipGoals = [
      {
        'title': 'Long-term relationship',
        'icon': Icons.favorite_border_rounded,
      },
      {'title': 'Dating, open to serious', 'icon': Icons.star_border_rounded},
      {'title': 'Casual dating', 'icon': Icons.local_fire_department_outlined},
      {'title': 'Figuring out my dating goals', 'icon': Icons.explore_outlined},
    ];

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: AppSpacing.md),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: GoogleFonts.fredoka(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                color: AppColors.lovyText,
                height: 1.15,
              ),
              children: const [
                TextSpan(text: 'Who are you\n'),
                TextSpan(
                  text: 'looking for?',
                  style: TextStyle(color: AppColors.lovyOrange),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            "Tell us who you'd like to meet and what you're looking for.",
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.lovyMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              "I'M INTERESTED IN",
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.lovyText,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _buildPreferenceCard(
                  title: 'Women',
                  isSelected: draft.interestedIn.contains('Women'),
                  icon: Icons.person_outline_rounded,
                  onTap: () => _toggleInterestedIn('Women'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _buildPreferenceCard(
                  title: 'Men',
                  isSelected: draft.interestedIn.contains('Men'),
                  icon: Icons.person_outline_rounded,
                  onTap: () => _toggleInterestedIn('Men'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _buildPreferenceCard(
                  title: 'Non-binary',
                  isSelected: draft.interestedIn.contains('Non-binary'),
                  icon: Icons.people_outline_rounded,
                  onTap: () => _toggleInterestedIn('Non-binary'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _buildPreferenceCard(
                  title: 'Everyone',
                  isSelected: draft.interestedIn.contains('Everyone'),
                  icon: Icons.public_rounded,
                  onTap: () => _toggleInterestedIn('Everyone'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'WHAT ARE YOU LOOKING FOR?',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.lovyText,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Column(
            children: relationshipGoals.map((goal) {
              final title = goal['title'] as String;
              final icon = goal['icon'] as IconData;
              final isSelected = draft.relationshipGoal == title;

              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: InkWell(
                  onTap: () {
                    onDraftUpdated(() {
                      draft.relationshipGoal = title;
                    });
                  },
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFFFF7F2)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.lovyOrange
                            : AppColors.lovyBorder,
                        width: isSelected ? 1.6 : 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          icon,
                          color: isSelected
                              ? AppColors.lovyOrange
                              : AppColors.lovyMuted,
                          size: 22,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? AppColors.lovyOrange
                                  : AppColors.lovyText,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        if (isSelected)
                          const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.lovyOrange,
                            size: 20,
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }

  Widget _buildPreferenceCard({
    required String title,
    required bool isSelected,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        height: 72,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFFF7F2) : Colors.white,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(
            color: isSelected ? AppColors.lovyOrange : AppColors.lovyBorder,
            width: isSelected ? 1.6 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 22,
              color: isSelected ? AppColors.lovyOrange : AppColors.lovyMuted,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? AppColors.lovyOrange : AppColors.lovyText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
