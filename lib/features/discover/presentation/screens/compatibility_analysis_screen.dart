import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/network/api_config.dart';
import '../../../compatibility/data/compatibility_repository.dart';
import '../../../profile/models/user_profile.dart';
import '../../models/discovery_candidate.dart';

class CompatibilityAnalysisScreen extends StatefulWidget {
  final UserProfile? myProfile;
  final DiscoveryCandidate candidate;
  final CompatibilityRepository repository;

  const CompatibilityAnalysisScreen({
    super.key,
    required this.myProfile,
    required this.candidate,
    required this.repository,
  });

  @override
  State<CompatibilityAnalysisScreen> createState() =>
      _CompatibilityAnalysisScreenState();
}

class _CompatibilityAnalysisScreenState
    extends State<CompatibilityAnalysisScreen>
    with TickerProviderStateMixin {
  static const Color orange = Color(0xFFFF572D);
  static const Color cream = Color(0xFFFFF8F2);
  static const Color ink = Color(0xFF302722);

  late final AnimationController _orbitController;
  late final AnimationController _scoreController;
  CompatibilityComparison? _result;
  bool _loading = true;
  String? _error;

  int get _score => _result?.score ?? 0;

  bool get _hasValidScore {
    final result = _result;
    return result != null &&
        result.isAvailable &&
        result.score != null &&
        result.score! >= 0 &&
        result.score! <= 100;
  }

  @override
  void initState() {
    super.initState();

    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat();

    _scoreController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    _loadCompatibility();
  }

  @override
  void dispose() {
    _orbitController.dispose();
    _scoreController.dispose();
    super.dispose();
  }

  Future<void> _loadCompatibility() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    _scoreController.reset();

    try {
      final result = await widget.repository.getCompatibility(
        widget.candidate.id,
      );

      if (!mounted) return;

      setState(() {
        _result = result;
        _loading = false;
      });

      if (_hasValidScore) {
        _scoreController.forward();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load the compatibility analysis.';
      });
    }
  }

  List<String> get _sharedInterests {
    final mine = widget.myProfile?.interests ?? const <String>[];
    final theirs = widget.candidate.interests;

    final otherNames = theirs.map((e) => e.trim().toLowerCase()).toSet();

    return mine
        .where(
          (e) =>
              e.trim().isNotEmpty &&
              otherNames.contains(e.trim().toLowerCase()),
        )
        .fold<List<String>>([], (list, item) {
          if (!list.any((e) => e.toLowerCase() == item.toLowerCase())) {
            list.add(item);
          }
          return list;
        });
  }

  Widget _photo(String? url, {required bool isMine}) {
    final resolved = url == null || url.isEmpty
        ? ''
        : ApiConfig.resolveImageUrl(url);

    return Container(
      width: 104,
      height: 104,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [Color(0xFFFFB36F), orange, Color(0xFFFFD5B8)],
        ),
        boxShadow: [
          BoxShadow(
            color: orange.withValues(alpha: 0.18),
            blurRadius: 22,
            spreadRadius: 2,
          ),
        ],
      ),
      child: ClipOval(
        child: resolved.isEmpty
            ? _photoFallback()
            : Image.network(
                resolved,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _photoFallback(),
              ),
      ),
    );
  }

  Widget _photoFallback() {
    return Container(
      color: const Color(0xFFFFE9DB),
      child: const Icon(Icons.person_rounded, size: 42, color: orange),
    );
  }

  Widget _profileLabel(String name, int age) {
    return Column(
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            color: ink,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (age > 0)
          Text(
            '$age years',
            style: GoogleFonts.plusJakartaSans(
              color: ink.withValues(alpha: 0.55),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
      ],
    );
  }

  Widget _buildProfiles() {
    final mine = widget.myProfile;
    final other = widget.candidate;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            children: [
              _photo(
                mine?.photos.isNotEmpty == true ? mine!.photos.first : null,
                isMine: true,
              ),
              const SizedBox(height: 10),
              _profileLabel(mine?.displayName ?? 'You', mine?.age ?? 0),
            ],
          ),
        ),
        SizedBox(
          width: 62,
          child: AnimatedBuilder(
            animation: _orbitController,
            builder: (context, child) {
              return Transform.rotate(
                angle: _orbitController.value * 2 * 3.14159,
                child: child,
              );
            },
            child: const Icon(
              Icons.auto_awesome_rounded,
              size: 30,
              color: orange,
            ),
          ),
        ),
        Expanded(
          child: Column(
            children: [
              _photo(
                other.photos.isNotEmpty ? other.photos.first : null,
                isMine: false,
              ),
              const SizedBox(height: 10),
              _profileLabel(other.displayName, other.age),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildScore() {
    return AnimatedBuilder(
      animation: _scoreController,
      builder: (context, child) {
        final progress = _scoreController.value;
        final displayedScore = (_score * progress).round();

        return SizedBox(
          width: 206,
          height: 206,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: 1,
                  strokeWidth: 11,
                  color: const Color(0xFFFFE5D6),
                ),
              ),
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: progress * (_score / 100),
                  strokeWidth: 11,
                  strokeCap: StrokeCap.round,
                  backgroundColor: Colors.transparent,
                  valueColor: const AlwaysStoppedAnimation<Color>(orange),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$displayedScore%',
                    style: GoogleFonts.fredoka(
                      fontSize: 54,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: orange,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'COMPATIBILITY',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w800,
                      color: ink.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sectionTitle(String title, {IconData? icon}) {
    return Row(
      children: [
        if (icon != null) ...[
          Icon(icon, color: orange, size: 19),
          const SizedBox(width: 8),
        ],
        Text(
          title,
          style: GoogleFonts.fredoka(
            fontSize: 19,
            fontWeight: FontWeight.w600,
            color: ink,
          ),
        ),
      ],
    );
  }

  Widget _buildFactor(String key, String label, IconData icon) {
    final raw = _result?.breakdown[key];
    if (raw is! Map) return const SizedBox.shrink();

    final factor = Map<String, dynamic>.from(raw);
    if (factor['available'] != true) return const SizedBox.shrink();

    final rawScore = factor['score'];
    if (rawScore is! num || rawScore < 0 || rawScore > 100) {
      return const SizedBox.shrink();
    }

    final score = rawScore.toInt();

    return Padding(
      padding: const EdgeInsets.only(top: 17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: orange, size: 17),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.plusJakartaSans(
                    color: ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '$score%',
                style: GoogleFonts.plusJakartaSans(
                  color: orange,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: score / 100,
              minHeight: 7,
              backgroundColor: const Color(0xFFFFE9DD),
              valueColor: const AlwaysStoppedAnimation<Color>(orange),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSharedInterests() {
    final interests = _sharedInterests;
    if (interests.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 22),
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: const Color(0xFFFFE7D9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Things you both like', icon: Icons.interests_rounded),
          const SizedBox(height: 13),
          Wrap(
            spacing: 8,
            runSpacing: 9,
            children: interests.map((interest) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1E9),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  interest,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFB94C2D),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomplete() {
    final result = _result!;
    final total = result.totalQuestions ?? 10;

    return _messageCard(
      icon: Icons.quiz_rounded,
      title: 'A little more to discover',
      message:
          'Both profiles need to complete the compatibility questions before we can calculate a meaningful score.',
      extra:
          'Your answers: ${result.youCompleted ?? 0}/$total\n'
          'Their answers: ${result.themCompleted ?? 0}/$total',
    );
  }

  Widget _messageCard({
    required IconData icon,
    required String title,
    required String message,
    String? extra,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFE7D9)),
      ),
      child: Column(
        children: [
          Icon(icon, color: orange, size: 34),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.fredoka(
              fontSize: 21,
              color: ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              height: 1.7,
              color: ink.withValues(alpha: 0.7),
            ),
          ),
          if (extra != null) ...[
            const SizedBox(height: 13),
            Text(
              extra,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                height: 1.8,
                fontWeight: FontWeight.w700,
                color: orange,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return Column(
      children: [
        const SizedBox(height: 26),
        AnimatedBuilder(
          animation: _orbitController,
          builder: (context, child) {
            return Transform.rotate(
              angle: _orbitController.value * 6.28318,
              child: child,
            );
          },
          child: Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: orange.withValues(alpha: 0.25),
                width: 2,
              ),
            ),
            child: const Center(
              child: Icon(Icons.science_rounded, size: 47, color: orange),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Analyzing your chemistry',
          style: GoogleFonts.fredoka(
            fontSize: 23,
            color: ink,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Comparing preferences, interests and connection goals...',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            height: 1.6,
            color: ink.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 20),
        const SizedBox(
          width: 120,
          child: LinearProgressIndicator(
            minHeight: 5,
            borderRadius: BorderRadius.all(Radius.circular(10)),
            backgroundColor: Color(0xFFFFE5D6),
            valueColor: AlwaysStoppedAnimation<Color>(orange),
          ),
        ),
      ],
    );
  }

  Widget _buildResultContent() {
    if (_loading) return _buildLoading();

    if (_error != null) {
      return _messageCard(
        icon: Icons.wifi_off_rounded,
        title: 'Analysis interrupted',
        message: _error!,
      );
    }

    if (_result == null) return const SizedBox.shrink();

    if (!_result!.isAvailable) {
      if (_result!.reason == 'QUESTIONNAIRE_INCOMPLETE') {
        return _buildIncomplete();
      }

      return _messageCard(
        icon: Icons.hourglass_empty_rounded,
        title: 'Not available yet',
        message: 'We cannot calculate this compatibility result right now.',
      );
    }

    if (!_hasValidScore) {
      return _messageCard(
        icon: Icons.info_outline_rounded,
        title: 'Score unavailable',
        message:
            'We could not read a valid compatibility score. Please try again.',
      );
    }

    return Column(
      children: [
        const SizedBox(height: 25),
        _buildScore(),
        const SizedBox(height: 12),
        Text(
          'A look at what you have in common',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            color: ink.withValues(alpha: 0.65),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 23),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(19),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(23),
            border: Border.all(color: const Color(0xFFFFE7D9)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle(
                'Your chemistry breakdown',
                icon: Icons.auto_awesome_rounded,
              ),
              _buildFactor(
                'questionnaire',
                'Personality',
                Icons.psychology_rounded,
              ),
              _buildFactor(
                'interests',
                'Shared interests',
                Icons.interests_rounded,
              ),
              _buildFactor('lifestyle', 'Lifestyle', Icons.spa_rounded),
              _buildFactor(
                'connectionGoals',
                'Connection goals',
                Icons.flag_rounded,
              ),
            ],
          ),
        ),
        _buildSharedInterests(),
        const SizedBox(height: 18),
        _messageCard(
          icon: Icons.lightbulb_outline_rounded,
          title: 'Keep discovering',
          message:
              'Shared interests and preferences can give you a starting point for a meaningful conversation. Get to know each other one step at a time.',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: cream,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFE9D9), cream, Color(0xFFFFF5EC)],
            stops: [0, 0.42, 1],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 5),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.8),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.science_rounded,
                        color: orange,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'LOVYDATE',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                        color: orange,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: ink),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 34),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: const Color(0xFFFFD8C4)),
                        ),
                        child: Text(
                          'âœ¦  COMPATIBILITY ANALYSIS  âœ¦',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 9,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w800,
                            color: orange,
                          ),
                        ),
                      ),
                      const SizedBox(height: 15),
                      Text(
                        'Discover your chemistry',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.fredoka(
                          fontSize: 30,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Two profiles. Shared interests. A new possibility.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: ink.withValues(alpha: 0.6),
                        ),
                      ),
                      const SizedBox(height: 27),
                      _buildProfiles(),
                      const SizedBox(height: 27),
                      _buildResultContent(),
                      if (_error != null ||
                          (!_loading && _result != null && !_hasValidScore))
                        Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton.icon(
                              onPressed: _loadCompatibility,
                              icon: const Icon(Icons.refresh_rounded),
                              label: Text(
                                'Try again',
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: orange,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
