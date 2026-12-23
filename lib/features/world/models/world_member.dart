class WorldMember {
  final String anonymousId;
  final String ageGroup;
  final Map<String, dynamic> hints;

  const WorldMember({
    required this.anonymousId,
    required this.ageGroup,
    this.hints = const {},
  });

  factory WorldMember.fromJson(Map<String, dynamic> json) {
    return WorldMember(
      anonymousId: json['anonymousId']?.toString() ?? '',
      ageGroup: json['ageGroup']?.toString() ?? '',
      hints: json['hints'] is Map
          ? Map<String, dynamic>.from(json['hints'])
          : const {},
    );
  }
}
