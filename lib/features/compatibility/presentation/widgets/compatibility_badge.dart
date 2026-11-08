import 'package:flutter/material.dart';

import '../../models/compatibility_result.dart';

class CompatibilityBadge extends StatelessWidget {
  final CompatibilityResult? result;
  final bool compact;

  const CompatibilityBadge({
    super.key,
    required this.result,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final score = result?.score;

    if (result?.isAvailable != true || score == null) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 10,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFF6A2A).withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.favorite_rounded,
            color: Colors.white,
            size: compact ? 10 : 13,
          ),
          SizedBox(width: compact ? 3 : 5),
          Text(
            compact ? '$score% match' : '$score% compatible',
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 9 : 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
