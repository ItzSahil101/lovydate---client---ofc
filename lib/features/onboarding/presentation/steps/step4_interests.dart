import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../models/profile_draft.dart';

class Step4Interests extends StatelessWidget {
  final ProfileDraft draft;
  final ValueChanged<VoidCallback> onDraftUpdated;

  const Step4Interests({
    super.key,
    required this.draft,
    required this.onDraftUpdated,
  });

  static const List<Map<String, dynamic>> interestCategories = [
    {
      'title': 'VIBES & LIFESTYLE',
      'items': [
        {
          'name': 'Coffee',
          'icon': Icons.coffee_outlined,
          'angle': -0.02,
          'large': true,
        },
        {
          'name': 'Dogs',
          'icon': Icons.pets_outlined,
          'angle': 0.02,
          'large': false,
        },
        {
          'name': 'Music',
          'icon': Icons.music_note_outlined,
          'angle': -0.015,
          'large': true,
        },
        {
          'name': 'Cats',
          'icon': Icons.cruelty_free_outlined,
          'angle': 0.018,
          'large': false,
        },
        {
          'name': 'Gaming',
          'icon': Icons.sports_esports_outlined,
          'angle': -0.022,
          'large': false,
        },
      ],
    },
    {
      'title': 'OUTDOORS & ACTIVE',
      'items': [
        {
          'name': 'Travel',
          'icon': Icons.flight_outlined,
          'angle': 0.025,
          'large': true,
        },
        {
          'name': 'Hiking',
          'icon': Icons.terrain_outlined,
          'angle': -0.018,
          'large': false,
        },
        {
          'name': 'Fitness',
          'icon': Icons.fitness_center_outlined,
          'angle': 0.015,
          'large': true,
        },
        {
          'name': 'Running',
          'icon': Icons.directions_run_outlined,
          'angle': -0.02,
          'large': false,
        },
        {
          'name': 'Cycling',
          'icon': Icons.directions_bike_outlined,
          'angle': 0.022,
          'large': false,
        },
        {
          'name': 'Nature',
          'icon': Icons.park_outlined,
          'angle': -0.015,
          'large': true,
        },
        {
          'name': 'Football',
          'icon': Icons.sports_soccer_outlined,
          'angle': 0.018,
          'large': false,
        },
        {
          'name': 'Cricket',
          'icon': Icons.sports_cricket_outlined,
          'angle': -0.02,
          'large': false,
        },
      ],
    },
    {
      'title': 'CREATIVE & ARTS',
      'items': [
        {
          'name': 'Photography',
          'icon': Icons.camera_alt_outlined,
          'angle': -0.02,
          'large': true,
        },
        {
          'name': 'Movies',
          'icon': Icons.movie_outlined,
          'angle': 0.015,
          'large': false,
        },
        {
          'name': 'Cooking',
          'icon': Icons.restaurant_outlined,
          'angle': -0.018,
          'large': true,
        },
        {
          'name': 'Reading',
          'icon': Icons.menu_book_outlined,
          'angle': 0.022,
          'large': false,
        },
        {
          'name': 'Technology',
          'icon': Icons.memory_outlined,
          'angle': -0.015,
          'large': false,
        },
        {
          'name': 'Coding',
          'icon': Icons.code_outlined,
          'angle': 0.02,
          'large': true,
        },
        {
          'name': 'Concerts',
          'icon': Icons.confirmation_number_outlined,
          'angle': -0.02,
          'large': false,
        },
        {
          'name': 'Dancing',
          'icon': Icons.nightlife_outlined,
          'angle': 0.015,
          'large': false,
        },
      ],
    },
  ];

  void _toggleInterest(String name) {
    onDraftUpdated(() {
      if (draft.interests.contains(name)) {
        draft.interests.remove(name);
      } else {
        if (draft.interests.length < 8) {
          draft.interests.add(name);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final count = draft.interests.length;
    final isMinMet = count >= 3;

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
                TextSpan(text: 'What are you\n'),
                TextSpan(
                  text: 'into?',
                  style: TextStyle(color: AppColors.lovyOrange),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Choose 3–8 interests that feel like you.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.lovyMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            decoration: BoxDecoration(
              gradient: isMinMet
                  ? const LinearGradient(
                      colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9)],
                    )
                  : const LinearGradient(
                      colors: [Color(0xFFFFF0E6), Color(0xFFFFDEC9)],
                    ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: isMinMet
                      ? const Color(0x202E7D32)
                      : AppColors.lovyOrange.withValues(alpha: 0.15),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isMinMet ? Icons.check_circle_rounded : Icons.flare_rounded,
                  size: 16,
                  color: isMinMet
                      ? const Color(0xFF2E7D32)
                      : AppColors.lovyOrange,
                ),
                const SizedBox(width: 6),
                Text(
                  '$count / 8 selected ${isMinMet ? '✓' : '(minimum 3)'}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isMinMet
                        ? const Color(0xFF2E7D32)
                        : AppColors.lovyOrange,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ...interestCategories.map((category) {
            final categoryTitle = category['title'] as String;
            final items = category['items'] as List<Map<String, dynamic>>;

            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    categoryTitle,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: AppColors.lovyMuted.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 12,
                    alignment: WrapAlignment.center,
                    children: items.map((item) {
                      final name = item['name'] as String;
                      final icon = item['icon'] as IconData;
                      final angle = item['angle'] as double;
                      final isLarge = item['large'] as bool;
                      final isSelected = draft.interests.contains(name);

                      return Transform.rotate(
                        angle: isSelected ? 0.0 : angle * math.pi,
                        child: InkWell(
                          onTap: () => _toggleInterest(name),
                          borderRadius: BorderRadius.circular(28),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutBack,
                            padding: EdgeInsets.symmetric(
                              horizontal: isLarge ? 18 : 14,
                              vertical: isLarge ? 12 : 9,
                            ),
                            decoration: BoxDecoration(
                              gradient: isSelected
                                  ? AppColors.lovyGradient
                                  : null,
                              color: isSelected ? null : Colors.white,
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(
                                color: isSelected
                                    ? Colors.transparent
                                    : AppColors.lovyBorder,
                                width: isSelected ? 1.8 : 1.1,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: AppColors.lovyOrange.withValues(
                                          alpha: 0.35,
                                        ),
                                        blurRadius: 12,
                                        offset: const Offset(0, 5),
                                      ),
                                    ]
                                  : [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.03,
                                        ),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isSelected
                                      ? Icons.check_circle_rounded
                                      : icon,
                                  size: isLarge ? 20 : 17,
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.lovyMuted,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  name,
                                  style: TextStyle(
                                    fontSize: isLarge ? 14.5 : 13.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.lovyText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }
}
