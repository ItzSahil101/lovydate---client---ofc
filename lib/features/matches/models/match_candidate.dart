import '../../../core/network/api_config.dart';
import '../../compatibility/models/compatibility_result.dart';

class MatchCandidate {
  final String userId;
  final String? matchId;
  final String displayName;
  final int age;
  final String city;
  final String countryCode;
  final String photoUrl;
  final bool isVerified;
  final bool isOnline;
  final String? conversationId;
  final String? createdAt;
  final CompatibilityResult? compatibility;

  const MatchCandidate({
    required this.userId,
    this.matchId,
    required this.displayName,
    this.age = 0,
    this.city = '',
    this.countryCode = '',
    this.photoUrl = '',
    this.isVerified = false,
    this.isOnline = false,
    this.conversationId,
    this.createdAt,
    this.compatibility,
  });

  factory MatchCandidate.fromJson(Map<String, dynamic> json) {
    return MatchCandidate(
      userId: json['userId']?.toString() ?? '',
      matchId: json['matchId']?.toString(),
      displayName: json['displayName']?.toString() ?? 'User',
      age: json['age'] is int
          ? json['age'] as int
          : int.tryParse(json['age']?.toString() ?? '') ?? 0,
      city: json['city']?.toString() ?? '',
      countryCode: json['countryCode']?.toString() ?? '',
      photoUrl: ApiConfig.resolveImageUrl(json['photoUrl']?.toString()),
      isVerified: json['isVerified'] == true,
      isOnline: json['isOnline'] == true,
      conversationId: json['conversationId']?.toString(),
      createdAt: json['createdAt']?.toString(),
      compatibility: json['compatibility'] == null
          ? null
          : CompatibilityResult.fromJson(json['compatibility']),
    );
  }
}

class MatchesSummary {
  final List<MatchCandidate> incomingLikes;
  final List<MatchCandidate> mutualMatches;
  final List<MatchCandidate> outgoingLikes;

  const MatchesSummary({
    this.incomingLikes = const [],
    this.mutualMatches = const [],
    this.outgoingLikes = const [],
  });

  factory MatchesSummary.fromJson(Map<String, dynamic> json) {
    final incoming = (json['incomingLikes'] as List? ?? [])
        .map((e) => MatchCandidate.fromJson(e as Map<String, dynamic>))
        .toList();
    final mutual = (json['mutualMatches'] as List? ?? [])
        .map((e) => MatchCandidate.fromJson(e as Map<String, dynamic>))
        .toList();
    final outgoing = (json['outgoingLikes'] as List? ?? [])
        .map((e) => MatchCandidate.fromJson(e as Map<String, dynamic>))
        .toList();

    return MatchesSummary(
      incomingLikes: incoming,
      mutualMatches: mutual,
      outgoingLikes: outgoing,
    );
  }
}
