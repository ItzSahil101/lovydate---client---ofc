import '../../../../core/network/api_config.dart';
import '../../feed/models/feed_post.dart';

class UserProfile {
  final String id;
  final String displayName;
  final int age;
  final String dateOfBirth;
  final String gender;
  final String city;
  final String countryCode;
  final String bio;
  final List<String> photos;
  final List<String> interests;
  final List<FeedPost> posts;
  final int likesCount;
  final int matchesCount;
  final int conversationsCount;
  final String occupation;
  final int heightCm;
  final String smoking;
  final String drinking;
  final String pets;
  final int completionPercentage;
  final int? distanceKm;
  final bool isLiked;

  String get userId => id;

  const UserProfile({
    required this.id,
    required this.displayName,
    required this.age,
    this.dateOfBirth = '',
    this.gender = '',
    this.city = '',
    this.countryCode = '',
    this.bio = '',
    this.photos = const [],
    this.interests = const [],
    this.posts = const [],
    this.likesCount = 0,
    this.matchesCount = 0,
    this.conversationsCount = 0,
    this.occupation = '',
    this.heightCm = 0,
    this.smoking = '',
    this.drinking = '',
    this.pets = '',
    this.completionPercentage = 0,
    this.distanceKm,
    this.isLiked = false,
  });

  String get avatarUrl => photos.isNotEmpty ? photos.first : '';

  bool get hasLifestyleDetails =>
      occupation.trim().isNotEmpty ||
      heightCm > 0 ||
      smoking.trim().isNotEmpty ||
      drinking.trim().isNotEmpty ||
      pets.trim().isNotEmpty;

  int get heightFeet {
    if (heightCm <= 0) return 0;
    final totalInches = (heightCm / 2.54).round();
    return totalInches ~/ 12;
  }

  int get heightInches {
    if (heightCm <= 0) return 0;
    final totalInches = (heightCm / 2.54).round();
    return totalInches % 12;
  }

  String get heightFormatted {
    if (heightCm <= 0) return '';
    final ft = heightFeet;
    final inch = heightInches;
    return "$ft' $inch\"";
  }

  String get genderFormatted {
    if (gender.isEmpty) return '';
    final g = gender.trim().toLowerCase();
    if (g == 'female') return 'Female';
    if (g == 'male') return 'Male';
    if (g == 'non_binary' || g == 'nonbinary' || g == 'non-binary') {
      return 'Non-Binary';
    }
    return gender[0].toUpperCase() + gender.substring(1);
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final parsedPhotos = <String>[];
    final rawPhotos = json['photos'];
    if (rawPhotos is List) {
      for (final photo in rawPhotos) {
        if (photo is String) {
          final resolved = ApiConfig.resolveImageUrl(photo);
          if (resolved.isNotEmpty) parsedPhotos.add(resolved);
        } else if (photo is Map && photo['url'] != null) {
          final resolved = ApiConfig.resolveImageUrl(photo['url'].toString());
          if (resolved.isNotEmpty) parsedPhotos.add(resolved);
        }
      }
    }

    final parsedInterests = <String>[];
    final rawInterests = json['interests'];
    if (rawInterests is List) {
      for (final interest in rawInterests) {
        if (interest is String) {
          parsedInterests.add(interest);
        } else if (interest is Map && interest['name'] != null) {
          parsedInterests.add(interest['name'].toString());
        }
      }
    }

    final parsedPosts = <FeedPost>[];
    final rawPosts = json['posts'];
    if (rawPosts is List) {
      for (final post in rawPosts) {
        if (post is Map<String, dynamic>) {
          parsedPosts.add(FeedPost.fromJson(post));
        }
      }
    }

    return UserProfile(
      id: json['userId']?.toString() ?? json['id']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? '',
      age: _asInt(json['age']),
      dateOfBirth: _dateOnly(json['dateOfBirth']),
      gender: json['gender']?.toString() ?? '',
      city: json['city']?.toString() ?? '',
      countryCode: json['countryCode']?.toString() ?? '',
      bio: json['bio']?.toString() ?? '',
      photos: parsedPhotos,
      interests: parsedInterests,
      posts: parsedPosts,
      likesCount: _asInt(json['likesCount']),
      matchesCount: _asInt(json['matchesCount']),
      conversationsCount: _asInt(json['conversationsCount']),
      occupation: json['occupation']?.toString() ?? '',
      heightCm: _asInt(json['heightCm']),
      smoking: json['smoking']?.toString() ?? '',
      drinking: json['drinking']?.toString() ?? '',
      pets: json['pets']?.toString() ?? '',
      completionPercentage: _calculateClientCompletion(
        displayName: json['displayName']?.toString() ?? '',
        dateOfBirth: _dateOnly(json['dateOfBirth']),
        age: _asInt(json['age']),
        gender: json['gender']?.toString() ?? '',
        city: json['city']?.toString() ?? '',
        photos: parsedPhotos,
        interests: parsedInterests,
        bio: json['bio']?.toString() ?? '',
        occupation: json['occupation']?.toString() ?? '',
        heightCm: _asInt(json['heightCm']),
        smoking: json['smoking']?.toString() ?? '',
        drinking: json['drinking']?.toString() ?? '',
        pets: json['pets']?.toString() ?? '',
        backendScore: _asInt(json['completionPercentage']),
      ),
      distanceKm: json['distanceKm'] is int
          ? json['distanceKm']
          : int.tryParse(json['distanceKm']?.toString() ?? ''),
    );
  }

