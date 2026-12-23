import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/lovy_primary_button.dart';
import '../../../auth/auth_routes.dart';
import '../../../compatibility/presentation/screens/compatibility_questionnaire_screen.dart';
import '../../data/onboarding_repository.dart';
import '../../models/profile_draft.dart';
import '../steps/step1_basic_info.dart';
import '../steps/step2_dating_preferences.dart';
import '../steps/step3_photos.dart';
import '../steps/step4_interests.dart';
import '../steps/step5_about_you.dart';
import '../steps/step6_discovery_preferences.dart';
import '../widgets/onboarding_header.dart';

class ProfileOnboardingScreen extends StatefulWidget {
  final OnboardingRepository? onboardingRepository;
  final ProfileDraft? initialDraft;

  const ProfileOnboardingScreen({
    super.key,
    this.onboardingRepository,
    this.initialDraft,
  });

  @override
  State<ProfileOnboardingScreen> createState() =>
      _ProfileOnboardingScreenState();
}

class _ProfileOnboardingScreenState extends State<ProfileOnboardingScreen> {
  late final PageController _pageController;
  late final OnboardingRepository _onboardingRepo;
  late final ProfileDraft _draft;

  int _currentStepIndex = 0;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _onboardingRepo = widget.onboardingRepository ?? OnboardingRepository();
    _draft = widget.initialDraft ?? ProfileDraft();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onDraftUpdated(VoidCallback updateCallback) {
    setState(updateCallback);
  }

  bool get _isCurrentStepValid {
    switch (_currentStepIndex) {
      case 0:
        return _draft.isBasicInfoValid;
      case 1:
        return _draft.isDatingPreferencesValid;
      case 2:
        return _draft.isPhotosValid;
      case 3:
        return _draft.isInterestsValid;
      case 4:
        return true;
      case 5:
        return true;
      default:
        return false;
    }
  }

  Future<OnboardingSaveResult> _syncCurrentStepData() {
    switch (_currentStepIndex) {
      case 0:
        return _onboardingRepo.saveBasicInfo(_draft);
      case 1:
        return _onboardingRepo.savePreferences(_draft);
      case 2:
        return _onboardingRepo.savePhotos(_draft);
      case 3:
        return _onboardingRepo.saveInterests(_draft);
      case 4:
        return _onboardingRepo.saveAbout(_draft);
      case 5:
        return _onboardingRepo.saveDiscovery(_draft);
      default:
        return Future.value(const OnboardingSaveResult(isSuccess: false));
    }
  }

  bool _isRejectedSession(OnboardingSaveResult result) =>
      result.errorCode == 'SESSION_INVALID' ||
      result.errorCode == 'ACCOUNT_INACTIVE' ||
      result.errorCode == 'UNAUTHORIZED';

  Future<bool> _recoverRejectedSession(OnboardingSaveResult result) async {
    if (!_isRejectedSession(result)) return false;

    await _onboardingRepo.clearSession();

    if (!mounted) return true;

    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AuthRoutes.welcome, (route) => false);

    return true;
  }

  Future<void> _nextStep() async {
    setState(() => _isSubmitting = true);

    final result = await _syncCurrentStepData();

    if (!mounted) return;

    if (!result.isSuccess) {
      if (await _recoverRejectedSession(result)) return;
      if (!mounted) return;

      setState(() => _isSubmitting = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save this step. Please try again.'),
        ),
      );

      return;
    }

    await _advanceAfterCurrentStep();
  }

  Future<void> _skipCurrentStep() async {
    if (_currentStepIndex < 3 || _isSubmitting) return;

    setState(() => _isSubmitting = true);

    await _advanceAfterCurrentStep();
  }

  Future<void> _advanceAfterCurrentStep() async {
    if (_currentStepIndex < 5) {
      await _pageController.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOut,
      );

      if (mounted) {
        setState(() => _isSubmitting = false);
      }
      return;
    }

    final preferencesCompleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const CompatibilityQuestionnaireScreen(),
      ),
    );

    if (!mounted) return;

    if (preferencesCompleted == true) {
      await _finishOnboarding(alreadySubmitting: true);
    } else {
      setState(() => _isSubmitting = false);
    }
  }

  void _previousStep() {
    if (_currentStepIndex > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOut,
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _finishOnboarding({bool alreadySubmitting = false}) async {
    if (!alreadySubmitting) {
      setState(() => _isSubmitting = true);
    }

    try {
      final result = await _onboardingRepo.completeOnboarding();

      if (!mounted) return;

      if (result.isSuccess) {
        Navigator.of(
          context,
        ).pushReplacementNamed(AuthRoutes.locationPermission);
      } else if (await _recoverRejectedSession(result)) {
        return;
      } else {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not complete your profile. Please try again.'),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not complete your profile. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lovyBackground,
      body: SafeArea(
        child: Column(
          children: [
            OnboardingHeader(
              currentStep: _currentStepIndex + 1,
              totalSteps: 6,
              onBack: _previousStep,
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (index) {
                  setState(() => _currentStepIndex = index);
                },
                children: [
                  Step1BasicInfo(
                    draft: _draft,
                    onDraftUpdated: _onDraftUpdated,
                  ),
                  Step2DatingPreferences(
                    draft: _draft,
                    onDraftUpdated: _onDraftUpdated,
                  ),
                  Step3Photos(draft: _draft, onDraftUpdated: _onDraftUpdated),
                  Step4Interests(
                    draft: _draft,
                    onDraftUpdated: _onDraftUpdated,
                  ),
                  Step5AboutYou(draft: _draft, onDraftUpdated: _onDraftUpdated),
                  Step6DiscoveryPreferences(
                    draft: _draft,
                    onDraftUpdated: _onDraftUpdated,
                  ),
                ],
              ),
            ),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final bool isValid = _isCurrentStepValid;
    final bool isLastStep = _currentStepIndex == 5;
    final bool canSkip = _currentStepIndex >= 3;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.md,
      ),
      decoration: const BoxDecoration(color: AppColors.lovyBackground),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canSkip) ...[
              TextButton(
                onPressed: _isSubmitting ? null : _skipCurrentStep,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.lovyOrange,
                  minimumSize: const Size(double.infinity, 44),
                ),
                child: const Text(
                  'Skip for now',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 6),
            ],
            LovyPrimaryButton(
              text: isLastStep ? 'Start Discovering' : 'Continue',
              isLoading: _isSubmitting,
              onPressed: isValid && !_isSubmitting ? _nextStep : null,
            ),
          ],
        ),
      ),
    );
  }
}
