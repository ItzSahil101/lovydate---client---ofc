import '../../../core/network/api_client.dart';
import '../models/match_candidate.dart';

class MatchesRepository {
  final ApiClient _apiClient;

  MatchesRepository({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  Future<MatchesSummary> fetchMatchesSummary() async {
    try {
      final response = await _apiClient.get('/matches/summary');
      if (response.isSuccess && response.data != null && response.data is Map<String, dynamic>) {
        return MatchesSummary.fromJson(response.data as Map<String, dynamic>);
      }
    } catch (_) {}
    return const MatchesSummary();
  }
}