  static int _calculateClientCompletion({
    required String displayName,
    required String dateOfBirth,
    required int age,
    required String gender,
    required String city,
    required List<String> photos,
    required List<String> interests,
    required String bio,
    required String occupation,
    required int heightCm,
    required String smoking,
    required String drinking,
    required String pets,
    required int backendScore,
  }) {
    if (backendScore >= 100) return 100;
    int score = 0;
    if (displayName.isNotEmpty) score += 15;
    if (dateOfBirth.isNotEmpty || age > 0) score += 15;
    if (gender.isNotEmpty) score += 10;
    if (city.isNotEmpty) score += 10;
    if (photos.length >= 2) {
      score += 20;
    } else if (photos.length == 1) {
      score += 10;
    }
    if (interests.length >= 3) score += 10;
    if (bio.trim().isNotEmpty) score += 10;
    if (occupation.isNotEmpty ||
        heightCm > 0 ||
        smoking.isNotEmpty ||
        drinking.isNotEmpty ||
        pets.isNotEmpty) {
      score += 10;
    }
    if (score >= 80 &&
        photos.length >= 2 &&
        bio.trim().isNotEmpty &&
        interests.length >= 3) {
      score = 100;
    }
    return score.clamp(0, 100);
  }

  static int _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String _dateOnly(dynamic value) {
    if (value == null) return '';
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return '';
    return '${parsed.year.toString().padLeft(4, '0')}-'
        '${parsed.month.toString().padLeft(2, '0')}-'
        '${parsed.day.toString().padLeft(2, '0')}';
  }

  UserProfile copyWith({
    String? id,
    String? displayName,
    int? age,
    String? dateOfBirth,
    String? gender,
    String? city,
    String? countryCode,
    String? bio,
    List<String>? photos,
    List<String>? interests,
    List<FeedPost>? posts,
    int? likesCount,
    int? matchesCount,
    int? conversationsCount,
    String? occupation,
    int? heightCm,
    String? smoking,
    String? drinking,
    String? pets,
    int? completionPercentage,
  }) {
    return UserProfile(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      age: age ?? this.age,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      gender: gender ?? this.gender,
      city: city ?? this.city,
      countryCode: countryCode ?? this.countryCode,
      bio: bio ?? this.bio,
      photos: photos ?? this.photos,
      interests: interests ?? this.interests,
      posts: posts ?? this.posts,
      likesCount: likesCount ?? this.likesCount,
      matchesCount: matchesCount ?? this.matchesCount,
      conversationsCount: conversationsCount ?? this.conversationsCount,
      occupation: occupation ?? this.occupation,
      heightCm: heightCm ?? this.heightCm,
      smoking: smoking ?? this.smoking,
      drinking: drinking ?? this.drinking,
      pets: pets ?? this.pets,
      completionPercentage: completionPercentage ?? this.completionPercentage,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': id,
      'displayName': displayName,
      'age': age,
      'dateOfBirth': dateOfBirth,
      'gender': gender,
      'city': city,
      'countryCode': countryCode,
      'bio': bio,
      'photos': photos,
      'interests': interests,
      'posts': posts.map((p) => p.toJson()).toList(),
      'likesCount': likesCount,
      'matchesCount': matchesCount,
      'conversationsCount': conversationsCount,
      'occupation': occupation,
      'heightCm': heightCm,
      'smoking': smoking,
      'drinking': drinking,
      'pets': pets,
      'completionPercentage': completionPercentage,
    };
  }
}
