import '../../../core/network/api_client.dart';
import '../models/profile_draft.dart';

class OnboardingSaveResult {
  final bool isSuccess;
  final String? errorCode;

  const OnboardingSaveResult({required this.isSuccess, this.errorCode});

  factory OnboardingSaveResult.fromApi(ApiResponse<dynamic> response) =>
      OnboardingSaveResult(
        isSuccess: response.isSuccess,
        errorCode: response.errorCode,
      );
}

class OnboardingRepository {
  final ApiClient _apiClient;

  OnboardingRepository({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  Future<OnboardingSaveResult> saveBasicInfo(ProfileDraft draft) async {
    final dob =
        draft.birthYear != null &&
            draft.birthMonth != null &&
            draft.birthDay != null
        ? '${draft.birthYear}-${draft.birthMonth.toString().padLeft(2, '0')}-${draft.birthDay.toString().padLeft(2, '0')}'
        : null;
    if (dob == null) return const OnboardingSaveResult(isSuccess: false);

    final response = await _apiClient.patch(
      '/onboarding/basic-info',
      body: {
        'displayName': draft.name,
        'dateOfBirth': dob,
        'gender': draft.gender,
        if (draft.customGender != null) 'customGender': draft.customGender,
      },
    );
    return OnboardingSaveResult.fromApi(response);
  }

  Future<OnboardingSaveResult> savePreferences(ProfileDraft draft) async {
    if (draft.interestedIn.isEmpty || draft.relationshipGoal == null) {
      return const OnboardingSaveResult(isSuccess: false);
    }
    final response = await _apiClient.patch(
      '/onboarding/preferences',
      body: {
        'interestedIn': draft.interestedIn,
        'relationshipGoal': draft.relationshipGoal,
      },
    );
    return OnboardingSaveResult.fromApi(response);
  }

  Future<OnboardingSaveResult> savePhotos(ProfileDraft draft) async {
    if (draft.photos.length < 2) {
      return const OnboardingSaveResult(isSuccess: false);
    }
    final response = await _apiClient.patch(
      '/onboarding/photos',
      body: {'photos': draft.photos},
    );
    return OnboardingSaveResult.fromApi(response);
  }

  Future<OnboardingSaveResult> saveInterests(ProfileDraft draft) async {
    if (draft.interests.length < 3 || draft.interests.length > 8) {
      return const OnboardingSaveResult(isSuccess: false);
    }
    final response = await _apiClient.patch(
      '/onboarding/interests',
      body: {'interests': draft.interests},
    );
    return OnboardingSaveResult.fromApi(response);
  }

  Future<OnboardingSaveResult> saveAbout(ProfileDraft draft) async {
    final response = await _apiClient.patch(
      '/onboarding/about',
      body: {
        'bio': draft.bio,
        if (draft.occupation.isNotEmpty) 'occupation': draft.occupation,
        if (draft.heightCm > 0) 'heightCm': draft.heightCm,
        if (draft.smoking.isNotEmpty) 'smoking': draft.smoking,
        if (draft.drinking.isNotEmpty) 'drinking': draft.drinking,
        if (draft.pets.isNotEmpty) 'pets': draft.pets,
      },
    );
    return OnboardingSaveResult.fromApi(response);
  }

  Future<OnboardingSaveResult> saveDiscovery(ProfileDraft draft) async {
    final response = await _apiClient.patch(
      '/onboarding/discovery',
      body: {
        'minAge': draft.minAge.round(),
        'maxAge': draft.maxAge.round(),
        'maxDistanceMeters': (draft.maxDistanceKm * 1000).round(),
        'allowOutsidePreferences': draft.expandPreferences,
      },
    );
    return OnboardingSaveResult.fromApi(response);
  }

  Future<OnboardingSaveResult> completeOnboarding() async {
    final response = await _apiClient.post(
      '/onboarding/complete',
      idempotencyKey:
          'onboarding-complete-${DateTime.now().millisecondsSinceEpoch}',
    );
    return OnboardingSaveResult.fromApi(response);
  }

  Future<void> clearSession() => _apiClient.clearTokens();
}
