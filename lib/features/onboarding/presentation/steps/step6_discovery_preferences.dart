import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../models/profile_draft.dart';

class Step6DiscoveryPreferences extends StatelessWidget {
  final ProfileDraft draft;
  final ValueChanged<VoidCallback> onDraftUpdated;

  const Step6DiscoveryPreferences({
    super.key,
    required this.draft,
    required this.onDraftUpdated,
  });

  @override
  Widget build(BuildContext context) {
    final minAgeLabel = draft.minAge.round().toString();
    final maxAgeLabel = draft.maxAge >= 60
        ? '60+'
        : draft.maxAge.round().toString();
    final distLabel = draft.maxDistanceKm >= 100
        ? '100+ km'
        : '${draft.maxDistanceKm.round()} km';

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
                TextSpan(text: 'Set your\n'),
                TextSpan(
                  text: 'preferences',
                  style: TextStyle(color: AppColors.lovyOrange),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            "Choose who you'd like to discover.\nYou can change these anytime.",
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.lovyMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.all(color: AppColors.lovyBorder, width: 1.0),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'AGE RANGE',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.lovyText,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Text(
                      '$minAgeLabel — $maxAgeLabel',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.lovyOrange,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: AppColors.lovyOrange,
                    inactiveTrackColor: const Color(0xFFEFE8E3),
                    trackHeight: 4.0,
                    thumbColor: AppColors.lovyOrange,
                    overlayColor: AppColors.lovyOrange.withValues(alpha: 0.15),
                    rangeThumbShape: const RoundRangeSliderThumbShape(
                      enabledThumbRadius: 10.0,
                      elevation: 2,
                    ),
                  ),
                  child: RangeSlider(
                    values: RangeValues(draft.minAge, draft.maxAge),
                    min: 18,
                    max: 60,
                    divisions: 42,
                    onChanged: (values) {
                      onDraftUpdated(() {
                        draft.minAge = values.start;
                        draft.maxAge = values.end;
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.all(color: AppColors.lovyBorder, width: 1.0),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'MAXIMUM DISTANCE',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.lovyText,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Text(
                      distLabel,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.lovyOrange,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: AppColors.lovyOrange,
                    inactiveTrackColor: const Color(0xFFEFE8E3),
                    trackHeight: 4.0,
                    thumbColor: AppColors.lovyOrange,
                    overlayColor: AppColors.lovyOrange.withValues(alpha: 0.15),
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 10.0,
                      elevation: 2,
                    ),
                  ),
                  child: Slider(
                    value: draft.maxDistanceKm,
                    min: 1,
                    max: 100,
                    divisions: 99,
                    onChanged: (value) {
                      onDraftUpdated(() {
                        draft.maxDistanceKm = value;
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.all(color: AppColors.lovyBorder, width: 1.0),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Show people slightly outside my preferences',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.lovyText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Occasionally show people just outside my selected range.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.lovyMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Switch.adaptive(
                  value: draft.expandPreferences,
                  activeTrackColor: AppColors.lovyOrange,
                  onChanged: (val) {
                    onDraftUpdated(() {
                      draft.expandPreferences = val;
                    });
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}
