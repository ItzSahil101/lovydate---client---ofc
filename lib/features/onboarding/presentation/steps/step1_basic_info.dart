import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../models/profile_draft.dart';
import '../widgets/gender_bottom_sheet.dart';

class Step1BasicInfo extends StatefulWidget {
  final ProfileDraft draft;
  final ValueChanged<VoidCallback> onDraftUpdated;

  const Step1BasicInfo({
    super.key,
    required this.draft,
    required this.onDraftUpdated,
  });

  @override
  State<Step1BasicInfo> createState() => _Step1BasicInfoState();
}

class _Step1BasicInfoState extends State<Step1BasicInfo> {
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.draft.name);
    _nameController.addListener(() {
      widget.onDraftUpdated(() {
        widget.draft.name = _nameController.text;
      });
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _openMoreGenders() {
    GenderBottomSheet.show(
      context,
      initialSelection: widget.draft.customGender,
      onSelected: (gender) {
        widget.onDraftUpdated(() {
          widget.draft.gender = 'More';
          widget.draft.customGender = gender;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentYear = DateTime.now().year;
    final years = List.generate(80, (i) => currentYear - 18 - i);
    final days = List.generate(31, (i) => i + 1);
    final months = [
      {'val': 1, 'name': 'Jan'},
      {'val': 2, 'name': 'Feb'},
      {'val': 3, 'name': 'Mar'},
      {'val': 4, 'name': 'Apr'},
      {'val': 5, 'name': 'May'},
      {'val': 6, 'name': 'Jun'},
      {'val': 7, 'name': 'Jul'},
      {'val': 8, 'name': 'Aug'},
      {'val': 9, 'name': 'Sep'},
      {'val': 10, 'name': 'Oct'},
      {'val': 11, 'name': 'Nov'},
      {'val': 12, 'name': 'Dec'},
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
                TextSpan(text: "Let's start with\n"),
                TextSpan(
                  text: 'the basics',
                  style: TextStyle(color: AppColors.lovyOrange),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Add some basic info to create your profile.',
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
              'Your name',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.lovyText,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          TextFormField(
            controller: _nameController,
            maxLength: 50,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.lovyText,
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Enter your name',
              hintStyle: const TextStyle(
                color: Color(0xFFA59A94),
                fontWeight: FontWeight.w400,
              ),
              prefixIcon: const Icon(
                Icons.person_outline_rounded,
                color: AppColors.lovyMuted,
                size: 22,
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 16,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                borderSide: const BorderSide(color: AppColors.lovyBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                borderSide: const BorderSide(color: AppColors.lovyBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                borderSide: const BorderSide(
                  color: AppColors.lovyOrange,
                  width: 1.6,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Birthday',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.lovyText,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                flex: 4,
                child: _buildDropdownContainer(
                  icon: Icons.calendar_today_outlined,
                  hint: 'DD',
                  value: widget.draft.birthDay?.toString().padLeft(2, '0'),
                  items: days.map((d) => d.toString().padLeft(2, '0')).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      widget.onDraftUpdated(() {
                        widget.draft.birthDay = int.tryParse(val);
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 4,
                child: _buildDropdownContainer(
                  hint: 'MM',
                  value: widget.draft.birthMonth != null
                      ? months.firstWhere(
                              (m) => m['val'] == widget.draft.birthMonth,
                            )['name']
                            as String
                      : null,
                  items: months.map((m) => m['name'] as String).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      final mObj = months.firstWhere((m) => m['name'] == val);
                      widget.onDraftUpdated(() {
                        widget.draft.birthMonth = mObj['val'] as int;
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 4,
                child: _buildDropdownContainer(
                  hint: 'YYYY',
                  value: widget.draft.birthYear?.toString(),
                  items: years.map((y) => y.toString()).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      widget.onDraftUpdated(() {
                        widget.draft.birthYear = int.tryParse(val);
                      });
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              "Your birthday won't be shown, only your age.",
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.lovyMuted),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Gender',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.lovyText,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: _buildGenderCard(
                  title: 'Man',
                  isSelected: widget.draft.gender == 'Man',
                  icon: Icons.person_outline_rounded,
                  onTap: () {
                    widget.onDraftUpdated(() {
                      widget.draft.gender = 'Man';
                      widget.draft.customGender = null;
                    });
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _buildGenderCard(
                  title: 'Woman',
                  isSelected: widget.draft.gender == 'Woman',
                  icon: Icons.person_outline_rounded,
                  onTap: () {
                    widget.onDraftUpdated(() {
                      widget.draft.gender = 'Woman';
                      widget.draft.customGender = null;
                    });
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _buildGenderCard(
                  title:
                      widget.draft.gender == 'More' &&
                          widget.draft.customGender != null
                      ? widget.draft.customGender!
                      : 'More\noptions',
                  isSelected: widget.draft.gender == 'More',
                  icon: Icons.person_add_alt_1_outlined,
                  onTap: _openMoreGenders,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF0E6),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_outline_rounded,
                  size: 14,
                  color: AppColors.lovyOrange,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'We respect your privacy and keep your information safe.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.lovyMuted,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ),
    );
  }

  Widget _buildDropdownContainer({
    IconData? icon,
    required String hint,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: value != null ? AppColors.lovyOrange : AppColors.lovyBorder,
          width: value != null ? 1.4 : 1.0,
        ),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: AppColors.lovyMuted),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                hint: Text(
                  hint,
                  style: const TextStyle(
                    color: Color(0xFFA59A94),
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.lovyMuted,
                  size: 20,
                ),
                items: items
                    .map(
                      (item) => DropdownMenuItem<String>(
                        value: item,
                        child: Text(
                          item,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.lovyText,
                          ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGenderCard({
    required String title,
    required bool isSelected,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        height: 100,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFFF7F2) : Colors.white,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(
            color: isSelected ? AppColors.lovyOrange : AppColors.lovyBorder,
            width: isSelected ? 1.6 : 1.0,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 26,
              color: isSelected ? AppColors.lovyOrange : AppColors.lovyMuted,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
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
