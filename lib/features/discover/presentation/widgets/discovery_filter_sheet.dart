import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/lovy_primary_button.dart';
import '../../models/discovery_filters.dart';

class DiscoveryFilterSheet extends StatefulWidget {
  final DiscoveryFilters initialFilters;
  final ValueChanged<DiscoveryFilters> onApply;

  const DiscoveryFilterSheet({
    super.key,
    required this.initialFilters,
    required this.onApply,
  });

  static Future<DiscoveryFilters?> show(
    BuildContext context, {
    required DiscoveryFilters currentFilters,
    required ValueChanged<DiscoveryFilters> onApply,
  }) {
    return showModalBottomSheet<DiscoveryFilters>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DiscoveryFilterSheet(
        initialFilters: currentFilters,
        onApply: onApply,
      ),
    );
  }

  @override
  State<DiscoveryFilterSheet> createState() => _DiscoveryFilterSheetState();
}

class _DiscoveryFilterSheetState extends State<DiscoveryFilterSheet> {
  late String _gender;
  late RangeValues _ageRange;
  late double _maxDistanceKm;
  String? _relationshipGoal;
  late bool _verifiedOnly;

  @override
  void initState() {
    super.initState();
    _gender = widget.initialFilters.gender;
    _ageRange = widget.initialFilters.ageRange;
    _maxDistanceKm = widget.initialFilters.maxDistanceKm;
    _relationshipGoal = widget.initialFilters.relationshipGoal;
    _verifiedOnly = widget.initialFilters.verifiedOnly;
  }

  void _resetFilters() {
    setState(() {
      _gender = widget.initialFilters.gender != 'Everyone' ? widget.initialFilters.gender : 'Women';
      _ageRange = const RangeValues(18, 45);
      _maxDistanceKm = 50;
      _relationshipGoal = null;
      _verifiedOnly = false;
    });
  }

  void _applyFilters() {
    final filters = DiscoveryFilters(
      gender: _gender,
      ageRange: _ageRange,
      maxDistanceKm: _maxDistanceKm,
      relationshipGoal: _relationshipGoal,
      verifiedOnly: _verifiedOnly,
    );
    widget.onApply(filters);
    Navigator.of(context).pop(filters);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppSpacing.radiusXl),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD6CDC7),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Discovery Filters',
                      style: GoogleFonts.fredoka(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: AppColors.lovyText,
                      ),
                    ),
                    GestureDetector(
                      onTap: _resetFilters,
                      child: const Text(
                        'Reset',
                        style: TextStyle(
                          color: Color(0xFFFF6A2A),
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Show me',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.lovyText,
                      ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: ['Women', 'Men', 'Everyone'].map((g) {
                    final isSelected = _gender == g;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Center(
                            child: Text(
                              g,
                              style: TextStyle(
                                color: isSelected ? Colors.white : AppColors.lovyText,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: const Color(0xFFFF6A2A),
                          backgroundColor: const Color(0xFFF7F3EE),
                          showCheckmark: false,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: isSelected ? const Color(0xFFFF6A2A) : const Color(0xFFEADBCE),
                            ),
                          ),
                          onSelected: (_) => setState(() => _gender = g),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Age range',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.lovyText,
                          ),
                    ),
                    Text(
                      '${_ageRange.start.round()} – ${_ageRange.end.round()}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFF6A2A),
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                RangeSlider(
                  values: _ageRange,
                  min: 18,
                  max: 65,
                  divisions: 47,
                  activeColor: const Color(0xFFFF6A2A),
                  inactiveColor: const Color(0xFFFFE5DA),
                  onChanged: (vals) => setState(() => _ageRange = vals),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Maximum distance',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.lovyText,
                          ),
                    ),
                    Text(
                      '${_maxDistanceKm.round()} km',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFF6A2A),
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _maxDistanceKm,
                  min: 5,
                  max: 150,
                  divisions: 29,
                  activeColor: const Color(0xFFFF6A2A),
                  inactiveColor: const Color(0xFFFFE5DA),
                  onChanged: (val) => setState(() => _maxDistanceKm = val),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Relationship goal',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.lovyText,
                      ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    'Long-term relationship',
                    'Casual dating',
                    'New friends',
                    'Not sure yet',
                  ].map((goal) {
                    final isSelected = _relationshipGoal == goal;
                    return ChoiceChip(
                      label: Text(
                        goal,
                        style: TextStyle(
                          color: isSelected ? Colors.white : AppColors.lovyText,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: const Color(0xFFFF6A2A),
                      backgroundColor: const Color(0xFFF7F3EE),
                      showCheckmark: false,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: isSelected ? const Color(0xFFFF6A2A) : const Color(0xFFEADBCE),
                        ),
                      ),
                      onSelected: (_) {
                        setState(() {
                          _relationshipGoal = isSelected ? null : goal;
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.lg),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Row(
                    children: [
                      Icon(Icons.verified_rounded, color: Color(0xFFFF6A2A), size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Verified profiles only',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                      ),
                    ],
                  ),
                  activeThumbColor: const Color(0xFFFF6A2A),
                  value: _verifiedOnly,
                  onChanged: (val) => setState(() => _verifiedOnly = val),
                ),
                const SizedBox(height: AppSpacing.xl),
                LovyPrimaryButton(
                  text: 'Apply Filters',
                  onPressed: _applyFilters,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
