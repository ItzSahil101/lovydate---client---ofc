class ProfileDraft {
  String name;
  int? birthDay;
  int? birthMonth;
  int? birthYear;
  String? gender;
  String? customGender;
  List<String> interestedIn;
  String? relationshipGoal;
  List<String> photos;
  List<String> interests;
  String bio;
  String occupation;
  int heightCm;
  String smoking;
  String drinking;
  String pets;
  double minAge;
  double maxAge;
  double maxDistanceKm;
  bool expandPreferences;

  ProfileDraft({
    this.name = '',
    this.birthDay,
    this.birthMonth,
    this.birthYear,
    this.gender,
    this.customGender,
    List<String>? interestedIn,
    this.relationshipGoal,
    List<String>? photos,
    List<String>? interests,
    this.bio = '',
    this.occupation = '',
    this.heightCm = 0,
    this.smoking = '',
    this.drinking = '',
    this.pets = '',
    this.minAge = 21,
    this.maxAge = 32,
    this.maxDistanceKm = 25,
    this.expandPreferences = false,
  }) : interestedIn = interestedIn ?? [],
       photos = photos ?? [],
       interests = interests ?? [];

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

  void setHeightFromFeetInches(int feet, int inches) {
    if (feet <= 0 && inches <= 0) {
      heightCm = 0;
    } else {
      final totalInches = (feet * 12) + inches;
      heightCm = (totalInches * 2.54).round();
    }
  }

  String get heightFormatted {
    if (heightCm <= 0) return '';
    return "$heightFeet' $heightInches\"";
  }

  bool get isBasicInfoValid {
    if (name.trim().isEmpty) return false;
    if (birthDay == null || birthMonth == null || birthYear == null) {
      return false;
    }
    if (gender == null) return false;

    final now = DateTime.now();
    try {
      final dob = DateTime(birthYear!, birthMonth!, birthDay!);
      int age = now.year - dob.year;
      if (now.month < dob.month ||
          (now.month == dob.month && now.day < dob.day)) {
        age--;
      }
      return age >= 18;
    } catch (_) {
      return false;
    }
  }

  bool get isDatingPreferencesValid {
    return interestedIn.isNotEmpty && relationshipGoal != null;
  }

  bool get isPhotosValid {
    return photos.length >= 2 && photos.length <= 6;
  }

  bool get isInterestsValid {
    return interests.length >= 3 && interests.length <= 8;
  }

  int? get calculatedAge {
    if (birthDay == null || birthMonth == null || birthYear == null) {
      return null;
    }
    try {
      final now = DateTime.now();
      final dob = DateTime(birthYear!, birthMonth!, birthDay!);
      int age = now.year - dob.year;
      if (now.month < dob.month ||
          (now.month == dob.month && now.day < dob.day)) {
        age--;
      }
      return age;
    } catch (_) {
      return null;
    }
  }
}
