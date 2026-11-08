import '../../../core/network/api_config.dart';
import '../../compatibility/models/compatibility_result.dart';

class DiscoveryCandidate {
  final String id;
  final String displayName;
  final int age;
  final String? city;
  final int? distanceKm;
  final bool isVerified;
  final String? relationshipGoal;
  final String bio;
  final List<String> photos;
  final List<String> interests;
  final CompatibilityResult? compatibility;

  const DiscoveryCandidate({
    required this.id,
    required this.displayName,
    required this.age,
    this.city,
    this.distanceKm,
    this.isVerified = false,
    this.relationshipGoal,
    this.bio = '',
    required this.photos,
    required this.interests,
    this.compatibility,
  });

  factory DiscoveryCandidate.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photos'] as List<dynamic>? ?? [];
    final photoUrls = rawPhotos
        .map((p) {
          if (p is Map<String, dynamic>) {
            return ApiConfig.resolveImageUrl(p['url']?.toString());
          }
          return ApiConfig.resolveImageUrl(p.toString());
        })
        .where((s) => s.isNotEmpty)
        .toList();

    final rawInterests = json['interests'] as List<dynamic>? ?? [];
    final interestNames = rawInterests
        .map((i) {
          if (i is Map<String, dynamic>) {
            return i['name']?.toString() ?? '';
          }
          return i.toString();
        })
        .where((s) => s.isNotEmpty)
        .toList();

    return DiscoveryCandidate(
      id: json['id']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? '',
      age: json['age'] is int
          ? json['age'] as int
          : int.tryParse(json['age']?.toString() ?? '') ?? 0,
      city: json['city']?.toString(),
      distanceKm: json['distanceKm'] is int
          ? json['distanceKm'] as int
          : int.tryParse(json['distanceKm']?.toString() ?? ''),
      isVerified: json['isVerified'] == true,
      relationshipGoal: json['relationshipGoal']?.toString(),
      bio: json['bio']?.toString() ?? '',
      photos: photoUrls,
      interests: interestNames,
      compatibility: json['compatibility'] == null
          ? null
          : CompatibilityResult.fromJson(json['compatibility']),
    );
  }
}
