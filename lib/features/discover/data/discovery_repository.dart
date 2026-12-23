import '../../../core/network/api_client.dart';
import '../models/discovery_candidate.dart';
import '../models/discovery_filters.dart';

class LikeResult {
  final bool isSuccess;
  final bool isMatch;
  final String? conversationId;
  final String? matchId;
  final String? errorMessage;

  const LikeResult({
    required this.isSuccess,
    this.isMatch = false,
    this.conversationId,
    this.matchId,
    this.errorMessage,
  });
}

class DiscoveryRepository {
  final ApiClient _apiClient;

  DiscoveryRepository({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  Future<List<DiscoveryCandidate>> fetchFeed({
    DiscoveryFilters? filters,
  }) async {
    try {
      final queryParams = filters?.toQueryParams();
      final response = await _apiClient.get(
        '/discovery/feed',
        queryParams: queryParams,
      );
      if (response.isSuccess && response.data != null) {
        final data = response.data;
        List<dynamic> items = [];
        if (data is Map<String, dynamic> && data['items'] is List) {
          items = data['items'] as List<dynamic>;
        } else if (data is List) {
          items = data;
        }

        final candidates = <DiscoveryCandidate>[];
        for (final item in items) {
          if (item is! Map) continue;
          try {
            candidates.add(
              DiscoveryCandidate.fromJson(Map<String, dynamic>.from(item)),
            );
          } catch (_) {
            // A malformed profile must not hide every valid profile in the feed.
          }
        }

        if (filters != null && filters.verifiedOnly) {
          return candidates.where((c) => c.isVerified).toList();
        }
        return candidates;
      }
    } catch (_) {}
    return [];
  }

  Future<LikeResult> sendLike(String candidateId) async {
    try {
      final response = await _apiClient.post(
        '/likes',
        body: {'targetUserId': candidateId, 'source': 'discover'},
      );
      if (response.isSuccess && response.data is Map) {
        final isMatch = response.data['isMatch'] == true;
        final convId = response.data['match'] is Map
            ? response.data['match']['conversationId']?.toString()
            : null;
        final mId = response.data['match'] is Map
            ? response.data['match']['id']?.toString()
            : null;
        return LikeResult(
          isSuccess: true,
          isMatch: isMatch,
          conversationId: convId,
          matchId: mId,
        );
      }
      return LikeResult(
        isSuccess: response.isSuccess,
        errorMessage: response.errorMessage,
      );
    } catch (error) {
      return LikeResult(isSuccess: false, errorMessage: error.toString());
    }
  }

  Future<ApiResponse<dynamic>> sendPass(String candidateId) async {
    try {
      return await _apiClient.post(
        '/likes/pass',
        body: {'targetUserId': candidateId, 'source': 'discover'},
      );
    } catch (error) {
      return ApiResponse(isSuccess: false, errorMessage: error.toString());
    }
  }

  Future<ApiResponse<dynamic>> undoLatestAction() async {
    try {
      return await _apiClient.post('/likes/undo');
    } catch (error) {
      return ApiResponse(isSuccess: false, errorMessage: error.toString());
    }
  }

  Future<List<DiscoveryCandidate>> resetFeed({int limit = 20}) async {
    try {
      final response = await _apiClient.post(
        '/discovery/reset',
        body: {'limit': limit},
      );

      if (!response.isSuccess || response.data == null) return [];

      final data = response.data;
      final items = data is Map<String, dynamic> && data['items'] is List
          ? data['items'] as List<dynamic>
          : data is List
          ? data
          : <dynamic>[];

      return items
          .whereType<Map>()
          .map((item) {
            try {
              return DiscoveryCandidate.fromJson(
                Map<String, dynamic>.from(item),
              );
            } catch (_) {
              return null;
            }
          })
          .whereType<DiscoveryCandidate>()
          .toList();
    } catch (_) {
      return [];
    }
  }
}
