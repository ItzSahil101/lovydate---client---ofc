import 'package:flutter/material.dart';
import '../../../../core/navigation/app_route_names.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/image_viewer_screen.dart';
import '../../../chat/models/chat_conversation.dart';
import '../../models/user_profile.dart';
import '../../data/profile_repository.dart';
import '../../../compatibility/data/compatibility_repository.dart';
import '../../../discover/models/discovery_candidate.dart';
import '../../../discover/presentation/screens/compatibility_analysis_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../stories/data/stories_repository.dart';
import '../../../stories/models/story.dart';
import '../../../stories/presentation/widgets/animated_story_ring.dart';

class UserProfileDetailScreen extends StatefulWidget {
  final UserProfile profile;

  const UserProfileDetailScreen({super.key, required this.profile});

  /// Returns the action result or `true` if the user was blocked so callers can update their UI instantly.
  static Future<dynamic> show(BuildContext context, UserProfile profile) async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UserProfileDetailScreen(profile: profile),
      ),
    );
    return result;
  }

  @override
  State<UserProfileDetailScreen> createState() =>
      _UserProfileDetailScreenState();
}

class _UserProfileDetailScreenState extends State<UserProfileDetailScreen> {
  int _activePhotoIndex = 0;
  late bool _isLiked = widget.profile.isLiked;
  bool _isMatch = false;
  String? _conversationId;
  bool _isActionLoading = false;
  bool _isCompatibilityLoading = false;
  final StoriesRepository _storiesRepo = StoriesRepository();
  List<StoryUser> _storyUsers = [];
  final CompatibilityRepository _compatibilityRepository =
      CompatibilityRepository();

  StoryUser? get _profileStoryUser {
    for (final user in _storyUsers) {
      if (user.userId == widget.profile.userId) return user;
    }
    return null;
  }

  Future<void> _loadProfileStories() async {
    try {
      final users = await _storiesRepo.fetchStories();
      if (!mounted) return;
      setState(() => _storyUsers = users);
    } catch (_) {}
  }

  Future<void> _openProfileStories() async {
    final users = _storyUsers;
    final index = users.indexWhere(
      (user) => user.userId == widget.profile.userId,
    );
    if (index < 0) return;

    await Navigator.of(context).pushNamed<void>(
      AppRouteNames.storyViewer,
      arguments: <String, dynamic>{
        'storyUsers': [users[index]],
        'initialUserIndex': 0,
        'currentUserId': ApiClient().currentUserId ?? '',
        'repository': _storiesRepo,
      },
    );

    if (mounted) await _loadProfileStories();
  }

  @override
  void initState() {
    super.initState();
    _fetchLikeAndMatchStatus();
    _loadProfileStories();
  }

  Future<void> _fetchLikeAndMatchStatus() async {
    try {
      final res = await ApiClient().get(
        '/likes/status/${widget.profile.userId}',
      );
      if (res.isSuccess && res.data != null && mounted) {
        final data = res.data as Map<String, dynamic>;
        setState(() {
          _isLiked = data['isLiked'] == true;
          _isMatch = data['isMatch'] == true;
          _conversationId = data['conversationId']?.toString();
        });
      }
    } catch (_) {}
  }

