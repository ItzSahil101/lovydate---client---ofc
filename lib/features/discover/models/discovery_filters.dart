import 'package:flutter/material.dart';

class DiscoveryFilters {
  final String gender;
  final RangeValues ageRange;
  final double maxDistanceKm;
  final String? relationshipGoal;
  final bool verifiedOnly;

  const DiscoveryFilters({
    this.gender = 'Everyone',
    this.ageRange = const RangeValues(18, 45),
    this.maxDistanceKm = 50,
    this.relationshipGoal,
    this.verifiedOnly = false,
  });

  DiscoveryFilters copyWith({
    String? gender,
    RangeValues? ageRange,
    double? maxDistanceKm,
    String? relationshipGoal,
    bool? verifiedOnly,
  }) {
    return DiscoveryFilters(
      gender: gender ?? this.gender,
      ageRange: ageRange ?? this.ageRange,
      maxDistanceKm: maxDistanceKm ?? this.maxDistanceKm,
      relationshipGoal: relationshipGoal ?? this.relationshipGoal,
      verifiedOnly: verifiedOnly ?? this.verifiedOnly,
    );
  }

  Map<String, String> toQueryParams() {
    final params = <String, String>{};
    if (gender != 'Everyone') {
      params['gender'] = gender;
    }
    params['minAge'] = ageRange.start.round().toString();
    params['maxAge'] = ageRange.end.round().toString();
    params['maxDistanceKm'] = maxDistanceKm.round().toString();
    if (relationshipGoal != null && relationshipGoal!.isNotEmpty) {
      params['relationshipGoal'] = relationshipGoal!;
    }
    if (verifiedOnly) {
      params['verifiedOnly'] = 'true';
    }
    return params;
  }
}
