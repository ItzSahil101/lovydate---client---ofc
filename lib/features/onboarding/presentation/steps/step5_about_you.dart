import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../models/profile_draft.dart';

class Step5AboutYou extends StatefulWidget {
  final ProfileDraft draft;
  final ValueChanged<VoidCallback> onDraftUpdated;

  const Step5AboutYou({
    super.key,
    required this.draft,
    required this.onDraftUpdated,
  });

  @override
  State<Step5AboutYou> createState() => _Step5AboutYouState();
}

class _Step5AboutYouState extends State<Step5AboutYou> {
  late final TextEditingController _bioController;
  late final TextEditingController _occupationController;
  int _feet = 5;
  int _inches = 9;
  bool _hasSetHeight = false;

  final List<String> _smokingOptions = const [
    'Non-smoker',
    'Social smoker',
    'Regular smoker',
    'Trying to quit',
  ];

  final List<String> _drinkingOptions = const [
    'Non-drinker',
    'Social drinker',
    'Regular drinker',
    'Sober',
  ];

  @override
  void initState() {
    super.initState();
    _bioController = TextEditingController(text: widget.draft.bio);
    _occupationController = TextEditingController(text: widget.draft.occupation);

    if (widget.draft.heightCm > 0) {
      _hasSetHeight = true;
      _feet = widget.draft.heightFeet > 0 ? widget.draft.heightFeet : 5;
      _inches = widget.draft.heightInches;
    }

    _bioController.addListener(() {
      widget.onDraftUpdated(() {
        widget.draft.bio = _bioController.text;
      });
    });

    _occupationController.addListener(() {
      widget.onDraftUpdated(() {
        widget.draft.occupation = _occupationController.text.trim();
      });
    });
  }

  @override
  void dispose() {
    _bioController.dispose();
    _occupationController.dispose();
    super.dispose();
  }

  void _showHeightPicker() {
    int tempFeet = _hasSetHeight ? _feet : 5;
    int tempInches = _hasSetHeight ? _inches : 9;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Material(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6CDC7),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Select Height',
                  style: GoogleFonts.fredoka(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lovyText,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Feet selector
                    Column(
                      children: [
                        const Text(
                          'Feet',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.lovyMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFBF6F2),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFEADBCE)),
                          ),
                          child: DropdownButton<int>(
                            value: tempFeet,
                            underline: const SizedBox(),
                            icon: const Icon(Icons.arrow_drop_down_rounded, color: AppColors.lovyOrange),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.lovyText,
                            ),
                            items: [3, 4, 5, 6, 7].map((f) {
                              return DropdownMenuItem(
                                value: f,
                                child: Text('$f ft'),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setModalState(() => tempFeet = val);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 24),
                    // Inches selector
                    Column(
                      children: [
                        const Text(
                          'Inches',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.lovyMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFBF6F2),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFEADBCE)),
                          ),
                          child: DropdownButton<int>(
                            value: tempInches,
                            underline: const SizedBox(),
                            icon: const Icon(Icons.arrow_drop_down_rounded, color: AppColors.lovyOrange),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.lovyText,
                            ),
                            items: List.generate(12, (i) => i).map((inch) {
                              return DropdownMenuItem(
                                value: inch,
                                child: Text('$inch in'),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setModalState(() => tempInches = val);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      setState(() {
                        _feet = tempFeet;
                        _inches = tempInches;
                        _hasSetHeight = true;
                      });
                      widget.onDraftUpdated(() {
                        widget.draft.setHeightFromFeetInches(tempFeet, tempInches);
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.lovyOrange,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Confirm Height',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, {bool isOptional = true}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.lovyText,
            letterSpacing: 0.8,
          ),
        ),
        if (isOptional)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFEFE8E3),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              'OPTIONAL',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.lovyMuted,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final charCount = _bioController.text.length;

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
                TextSpan(text: 'Make your profile\n'),
                TextSpan(
                  text: 'yours',
                  style: TextStyle(color: AppColors.lovyOrange),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Give people a glimpse of who you are.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.lovyMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // ABOUT ME BIO
          _buildSectionHeader('ABOUT ME'),
          const SizedBox(height: AppSpacing.sm),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.all(
                color: charCount > 0
                    ? AppColors.lovyOrange
                    : AppColors.lovyBorder,
                width: charCount > 0 ? 1.4 : 1.0,
              ),
            ),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                TextField(
                  controller: _bioController,
                  maxLength: 300,
                  maxLines: 5,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.45,
                    color: AppColors.lovyText,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: const InputDecoration(
                    hintText:
                        'Tell people a little about yourself...\n\ne.g., Weekend hikes, good coffee and probably too many movies.',
                    hintStyle: TextStyle(
                      color: Color(0xFFA59A94),
                      fontSize: 14.5,
                      height: 1.4,
                      fontWeight: FontWeight.w400,
                    ),
                    counterText: '',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.bottomRight,
                  child: Text(
                    '$charCount / 300',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: charCount >= 280
                          ? const Color(0xFFE53935)
                          : AppColors.lovyMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // HEIGHT SELECTOR (IN FT & IN)
          _buildSectionHeader('HEIGHT'),
          const SizedBox(height: AppSpacing.sm),
          InkWell(
            onTap: _showHeightPicker,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                border: Border.all(
                  color: _hasSetHeight
                      ? AppColors.lovyOrange
                      : AppColors.lovyBorder,
                  width: _hasSetHeight ? 1.4 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.straighten_rounded,
                    color: AppColors.lovyOrange,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _hasSetHeight
                          ? '$_feet\' $_inches" (${((_feet * 12 + _inches) * 2.54).round()} cm)'
                          : 'Add your height',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: _hasSetHeight
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: _hasSetHeight
                            ? AppColors.lovyText
                            : const Color(0xFFA59A94),
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.lovyMuted,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // SMOKING
          _buildSectionHeader('SMOKING HABITS'),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _smokingOptions.map((opt) {
              final isSelected = widget.draft.smoking == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSelected,
                onSelected: (sel) {
                  widget.onDraftUpdated(() {
                    widget.draft.smoking = sel ? opt : '';
                  });
                },
                selectedColor: const Color(0xFFFFEADB),
                backgroundColor: const Color(0xFFFBF6F2),
                labelStyle: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? AppColors.lovyOrange : AppColors.lovyText,
                ),
                side: BorderSide(
                  color: isSelected
                      ? AppColors.lovyOrange
                      : const Color(0xFFEADBCE),
                  width: isSelected ? 1.4 : 1.0,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),

          // DRINKING
          _buildSectionHeader('DRINKING HABITS'),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _drinkingOptions.map((opt) {
              final isSelected = widget.draft.drinking == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSelected,
                onSelected: (sel) {
                  widget.onDraftUpdated(() {
                    widget.draft.drinking = sel ? opt : '';
                  });
                },
                selectedColor: const Color(0xFFFFEADB),
                backgroundColor: const Color(0xFFFBF6F2),
                labelStyle: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? AppColors.lovyOrange : AppColors.lovyText,
                ),
                side: BorderSide(
                  color: isSelected
                      ? AppColors.lovyOrange
                      : const Color(0xFFEADBCE),
                  width: isSelected ? 1.4 : 1.0,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}