  Future<void> _openCompatibility() async {
    final userId = widget.profile.userId.trim();

    if (userId.isEmpty || _isCompatibilityLoading) return;

    setState(() => _isCompatibilityLoading = true);

    try {
      final myProfile = await ProfileRepository().fetchMyProfile();

      if (!mounted) return;

      final candidate = DiscoveryCandidate(
        id: userId,
        displayName: widget.profile.displayName,
        age: widget.profile.age,
        city: widget.profile.city,
        bio: widget.profile.bio,
        photos: widget.profile.photos,
        interests: widget.profile.interests,
      );

      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => CompatibilityAnalysisScreen(
            myProfile: myProfile,
            candidate: candidate,
            repository: _compatibilityRepository,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Could not open compatibility analysis. Please try again.',
          ),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Retry',
            textColor: const Color(0xFFFFB38E),
            onPressed: _openCompatibility,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isCompatibilityLoading = false);
      }
    }
  }

  IconData _getInterestIcon(String interest) {
    final lower = interest.toLowerCase();
    if (lower.contains('coffee')) return Icons.local_cafe_outlined;
    if (lower.contains('travel')) return Icons.flight_takeoff_rounded;
    if (lower.contains('music')) return Icons.music_note_rounded;
    if (lower.contains('photo')) return Icons.camera_alt_outlined;
    if (lower.contains('hike') ||
        lower.contains('hiking') ||
        lower.contains('mountain')) {
      return Icons.terrain_outlined;
    }
    if (lower.contains('art')) return Icons.palette_outlined;
    if (lower.contains('fit') || lower.contains('gym')) {
      return Icons.fitness_center_rounded;
    }
    if (lower.contains('read') || lower.contains('book')) {
      return Icons.menu_book_rounded;
    }
    if (lower.contains('film') || lower.contains('movie')) {
      return Icons.movie_outlined;
    }
    if (lower.contains('food') || lower.contains('cook')) {
      return Icons.restaurant_outlined;
    }
    if (lower.contains('pet') ||
        lower.contains('dog') ||
        lower.contains('cat')) {
      return Icons.pets_outlined;
    }
    return Icons.auto_awesome;
  }

  void _handleSendMessage() {
    if (!_isMatch) {
      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Material(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD6CDC7),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 48,
                    color: Color(0xFFFF6A2A),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Mutual Match Required',
                    style: GoogleFonts.fredoka(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.lovyText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'To protect everyone\'s comfort and privacy, you can chat with ${widget.profile.displayName} once you both like each other!',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      color: AppColors.lovyMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (!_isLiked)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _handleToggleLike();
                        },
                        icon: const Icon(
                          Icons.favorite_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        label: Text(
                          'Like ${widget.profile.displayName}',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF6A2A),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    )
                  else
                    Text(
                      'You already liked ${widget.profile.displayName}! Waiting for them to like you back.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFFF6A2A),
                      ),
                    ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ),
      );
      return;
    }

    final conversation = ChatConversation(
      id: _conversationId ?? widget.profile.userId,
      matchId: widget.profile.userId,
      partnerUserId: widget.profile.userId,
      partnerName: widget.profile.displayName,
      partnerPhotoUrl: widget.profile.avatarUrl,
      partnerAge: widget.profile.age,
      partnerCity: widget.profile.city,
      lastMessageContent: '',
      lastMessageCreatedAt: DateTime.now().toIso8601String(),
      unreadCount: 0,
    );

    Navigator.of(
      context,
    ).pushNamed<void>(AppRouteNames.chatConversation, arguments: conversation);
  }

  Future<void> _handleToggleLike() async {
    if (_isActionLoading) return;
    setState(() => _isActionLoading = true);

    try {
      if (!_isLiked) {
        final res = await ApiClient().post(
          '/likes',
          body: {'targetUserId': widget.profile.userId},
        );

        if (res.isSuccess && mounted) {
          final isMatch = res.data is Map && res.data['isMatch'] == true;
          final convId = res.data is Map && res.data['match'] is Map
              ? res.data['match']['conversationId']?.toString()
              : null;

          setState(() {
            _isLiked = true;
            _isMatch = isMatch;
            if (convId != null) _conversationId = convId;
          });

          if (isMatch) {
            _showMatchCelebration();
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(
                      Icons.favorite_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text('Sent like to ${widget.profile.displayName}!'),
                  ],
                ),
                backgroundColor: const Color(0xFFFF4124),
                duration: const Duration(seconds: 2),
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            );
          }
        }
      } else {
        final res = await ApiClient().delete('/likes/${widget.profile.userId}');
        if (res.isSuccess && mounted) {
          setState(() {
            _isLiked = false;
            _isMatch = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Removed like from ${widget.profile.displayName}'),
              duration: const Duration(seconds: 1),
            ),
          );
        }
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  void _showMatchCelebration() {
    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 28,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.favorite_rounded,
              color: Color(0xFFFF4124),
              size: 64,
            ),
            const SizedBox(height: 12),
            Text(
              "It's a Match!",
              style: GoogleFonts.fredoka(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: AppColors.lovyText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'You and ${widget.profile.displayName} liked each other! Start a conversation now.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                color: AppColors.lovyMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(dlgCtx).pop();
                  _handleSendMessage();
                },
                icon: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                label: const Text('Send a message'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6A2A),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(),
              child: const Text(
                'Keep Browsing',
                style: TextStyle(
                  color: AppColors.lovyMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openMoreOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD6CDC7),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(
                  Icons.close_rounded,
                  color: Color(0xFF757575),
                ),
                title: const Text(
                  'Pass / Not Interested',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF555555),
                  ),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _handlePassUser();
                },
              ),
              ListTile(
                leading: const Icon(Icons.flag_outlined, color: Colors.orange),
                title: const Text(
                  'Report Profile',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.orange,
                  ),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showReportDialog();
                },
              ),
              ListTile(
                leading: const Icon(Icons.block_outlined, color: Colors.red),
                title: const Text(
                  'Block User',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.red,
                  ),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showBlockDialog();
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handlePassUser() async {
    final response = await ApiClient().post(
      '/likes/pass',
      body: {'targetUserId': widget.profile.userId},
    );

    if (!mounted) return;

    if (!response.isSuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            response.errorMessage ?? 'Could not pass on this profile.',
          ),
        ),
      );
      return;
    }

    Navigator.of(
      context,
    ).pop({'action': 'dislike', 'userId': widget.profile.userId});
  }

  void _showReportDialog() {
    final reasons = [
      'Fake profile or impersonation',
      'Inappropriate content or photos',
      'Harassment or rude behavior',
      'Spam or advertising',
      'Underage account',
    ];

    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Report ${widget.profile.displayName}',
          style: GoogleFonts.fredoka(fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: reasons.map((r) {
            return ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(r, style: const TextStyle(fontSize: 14)),
              trailing: const Icon(Icons.chevron_right_rounded, size: 18),
              onTap: () async {
                Navigator.of(dlgCtx).pop();
                try {
                  await ApiClient().post(
                    '/reports',
                    body: {'targetUserId': widget.profile.userId, 'reason': r},
                  );
                } catch (_) {}
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Report submitted. Thank you for keeping LovyDate safe.',
                      ),
                    ),
                  );
                }
              },
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showBlockDialog() {
    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Block ${widget.profile.displayName}?',
          style: GoogleFonts.fredoka(fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'They will no longer be able to see your profile, message you, or interact with your posts.',
          style: TextStyle(fontSize: 14, color: Color(0xFF555555)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final response = await ApiClient().post(
                '/blocks',
                body: {'targetUserId': widget.profile.userId},
              );

              if (!mounted || !dlgCtx.mounted) return;

              Navigator.of(dlgCtx).pop();

              if (!response.isSuccess) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      response.errorMessage ?? 'Could not block this user.',
                    ),
                  ),
                );
                return;
              }

              Navigator.of(
                context,
              ).pop({'action': 'block', 'userId': widget.profile.userId});
            },
            child: const Text(
              'Block',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final photos = profile.photos;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F6F2),
      body: CustomScrollView(
        slivers: [
          // Collapsible Hero Header
          SliverAppBar(
            expandedHeight: 420,
            pinned: true,
            backgroundColor: Colors.white,
            elevation: 0,
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: CircleAvatar(
                backgroundColor: Colors.black.withValues(alpha: 0.45),
                child: IconButton(
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: CircleAvatar(
                  backgroundColor: Colors.black.withValues(alpha: 0.45),
                  child: IconButton(
                    icon: const Icon(
                      Icons.more_vert_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    onPressed: _openMoreOptions,
                  ),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: photos.isNotEmpty
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        PageView.builder(
                          itemCount: photos.length,
                          onPageChanged: (i) =>
                              setState(() => _activePhotoIndex = i),
                          itemBuilder: (ctx, i) {
                            return GestureDetector(
                              onTap: () => ImageViewerScreen.show(
                                context,
                                images: photos,
                                initialIndex: i,
                                title: profile.displayName,
                              ),
                              child: CachedNetworkImage(
                                imageUrl: ApiConfig.resolveImageUrl(photos[i]),
                                fit: BoxFit.cover,
                                memCacheWidth: 1080,
                                fadeInDuration: const Duration(
                                  milliseconds: 150,
                                ),
                                placeholder: (_, _) =>
                                    const ColoredBox(color: Color(0xFFF3EDE8)),
                                errorWidget: (_, _, _) => Container(
                                  color: const Color(0xFFF3EDE8),
                                  child: const Center(
                                    child: Icon(
                                      Icons.person,
                                      size: 64,
                                      color: AppColors.lovyMuted,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        // Top gradient overlay
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: 100,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.5),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                        // Bottom page indicator
                        if (photos.length > 1)
                          Positioned(
                            bottom: 16,
                            left: 0,
                            right: 0,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                photos.length,
                                (idx) => AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  width: _activePhotoIndex == idx ? 20 : 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: _activePhotoIndex == idx
                                        ? const Color(0xFFFF6A2A)
                                        : Colors.white.withValues(alpha: 0.6),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    )
                  : Container(
                      color: const Color(0xFFFFEFE7),
                      child: const Center(
                        child: Icon(
                          Icons.person,
                          size: 80,
                          color: Color(0xFFFF6A2A),
                        ),
                      ),
                    ),
            ),
          ),

          // Profile Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Main Info Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            GestureDetector(
                              onTap: _profileStoryUser != null
                                  ? _openProfileStories
                                  : null,
                              child: _profileStoryUser != null
                                  ? AnimatedStoryRing(
                                      size: 64,
                                      padding: 3.5,
                                      child: ClipOval(
                                        child: CachedNetworkImage(
                                          imageUrl: ApiConfig.resolveImageUrl(
                                            profile.avatarUrl,
                                          ),
                                          fit: BoxFit.cover,
                                          errorWidget: (_, _, _) =>
                                              const ColoredBox(
                                                color: Color(0xFFFFE7DD),
                                                child: Icon(
                                                  Icons.person_rounded,
                                                ),
                                              ),
                                        ),
                                      ),
                                    )
                                  : Container(
                                      width: 64,
                                      height: 64,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Color(0xFFFFE7DD),
                                      ),
                                      child: ClipOval(
                                        child: CachedNetworkImage(
                                          imageUrl: ApiConfig.resolveImageUrl(
                                            profile.avatarUrl,
                                          ),
                                          fit: BoxFit.cover,
                                          errorWidget: (_, _, _) =>
                                              const ColoredBox(
                                                color: Color(0xFFFFE7DD),
                                                child: Icon(
                                                  Icons.person_rounded,
                                                ),
                                              ),
                                        ),
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    profile.displayName,
                                    style: GoogleFonts.fredoka(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.lovyText,
                                    ),
                                  ),
                                  if (profile.age > 0) ...[
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.cake_outlined,
                                          color: Color(0xFFFF6A2A),
                                          size: 15,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          "${profile.age} years old",
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFF6B6B6B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.verified_rounded,
                              color: Color(0xFF3897F0),
                              size: 24,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // Location & Distance
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              color: Color(0xFFFF6A2A),
                              size: 18,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              profile.city.isNotEmpty
                                  ? profile.city
                                  : 'Kathmandu, Nepal',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF555555),
                              ),
                            ),
                            if (profile.distanceKm != null) ...[
                              const Text(
                                '  ',
                                style: TextStyle(color: Colors.grey),
                              ),
                              Text(
                                '${profile.distanceKm} km away',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF757575),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Relationship goal & Gender tags
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (profile.genderFormatted.isNotEmpty)
                              _buildPillTag(
                                Icons.person_outline_rounded,
                                profile.genderFormatted,
                                const Color(0xFF6C5CE7),
                              ),
                            _buildPillTag(
                              Icons.favorite_rounded,
                              'Long-term partner',
                              const Color(0xFFFF4124),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // About Me / Bio Card
                  if (profile.bio.isNotEmpty) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'About Me',
                            style: GoogleFonts.fredoka(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.lovyText,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            profile.bio,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14.5,
                              height: 1.5,
                              color: const Color(0xFF4A4A4A),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Passions & Interests Card
                  if (profile.interests.isNotEmpty) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Passions & Interests',
                            style: GoogleFonts.fredoka(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.lovyText,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 10,
                            children: profile.interests.map((interest) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF2EC),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFFFD8C2),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _getInterestIcon(interest),
                                      size: 16,
                                      color: const Color(0xFFFF6A2A),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      interest,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFFFF6A2A),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Only show lifestyle details the member actually provided.
                  if (profile.hasLifestyleDetails)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Lifestyle & Essentials',
                            style: GoogleFonts.fredoka(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.lovyText,
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (profile.occupation.trim().isNotEmpty)
                            _buildLifestyleRow(
                              Icons.work_outline_rounded,
                              'Work',
                              profile.occupation,
                            ),
                          if (profile.occupation.trim().isNotEmpty &&
                              profile.heightCm > 0)
                            const Divider(height: 20, color: Color(0xFFF3EDE8)),
                          if (profile.heightCm > 0)
                            _buildLifestyleRow(
                              Icons.straighten_rounded,
                              'Height',
                              profile.heightFormatted,
                            ),
                          if ((profile.occupation.trim().isNotEmpty ||
                                  profile.heightCm > 0) &&
                              profile.smoking.trim().isNotEmpty)
                            const Divider(height: 20, color: Color(0xFFF3EDE8)),
                          if (profile.smoking.trim().isNotEmpty)
                            _buildLifestyleRow(
                              Icons.smoking_rooms_outlined,
                              'Smoking',
                              profile.smoking,
                            ),
                          if ((profile.occupation.trim().isNotEmpty ||
                                  profile.heightCm > 0 ||
                                  profile.smoking.trim().isNotEmpty) &&
                              profile.drinking.trim().isNotEmpty)
                            const Divider(height: 20, color: Color(0xFFF3EDE8)),
                          if (profile.drinking.trim().isNotEmpty)
                            _buildLifestyleRow(
                              Icons.local_bar_outlined,
                              'Drinking',
                              profile.drinking,
                            ),
                          if ((profile.occupation.trim().isNotEmpty ||
                                  profile.heightCm > 0 ||
                                  profile.smoking.trim().isNotEmpty ||
                                  profile.drinking.trim().isNotEmpty) &&
                              profile.pets.trim().isNotEmpty)
                            const Divider(height: 20, color: Color(0xFFF3EDE8)),
                          if (profile.pets.trim().isNotEmpty)
                            _buildLifestyleRow(
                              Icons.pets_outlined,
                              'Pets',
                              profile.pets,
                            ),
                        ],
                      ),
                    ),

                  // User's Posts
                  if (profile.posts.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Posts by ${profile.displayName}',
                            style: GoogleFonts.fredoka(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.lovyText,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: profile.posts.length,
                            separatorBuilder: (_, _) => const Divider(
                              height: 24,
                              color: Color(0xFFF3EDE8),
                            ),
                            itemBuilder: (ctx, idx) {
                              final post = profile.posts[idx];
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (post.content.isNotEmpty)
                                    Text(
                                      post.content,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 14,
                                        color: const Color(0xFF2C2C2C),
                                      ),
                                    ),
                                  if (post.photos.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: CachedNetworkImage(
                                        imageUrl: ApiConfig.resolveImageUrl(
                                          post.photos.first,
                                        ),
                                        height: 180,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 720,
                                        fadeInDuration: const Duration(
                                          milliseconds: 150,
                                        ),
                                        placeholder: (_, _) => const ColoredBox(
                                          color: Color(0xFFF3EDE8),
                                        ),
                                        errorWidget: (_, _, _) =>
                                            const ColoredBox(
                                              color: Color(0xFFF3EDE8),
                                              child: Center(
                                                child: Icon(
                                                  Icons.image_rounded,
                                                ),
                                              ),
                                            ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.favorite_rounded,
                                        color: Color(0xFFFF4124),
                                        size: 16,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${post.likesCount}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      const Icon(
                                        Icons.chat_bubble_outline_rounded,
                                        color: Colors.grey,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${post.commentsCount}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),

      // Bottom Floating Action Buttons
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _handleSendMessage,
                  icon: Icon(
                    _isMatch
                        ? Icons.chat_bubble_rounded
                        : Icons.lock_outline_rounded,
                    size: 20,
                  ),
                  label: Text(
                    _isMatch ? 'Chat Now' : 'Chat (Match Required)',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isMatch
                        ? const Color(0xFFFF6A2A)
                        : const Color(0xFFEADBCE),
                    foregroundColor: _isMatch
                        ? Colors.white
                        : const Color(0xFF757575),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0E7),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: IconButton(
                  tooltip: 'View compatibility',
                  onPressed: _isCompatibilityLoading
                      ? null
                      : _openCompatibility,
                  icon: _isCompatibilityLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFFFF6A2A),
                          ),
                        )
                      : const Icon(
                          Icons.science_rounded,
                          color: Color(0xFFFF6A2A),
                          size: 26,
                        ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: _isLiked
                      ? const Color(0xFFFF4124)
                      : const Color(0xFFF7F3EF),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: _isLiked
                      ? [
                          BoxShadow(
                            color: const Color(
                              0xFFFF4124,
                            ).withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: IconButton(
                  onPressed: _isActionLoading ? null : _handleToggleLike,
                  icon: _isActionLoading
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _isLiked
                                ? Colors.white
                                : const Color(0xFFFF4124),
                          ),
                        )
                      : Icon(
                          _isLiked
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: _isLiked
                              ? Colors.white
                              : const Color(0xFFFF4124),
                          size: 26,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPillTag(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            text,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLifestyleRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF2EC),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: const Color(0xFFFF6A2A), size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF888888),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF2C2C2C),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
