import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';

class GenderBottomSheet extends StatefulWidget {
  final String? initialSelection;
  final ValueChanged<String> onSelected;

  const GenderBottomSheet({
    super.key,
    this.initialSelection,
    required this.onSelected,
  });

  static Future<String?> show(
    BuildContext context, {
    String? initialSelection,
    required ValueChanged<String> onSelected,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => GenderBottomSheet(
        initialSelection: initialSelection,
        onSelected: onSelected,
      ),
    );
  }

  @override
  State<GenderBottomSheet> createState() => _GenderBottomSheetState();
}

class _GenderBottomSheetState extends State<GenderBottomSheet> {
  late String? _selected;

  final List<String> _genders = const [
    'Non-binary',
    'Transgender Man',
    'Transgender Woman',
    'Genderfluid',
    'Agender',
    'Bigender',
    'Intersex',
    'Pangender',
    'Genderqueer',
    'Questioning',
    'Two-Spirit',
  ];

  @override
  void initState() {
    super.initState();
    _selected = widget.initialSelection;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppSpacing.radiusXl),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: AppSpacing.md),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD6CDC7),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'More gender options',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.lovyText,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.lovyMuted,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.lovyBorderLight),
              Flexible(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  itemCount: _genders.length,
                  separatorBuilder: (context, index) => const Divider(
                    height: 1,
                    color: AppColors.lovyBorderLight,
                  ),
                  itemBuilder: (context, index) {
                    final gender = _genders[index];
                    final isSelected = _selected == gender;

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: 4,
                      ),
                      title: Text(
                        gender,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected
                              ? AppColors.lovyOrange
                              : AppColors.lovyText,
                        ),
                      ),
                      trailing: isSelected
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.lovyOrange,
                            )
                          : null,
                      onTap: () {
                        setState(() => _selected = gender);
                        widget.onSelected(gender);
                        Navigator.of(context).pop(gender);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
