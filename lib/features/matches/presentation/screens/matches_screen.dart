import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../stories/data/stories_repository.dart';
import '../../../stories/models/story.dart';
import '../../../stories/presentation/screens/story_viewer_screen.dart';
import '../../../stories/presentation/widgets/animated_story_ring.dart';
import '../../../../core/services/app_events.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../auth/auth_routes.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../profile/models/user_profile.dart';
import '../../../profile/presentation/screens/user_profile_detail_screen.dart';
import '../../data/matches_repository.dart';
import '../../models/match_candidate.dart';
import 'matches_see_all_screen.dart';

class MatchesScreen extends StatefulWidget {
  final MatchesRepository? matchesRepository;
  final ProfileRepository? profileRepository;
  final bool isEmbedded;
  final Function(int)? onTabSelected;
  final bool isActive;

  const MatchesScreen({
    super.key,
    this.matchesRepository,
    this.profileRepository,
    this.isEmbedded = false,
    this.onTabSelected,
    this.isActive = true,
  });

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  final MatchesRepository _repo = MatchesRepository();
  late final ProfileRepository _profileRepo;
  bool _isLoading = true;
  MatchesSummary _summary = const MatchesSummary();
  final StoriesRepository _storiesRepo = StoriesRepository();
  List<StoryUser> _storyUsers = [];
  StreamSubscription<AppEvent>? _eventSubscription;

  @override
  void initState() {
    super.initState();
    _profileRepo = widget.profileRepository ?? ProfileRepository();
    if (widget.isActive) {
      _loadMatchesSummary();
    }
    _eventSubscription = AppEvents.stream.listen((event) {
      if (event == AppEvent.matchesChanged && widget.isActive) {
        _loadMatchesSummary(showLoader: false);
      }
    });
  }

