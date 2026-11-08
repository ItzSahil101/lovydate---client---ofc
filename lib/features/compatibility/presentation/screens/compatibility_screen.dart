import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/compatibility_repository.dart';

class CompatibilityScreen extends StatefulWidget {
  const CompatibilityScreen({super.key});

  @override
  State<CompatibilityScreen> createState() => _CompatibilityScreenState();
}

class _CompatibilityScreenState extends State<CompatibilityScreen> {
  final CompatibilityRepository _repository = CompatibilityRepository();

  List<Map<String, dynamic>> _questions = [];
  final Map<int, String> _answers = {};

  bool _loading = true;
  bool _loadFailed = false;
  int _currentIndex = 0;
  int _pendingSaves = 0;
  final Map<int, String> _failedAnswers = {};

  Future<void> _saveQueue = Future<void>.value();

  static const Color _orange = AppColors.lovyOrange;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });

    try {
      final results = await Future.wait([
        _repository.getQuestions(),
        _repository.getMyAnswers(),
      ]);

      final questionsResponse = results[0];
      final answersResponse = results[1];

      if (!questionsResponse.isSuccess || !answersResponse.isSuccess) {
        throw Exception('Unable to load compatibility questions.');
      }

      final questionData = questionsResponse.data;
      final answerData = answersResponse.data;

      final rawQuestions = questionData is Map
          ? questionData['questions']
          : null;

      final rawAnswers = answerData is Map ? answerData['answers'] : null;

      if (rawQuestions is! List || rawAnswers is! List) {
        throw Exception('Invalid compatibility response.');
      }

      final questions = rawQuestions
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      final answers = <int, String>{};

      for (final item in rawAnswers.whereType<Map>()) {
        final answer = Map<String, dynamic>.from(item);
        final id = answer['questionId'];
        final option = answer['selectedOption'];

        if (id is int && option is String) {
          answers[id] = option;
        }
      }

      if (!mounted) return;

      setState(() {
        _questions = questions;
        _answers
          ..clear()
          ..addAll(answers);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  void _selectAnswer(String option) {
    if (_currentIndex >= _questions.length) return;

    final question = _questions[_currentIndex];
    final questionId = question['id'] as int;

    setState(() {
      _answers[questionId] = option;
      _pendingSaves++;
    });

    _saveQueue = _saveQueue.then((_) async {
      try {
        final response = await _repository.saveAnswer(
          questionId: questionId,
          selectedOption: option,
        );

        if (mounted) {
          setState(() {
            if (_answers[questionId] != option) return;

            if (response.isSuccess) {
              _failedAnswers.remove(questionId);
            } else {
              _failedAnswers[questionId] = option;
            }
          });
        }
      } catch (_) {
        if (mounted && _answers[questionId] == option) {
          setState(() => _failedAnswers[questionId] = option);
        }
      } finally {
        if (mounted) {
          setState(() {
            _pendingSaves = (_pendingSaves - 1).clamp(0, 999);
          });
        }
      }
    });
  }

  void _next() {
    if (_currentIndex < _questions.length) {
      setState(() => _currentIndex++);
    }
  }

  void _back() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
    } else {
      Navigator.of(context).pop();
    }
  }

  void _editQuestion(int index) {
    setState(() => _currentIndex = index);
  }

  Future<void> _finish() async {
    await _saveQueue;

    if (!mounted) return;

    if (_failedAnswers.isNotEmpty) {
      final failedQuestionId = _failedAnswers.keys.first;
      final failedIndex = _questions.indexWhere(
        (question) => question['id'] == failedQuestionId,
      );

      if (failedIndex >= 0) {
        setState(() => _currentIndex = failedIndex);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This answer was not saved. Please select it again.'),
        ),
      );
      return;
    }

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lovyBackground,
      appBar: AppBar(
        backgroundColor: AppColors.lovyBackground,
        elevation: 0,
        leading: IconButton(
          onPressed: _back,
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppColors.lovyText,
        ),
        title: Text(
          'Get to Know Me',
          style: GoogleFonts.fredoka(
            color: AppColors.lovyText,
            fontSize: 21,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        actions: [
          if (!_loading && !_loadFailed && _questions.isNotEmpty)
            TextButton(
              onPressed: () => setState(() {
                _currentIndex = _questions.length;
              }),
              child: Text(
                'Review',
                style: GoogleFonts.plusJakartaSans(
                  color: _orange,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _orange))
          : _loadFailed
          ? _buildError()
          : _questions.isEmpty
          ? _buildError()
          : SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _currentIndex >= _questions.length
                          ? _buildReview()
                          : _buildQuestion(),
                    ),
                  ),
                  _buildBottomBar(),
                ],
              ),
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
              color: AppColors.lovyMuted,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              'Could not load your questions',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.lovyText,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.lovyMuted),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _loadData,
              style: FilledButton.styleFrom(backgroundColor: _orange),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuestion() {
    final question = _questions[_currentIndex];
    final questionId = question['id'] as int;
    final options = List<String>.from(question['options'] as List);
    final selected = _answers[questionId];

    return SingleChildScrollView(
      key: ValueKey('question_$questionId'),
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'QUESTION ${_currentIndex + 1} OF ${_questions.length}',
                style: GoogleFonts.plusJakartaSans(
                  color: AppColors.lovyMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                '${_answers.length}/${_questions.length} answered',
                style: GoogleFonts.plusJakartaSans(
                  color: _orange,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: (_currentIndex + 1) / _questions.length,
              minHeight: 7,
              backgroundColor: AppColors.lovyBorder,
              color: _orange,
            ),
          ),
          const SizedBox(height: 38),
          Container(
            height: 58,
            width: 58,
            decoration: BoxDecoration(
              color: const Color(0xFFFFE9DC),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(Icons.favorite_rounded, color: _orange, size: 29),
          ),
          const SizedBox(height: 24),
          Text(
            question['question'] as String,
            style: GoogleFonts.fredoka(
              fontSize: 28,
              height: 1.25,
              fontWeight: FontWeight.w600,
              color: AppColors.lovyText,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Choose the answer that feels most like you.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: AppColors.lovyMuted,
            ),
          ),
          const SizedBox(height: 28),
          ...options.map((option) => _buildOption(option, selected)),
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: () {
                setState(() => _currentIndex++);
              },
              child: Text(
                'Skip this question',
                style: GoogleFonts.plusJakartaSans(
                  color: AppColors.lovyMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOption(String option, String? selected) {
    final isSelected = option == selected;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: () => _selectAnswer(option),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 18),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFFFEEE5) : Colors.white,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: isSelected ? _orange : AppColors.lovyBorder,
              width: isSelected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  option,
                  style: GoogleFonts.plusJakartaSans(
                    color: AppColors.lovyText,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              Icon(
                isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: isSelected ? _orange : AppColors.lovyMuted,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReview() {
    return SingleChildScrollView(
      key: const ValueKey('review'),
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your answers',
            style: GoogleFonts.fredoka(
              fontSize: 29,
              fontWeight: FontWeight.w600,
              color: AppColors.lovyText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'You can change any answer whenever you want.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: AppColors.lovyMuted,
            ),
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: _answers.length / _questions.length,
              minHeight: 7,
              backgroundColor: AppColors.lovyBorder,
              color: _orange,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${_answers.length} of ${_questions.length} answered',
            style: GoogleFonts.plusJakartaSans(
              color: _orange,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 22),
          ...List.generate(_questions.length, (index) {
            final question = _questions[index];
            final id = question['id'] as int;
            final answer = _answers[id];

            return InkWell(
              onTap: () => _editQuestion(index),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 11),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.lovyBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'QUESTION ${index + 1}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              letterSpacing: 1,
                              color: AppColors.lovyMuted,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            question['question'] as String,
                            style: GoogleFonts.plusJakartaSans(
                              color: AppColors.lovyText,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            answer ?? 'Not answered',
                            style: GoogleFonts.plusJakartaSans(
                              color: answer == null
                                  ? AppColors.lovyMuted
                                  : _orange,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.edit_rounded,
                      color: AppColors.lovyMuted,
                      size: 19,
                    ),
                  ],
                ),
              ),
            );
          }),
          if (_answers.length < _questions.length)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0E7),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'You can finish later. Your saved answers will stay here, but compatibility comparisons require all questions to be answered.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  height: 1.5,
                  color: AppColors.lovyText,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    final isReview = _currentIndex >= _questions.length;
    final isComplete = _answers.length == _questions.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: AppColors.lovyBorder.withValues(alpha: 0.7)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_pendingSaves > 0)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: 13,
                    width: 13,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _orange,
                    ),
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Saving your answers...',
                    style: TextStyle(fontSize: 11, color: AppColors.lovyMuted),
                  ),
                ],
              ),
            )
          else if (_failedAnswers.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Some answers could not be saved. Re-select them to retry.',
                style: TextStyle(color: Colors.red, fontSize: 11),
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Your answers are saved automatically',
                style: TextStyle(fontSize: 11, color: AppColors.lovyMuted),
              ),
            ),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton(
              onPressed: isReview ? _finish : _next,
              style: FilledButton.styleFrom(
                backgroundColor: _orange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                isReview
                    ? (isComplete ? 'Finish' : 'Save and finish later')
                    : (_currentIndex == _questions.length - 1
                          ? 'Review answers'
                          : 'Continue'),
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
