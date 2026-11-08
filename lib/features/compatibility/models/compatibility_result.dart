class CompatibilityResult {
  final bool isAvailable;
  final int? score;
  final String? reason;

  const CompatibilityResult({
    required this.isAvailable,
    this.score,
    this.reason,
  });

  factory CompatibilityResult.fromJson(dynamic value) {
    if (value is! Map) {
      return const CompatibilityResult(isAvailable: false);
    }

    final rawScore = value['score'];
    final parsedScore = rawScore is num
        ? rawScore.round()
        : int.tryParse(rawScore?.toString() ?? '');

    final available =
        value['isAvailable'] == true &&
        parsedScore != null &&
        parsedScore >= 0 &&
        parsedScore <= 100;

    return CompatibilityResult(
      isAvailable: available,
      score: available ? parsedScore : null,
      reason: value['reason']?.toString(),
    );
  }
}