  @override
  void didUpdateWidget(covariant MatchesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      _loadMatchesSummary();
    }
  }

  @override
  void dispose() {
    _eventSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadMatchesSummary({bool showLoader = true}) async {
    if (showLoader && mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    final repo = widget.matchesRepository ?? _repo;
    final summary = await repo.fetchMatchesSummary();

    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _summary = summary;
    });
  }

  Future<void> _loadStories() async {
    try {
      final stories = await _storiesRepo.fetchStories();
      if (!mounted) return;
      setState(() => _storyUsers = stories);
    } catch (e) {
      debugPrint('MATCHES STORIES LOAD ERROR: $e');
    }
  }

  Future<void> _openCandidateAvatar(MatchCandidate candidate) async {
    final index = _storyUsers.indexWhere(
      (user) => user.userId == candidate.userId && user.stories.isNotEmpty,
    );

    if (index < 0) {
      _openCandidateProfile(candidate);
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => StoryViewerScreen(
          storyUsers: _storyUsers,
          initialUserIndex: index,
          currentUserId: ApiClient().currentUserId ?? '',
          repository: _storiesRepo,
        ),
      ),
    );

    if (mounted) await _loadStories();
  }

  bool get _isCompletelyEmpty {
    return _summary.incomingLikes.isEmpty &&
        _summary.mutualMatches.isEmpty &&
        _summary.outgoingLikes.isEmpty;
  }

  void _openCandidateProfile(MatchCandidate candidate) async {
    final profile = await _profileRepo.fetchUserProfile(candidate.userId);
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
        _summary = MatchesSummary(
          incomingLikes: _summary.incomingLikes
              .where((c) => c.userId != candidate.userId)
              .toList(),
          mutualMatches: _summary.mutualMatches
              .where((c) => c.userId != candidate.userId)
              .toList(),
          outgoingLikes: _summary.outgoingLikes
              .where((c) => c.userId != candidate.userId)
              .toList(),
        );
      });
    }
  }

  void _openSeeAll(String title, List<MatchCandidate> list) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MatchesSeeAllScreen(
          title: title,
          candidates: list,
          profileRepository: _profileRepo,
        ),
      ),
    );
  }

  Widget _buildImageWidget(String photoUrl) {
    final resolvedUrl = ApiConfig.resolveImageUrl(photoUrl);
    if (resolvedUrl.isEmpty) {
      return Container(
        color: const Color(0xFFF3EDE8),
        child: const Center(
          child: Icon(Icons.person_rounded, color: Color(0xFFD6CDC7), size: 36),
        ),
      );
    }

    return Image.network(
      resolvedUrl,
      fit: BoxFit.cover,
      loadingBuilder: (ctx, child, progress) {
        if (progress == null) return child;
        return Container(
          color: const Color(0xFFF3EDE8),
          child: const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6A2A)),
              ),
            ),
          ),
        );
      },
      errorBuilder: (ctx, err, stack) => Container(
        color: const Color(0xFFF3EDE8),
        child: const Center(
          child: Icon(Icons.person_rounded, color: Color(0xFFD6CDC7), size: 36),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Color(0xFFFF6A2A),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadMatchesSummary,
                      color: const Color(0xFFFF6A2A),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          if (_isCompletelyEmpty) {
                            return SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: _buildEmptyMatchesState(),
                              ),
                            );
                          }
                          return SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                              vertical: 12,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 8),
                                if (_summary.incomingLikes.isNotEmpty) ...[
                                  _buildIncomingLikesSection(),
                                  const SizedBox(height: 24),
                                ],
                                if (_summary.mutualMatches.isNotEmpty) ...[
                                  _buildAlreadyFriendsSection(),
                                  const SizedBox(height: 24),
                                ],
                                if (_summary.outgoingLikes.isNotEmpty) ...[
                                  _buildYouLikedSection(),
                                  const SizedBox(height: 24),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
            if (!widget.isEmbedded) _buildBottomNav(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(
            color: Colors.black.withValues(alpha: 0.05),
            width: 1.0,
          ),
        ),
      ),
      child: Center(
        child: Text(
          'LovyDate',
          style: GoogleFonts.fredoka(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: const Color(0xFFFF6A2A),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyMatchesState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'No Matches Yet',
              textAlign: TextAlign.center,
              style: GoogleFonts.fredoka(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: AppColors.lovyText,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'When people like your profile or you match with someone, they will appear right here.\n\nStart swiping on Discover to meet new people!',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14.5,
                color: AppColors.lovyMuted,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required int count,
    required VoidCallback onSeeAll,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Text(
              title,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.lovyText,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF2EC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFD9CC), width: 0.8),
              ),
              child: Text(
                '$count',
                style: const TextStyle(
                  color: Color(0xFFFF6A2A),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        GestureDetector(
          onTap: onSeeAll,
          child: const Row(
            children: [
              Text(
                'See all',
                style: TextStyle(
                  color: Color(0xFFFF6A2A),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(width: 2),
              Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFFFF6A2A),
                size: 16,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildIncomingLikesSection() {
    final list = _summary.incomingLikes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: 'Incoming Likes',
          count: list.length,
          onSeeAll: () => _openSeeAll('Incoming Likes', list),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 180,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (ctx, idx) => _buildPortraitCard(
              candidate: list[idx],
              badgeIcon: Icons.favorite_rounded,
              badgeColor: const Color(0xFFFF4124),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAlreadyFriendsSection() {
    final list = _summary.mutualMatches;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: 'Mutual Matches',
          count: list.length,
          onSeeAll: () => _openSeeAll('Mutual Matches', list),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 125,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(width: 16),
            itemBuilder: (ctx, idx) => _buildCircularFriendItem(list[idx]),
          ),
        ),
      ],
    );
  }

  Widget _buildYouLikedSection() {
    final list = _summary.outgoingLikes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          title: 'You Liked',
          count: list.length,
          onSeeAll: () => _openSeeAll('You Liked', list),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 180,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (ctx, idx) => _buildPortraitCard(
              candidate: list[idx],
              badgeIcon: Icons.access_time_filled_rounded,
              badgeColor: const Color(0xFFFF7A28),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPortraitCard({
    required MatchCandidate candidate,
    required IconData badgeIcon,
    required Color badgeColor,
  }) {
    final locationText = candidate.city.isNotEmpty
        ? (candidate.countryCode.isNotEmpty
              ? '${candidate.city}, ${candidate.countryCode}'
              : candidate.city)
        : '';

    return GestureDetector(
      onTap: () => _openCandidateProfile(candidate),
      child: Container(
        width: 118,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildImageWidget(candidate.photoUrl),
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Color(0x22000000),
                      Color(0xCC000000),
                    ],
                    stops: [0.45, 0.7, 1.0],
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(badgeIcon, color: badgeColor, size: 15),
                  ),
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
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
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (candidate.isVerified) ...[
                          const SizedBox(width: 3),
                          const Icon(
                            Icons.verified_rounded,
                            color: Color(0xFFFF6A2A),
                            size: 13,
                          ),
                        ],
                      ],
                    ),
                    if (locationText.isNotEmpty) ...[
                      const SizedBox(height: 1.5),
                      Text(
                        locationText,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
  }

  Widget _buildCircularFriendItem(MatchCandidate candidate) {
    final locationText = candidate.city.isNotEmpty ? candidate.city : '';
    final hasStory = _storyUsers.any(
      (user) => user.userId == candidate.userId && user.stories.isNotEmpty,
    );

    return SizedBox(
      width: 76,
      child: Column(
        children: [
          GestureDetector(
            onTap: () => _openCandidateAvatar(candidate),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                hasStory
                    ? AnimatedStoryRing(
                        size: 72,
                        padding: 3,
                        child: ClipOval(
                          child: _buildImageWidget(candidate.photoUrl),
                        ),
                      )
                    : Container(
                        width: 72,
                        height: 72,
                        padding: const EdgeInsets.all(2.5),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [Color(0xFFFF7A28), Color(0xFFFF4124)],
                          ),
                        ),
                        child: Container(
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                          ),
                          padding: const EdgeInsets.all(1.5),
                          child: ClipOval(
                            child: _buildImageWidget(candidate.photoUrl),
                          ),
                        ),
                      ),
                Positioned(
                  bottom: 2,
                  right: 2,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: candidate.isOnline
                          ? const Color(0xFF2E7D32)
                          : const Color(0xFF9E9E9E),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.2),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            candidate.displayName,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.lovyText,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (locationText.isNotEmpty) ...[
            const SizedBox(height: 1),
            Text(
              locationText,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10.5,
                color: const Color(0xFF757575),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(
            color: Colors.black.withValues(alpha: 0.05),
            width: 1.0,
          ),
        ),
      ),
      padding: const EdgeInsets.only(top: 8, bottom: 18),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildNavItem(0, Icons.home_outlined, 'Discover'),
          _buildNavItem(1, Icons.favorite_rounded, 'Matches'),
          _buildNavItem(2, Icons.chat_bubble_outline_rounded, 'Chat'),
          _buildNavItem(3, Icons.style_outlined, 'Feed'),
          _buildNavItem(4, Icons.person_outline_rounded, 'Profile'),
        ],
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = index == 1;
    final color = isSelected
        ? const Color(0xFFFF6A2A)
        : const Color(0xFF757575);

    return InkWell(
      onTap: () {
        if (widget.onTabSelected != null) {
          widget.onTabSelected!(index);
          return;
        }
        if (index == 0) {
          Navigator.of(context).pushReplacementNamed(AuthRoutes.discover);
        } else if (index == 3) {
          Navigator.of(context).pushReplacementNamed(AuthRoutes.feed);
        } else if (index == 4) {
          Navigator.of(context).pushReplacementNamed(AuthRoutes.profile);
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 3),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
