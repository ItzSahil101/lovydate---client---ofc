import '../../../../core/network/api_client.dart';

class CompatibilityRepository {
  final ApiClient _api;

  CompatibilityRepository({ApiClient? api}) : _api = api ?? ApiClient();

  Future<ApiResponse<dynamic>> getQuestions() {
    return _api.get('/compatibility/questions');
  }

  Future<ApiResponse<dynamic>> getMyAnswers() {
    return _api.get('/compatibility/me');
  }

  Future<ApiResponse<dynamic>> saveAnswer({
    required int questionId,
    required String selectedOption,
  }) {
    return _api.put(
      '/compatibility/me',
      body: {
        'answers': [
          {'questionId': questionId, 'selectedOption': selectedOption},
        ],
      },
    );
  }
}
