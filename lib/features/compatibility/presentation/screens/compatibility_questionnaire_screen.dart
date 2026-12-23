import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/lovy_primary_button.dart';
import '../../data/compatibility_repository.dart';

class CompatibilityQuestionnaireScreen extends StatefulWidget {
  const CompatibilityQuestionnaireScreen({super.key});

  @override
  State<CompatibilityQuestionnaireScreen> createState() =>
      _CompatibilityQuestionnaireScreenState();
}

class _CompatibilityQuestionnaireScreenState
    extends State<CompatibilityQuestionnaireScreen> {
  final CompatibilityRepository _repository = CompatibilityRepository();

  List<CompatibilityQuestion> _questions = [];
  Map<int, String> _answers = {};

  int _currentIndex = 0;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadQuestionnaire();
  }

  Future<void> _loadQuestionnaire() async {
    try {
      final results = await Future.wait([
        _repository.getQuestions(),
        _repository.getMyAnswers(),
      ]);

      if (!mounted) return;

      setState(() {
        _questions = results[0] as List<CompatibilityQuestion>;
        final savedState = results[1] as CompatibilityAnswerState;
        _answers = Map<int, String>.from(savedState.answers);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  void _selectOption(String option) {
    final question = _questions[_currentIndex];
    setState(() => _answers[question.id] = option);
  }

  void _goBack() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _continue() async {
    if (_currentIndex < _questions.length - 1) {
      setState(() => _currentIndex++);
      return;
    }

    if (_answers.length != _questions.length) return;

    setState(() => _isSaving = true);

    try {
      final result = await _repository.saveAnswers(_answers);

      if (!mounted) return;

      if (!result.isComplete) {
        setState(() => _isSaving = false);
        _showMessage('Please complete all questions before continuing.');
        return;
      }

      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lovyBackground,
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.lovyOrange),
              )
            : _error != null
            ? _buildError()
            : _buildQuestionnaire(),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 48,
              color: AppColors.lovyMuted,
            ),
            const SizedBox(height: 16),
            Text(
              'Could not load your preferences',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppColors.lovyText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: AppColors.lovyMuted,
              ),
            ),
            const SizedBox(height: 24),
            TextButton(
              onPressed: _isSaving
                  ? null
                  : () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.lovyOrange,
                minimumSize: const Size(double.infinity, 44),
              ),
              child: const Text('Skip for now'),
            ),
            LovyPrimaryButton(
              text: 'Try Again',
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _error = null;
                });
                _loadQuestionnaire();
              },
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Go Back'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Skip for now'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuestionnaire() {
    if (_questions.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('No questions available.'),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Skip for now'),
            ),
          ],
        ),
      );
    }

    final question = _questions[_currentIndex];
    final selectedOption = _answers[question.id];
    final progress = (_currentIndex + 1) / _questions.length;
    final isLastQuestion = _currentIndex == _questions.length - 1;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Row(
            children: [
              IconButton(
                onPressed: _isSaving ? null : _goBack,
                icon: const Icon(Icons.arrow_back_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.lovyText,
                ),
              ),
              const Spacer(),
              Text(
                'GET TO KNOW ME',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                  color: AppColors.lovyOrange,
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Your compatibility profile',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.lovyMuted,
                    ),
                  ),
                  Text(
                    '${_currentIndex + 1}/${_questions.length}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.lovyOrange,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: AppColors.lovyBorder,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppColors.lovyOrange,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 34, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppColors.lovyOrange.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.favorite_rounded,
                    color: AppColors.lovyOrange,
                    size: 24,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  question.question,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 25,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                    color: AppColors.lovyText,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Choose the answer that feels most like you.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    height: 1.5,
                    color: AppColors.lovyMuted,
                  ),
                ),
                const SizedBox(height: 28),
                ...question.options.map((option) {
                  final isSelected = selectedOption == option;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: isSelected
                          ? AppColors.lovyOrange.withValues(alpha: 0.08)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(17),
                      child: InkWell(
                        onTap: _isSaving ? null : () => _selectOption(option),
                        borderRadius: BorderRadius.circular(17),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 19,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.lovyOrange
                                  : AppColors.lovyBorder,
                              width: isSelected ? 1.6 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  option,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 15,
                                    fontWeight: isSelected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: AppColors.lovyText,
                                  ),
                                ),
                              ),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                width: 23,
                                height: 23,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isSelected
                                      ? AppColors.lovyOrange
                                      : Colors.transparent,
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.lovyOrange
                                        : AppColors.lovyBorder,
                                    width: 1.5,
                                  ),
                                ),
                                child: isSelected
                                    ? const Icon(
                                        Icons.check_rounded,
                                        size: 15,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.lovyBorder)),
          ),
          child: Column(
            children: [
              TextButton(
                onPressed: _isSaving
                    ? null
                    : () => Navigator.of(context).pop(true),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.lovyOrange,
                  minimumSize: const Size(double.infinity, 44),
                ),
                child: const Text('Skip for now'),
              ),
              LovyPrimaryButton(
                text: _isSaving
                    ? 'Saving...'
                    : isLastQuestion
                    ? 'Save My Preferences'
                    : 'Continue',
                icon: isLastQuestion
                    ? Icons.check_rounded
                    : Icons.arrow_forward_rounded,
                isLoading: _isSaving,
                onPressed: selectedOption == null || _isSaving
                    ? null
                    : _continue,
              ),
              const SizedBox(height: 10),
              Text(
                '${_answers.length} of ${_questions.length} answered',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.lovyMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
