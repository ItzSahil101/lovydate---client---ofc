import '../../../../core/network/api_config.dart';

class DiscoveryPhoto {
  final String url;
  final String previewUrl;
  final String lqipUrl;

  const DiscoveryPhoto({
    required this.url,
    this.previewUrl = '',
    this.lqipUrl = '',
  });

  factory DiscoveryPhoto.fromJson(dynamic value) {
    if (value is Map) {
      return DiscoveryPhoto(
        url: ApiConfig.resolveImageUrl(value['url']?.toString()),
        previewUrl: ApiConfig.resolveImageUrl(value['previewUrl']?.toString()),
        lqipUrl: ApiConfig.resolveImageUrl(value['lqipUrl']?.toString()),
      );
    }

    return DiscoveryPhoto(url: ApiConfig.resolveImageUrl(value?.toString()));
  }
}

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
  final List<DiscoveryPhoto> photoAssets;
  final List<String> interests;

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
    this.photoAssets = const [],
    required this.interests,
  });

  factory DiscoveryCandidate.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photos'] as List<dynamic>? ?? [];
    final photoAssets = rawPhotos
        .map(DiscoveryPhoto.fromJson)
        .where((photo) => photo.url.isNotEmpty)
        .toList();
    final photoUrls = photoAssets.map((photo) => photo.url).toList();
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
      photoAssets: photoAssets,
      interests: interestNames,
    );
  }
}
