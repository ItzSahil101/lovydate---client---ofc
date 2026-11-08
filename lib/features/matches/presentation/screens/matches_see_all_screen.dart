import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../profile/models/user_profile.dart';
import '../../../profile/presentation/screens/user_profile_detail_screen.dart';
import '../../models/match_candidate.dart';
import '../../../compatibility/presentation/widgets/compatibility_badge.dart';
import 'package:cached_network_image/cached_network_image.dart';

class MatchesSeeAllScreen extends StatefulWidget {
  final String title;
  final List<MatchCandidate> candidates;
  final ProfileRepository? profileRepository;

  const MatchesSeeAllScreen({
    super.key,
    required this.title,
    required this.candidates,
    this.profileRepository,
  });

  @override
  State<MatchesSeeAllScreen> createState() => _MatchesSeeAllScreenState();
}

class _MatchesSeeAllScreenState extends State<MatchesSeeAllScreen> {
  late List<MatchCandidate> _candidates;

  @override
  void initState() {
    super.initState();
    _candidates = List.from(widget.candidates);
  }

  void _openCandidateProfile(MatchCandidate candidate) async {
    final repo = widget.profileRepository ?? ProfileRepository();
    final profile = await repo.fetchUserProfile(candidate.userId);
    if (!mounted) return;
    final targetProfile =
        profile ??
        UserProfile(
          id: candidate.userId,
          displayName: candidate.displayName,
          age: candidate.age,
          city: candidate.city,
          bio: '',
          photos: candidate.photoUrl.isNotEmpty ? [candidate.photoUrl] : [],
        );

    final result = await UserProfileDetailScreen.show(context, targetProfile);
    if (!mounted) return;
    final isDismissed =
        result == true ||
        (result is Map &&
            (result['action'] == 'block' ||
                result['action'] == 'dislike' ||
                result['action'] == 'pass'));
    if (isDismissed) {
      setState(() {
        _candidates.removeWhere((c) => c.userId == candidate.userId);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.lovyText,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.title,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.lovyText,
          ),
        ),
        centerTitle: true,
      ),
      body: _candidates.isEmpty
          ? Center(
              child: Text(
                'No profiles found',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  color: AppColors.lovyMuted,
                ),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(AppSpacing.lg),
              physics: const BouncingScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                childAspectRatio: 0.75,
              ),
              itemCount: _candidates.length,
              itemBuilder: (ctx, idx) {
                final candidate = _candidates[idx];
                final resolvedUrl = ApiConfig.resolveImageUrl(
                  candidate.photoUrl,
                );
                return GestureDetector(
                  onTap: () => _openCandidateProfile(candidate),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (resolvedUrl.isNotEmpty)
                            CachedNetworkImage(
                              imageUrl: resolvedUrl,
                              fit: BoxFit.cover,
                              memCacheWidth: 480,
                              fadeInDuration: const Duration(milliseconds: 150),
                              placeholder: (_, _) => Container(
                                color: const Color(0xFFF3EDE8),
                                child: const Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Color(0xFFFF6A2A),
                                    ),
                                  ),
                                ),
                              ),
                              errorWidget: (_, _, _) => Container(
                                color: const Color(0xFFF3EDE8),
                                child: const Icon(
                                  Icons.person,
                                  size: 40,
                                  color: Colors.grey,
                                ),
                              ),
                            )
                          else
                            Container(
                              color: const Color(0xFFF3EDE8),
                              child: const Icon(
                                Icons.person,
                                size: 40,
                                color: Colors.grey,
                              ),
                            ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.8),
                                ],
                                stops: const [0.55, 1.0],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 12,
                            right: 12,
                            bottom: 12,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        candidate.age > 0
                                            ? '${candidate.displayName}, ${candidate.age}'
                                            : candidate.displayName,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (candidate.isVerified) ...[
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.verified_rounded,
                                        color: Color(0xFFFF6A2A),
                                        size: 14,
                                      ),
                                    ],
                                  ],
                                ),
                                if (candidate.city.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    candidate.city,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11.5,
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                                if (candidate.compatibility?.isAvailable ==
                                    true) ...[
                                  const SizedBox(height: 4),
                                  CompatibilityBadge(
                                    result: candidate.compatibility,
                                    compact: true,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
