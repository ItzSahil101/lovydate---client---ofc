import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/network/api_config.dart';
import '../../../../core/services/app_events.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../auth/auth_routes.dart';
import '../../../chat/models/chat_conversation.dart';
import '../../../chat/presentation/screens/chat_conversation_screen.dart';
import '../../../compatibility/data/compatibility_repository.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../profile/models/user_profile.dart';
import '../../../profile/presentation/screens/user_profile_detail_screen.dart';
import '../../data/discovery_repository.dart';
import '../../models/discovery_candidate.dart';
import '../widgets/progressive_discover_image.dart';
import '../../models/discovery_filters.dart';
import '../widgets/discovery_filter_sheet.dart';
import 'compatibility_analysis_screen.dart';
import '../../../blind_date/presentation/screens/blind_date_screen.dart';

class DiscoverScreen extends StatefulWidget {
  final DiscoveryRepository? discoveryRepository;
  final ProfileRepository? profileRepository;
  final bool isEmbedded;
  final Function(int)? onTabSelected;

  const DiscoverScreen({
    super.key,
    this.discoveryRepository,
    this.profileRepository,
    this.isEmbedded = false,
    this.onTabSelected,
  });

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen>
    with SingleTickerProviderStateMixin {
  late final DiscoveryRepository _discoveryRepo;
  late final ProfileRepository _profileRepo;
  late final CompatibilityRepository _compatibilityRepo;
  DiscoveryFilters _filters = const DiscoveryFilters();
  List<DiscoveryCandidate> _candidates = [];
  bool _showBlindDate = false;
  bool _isLoading = true;
  bool _hasAppliedFilters = false;
  int _currentTabIndex = 0;
  int _cardIndex = 0;
  int _activePhotoIndex = 0;
  bool _isActionInProgress = false;
  DiscoveryCandidate? _lastActionCandidate;
  String? _lastActionType;
  int? _lastActionIndex;
  String? _loadingCompatibilityUserId;

  bool _showGuidance = false;
  int _guidanceStep = 0; // 0: Filter, 1: Card, 2: Like Button

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _discoveryRepo = widget.discoveryRepository ?? DiscoveryRepository();
    _profileRepo = widget.profileRepository ?? ProfileRepository();
    _compatibilityRepo = CompatibilityRepository();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _pulseAnimation = Tween<double>(begin: 0.92, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _loadCandidates();
    _loadProfileAndPreferences();
    _checkGuidance();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _checkGuidance() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getBool('has_seen_discover_guidance') ?? false;
      if (!seen && mounted) {
        setState(() {
          _showGuidance = true;
          _guidanceStep = 0;
        });
        _pulseController.repeat(reverse: true);
      }
    } catch (_) {}
  }

  Future<void> _dismissGuidance() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('has_seen_discover_guidance', true);
    } catch (_) {}
    if (mounted) {
      _pulseController.stop();
      setState(() => _showGuidance = false);
    }
  }

  UserProfile? _myProfile;

  Future<void> _loadProfileAndPreferences() async {
    final profile = await _profileRepo.fetchMyProfile();
    if (profile != null && mounted) {
      setState(() {
        _myProfile = profile;
      });
    }
  }

  Future<void> _loadCandidates({DiscoveryFilters? filters}) async {
    setState(() => _isLoading = true);
    final items = await _discoveryRepo.fetchFeed(
      filters: filters ?? (_hasAppliedFilters ? _filters : null),
    );
    if (mounted) {
      setState(() {
        _candidates = items;
        _cardIndex = 0;
        _isLoading = false;
      });
    }
  }

  Future<void> _resetDiscovery() async {
    if (_isLoading || _isActionInProgress) return;

    setState(() {
      _isLoading = true;
      _filters = const DiscoveryFilters();
      _hasAppliedFilters = false;
      _cardIndex = 0;
      _activePhotoIndex = 0;
      _lastActionCandidate = null;
      _lastActionType = null;
      _lastActionIndex = null;
    });

    final items = await _discoveryRepo.resetFeed();

    if (!mounted) return;

    setState(() {
      _candidates = items;
      _cardIndex = 0;
      _activePhotoIndex = 0;
      _isLoading = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Discover has been reset.'),
        duration: Duration(milliseconds: 900),
      ),
    );
  }

  void _openFilters() {
    DiscoveryFilterSheet.show(
      context,
      currentFilters: _filters,
      onApply: (newFilters) {
        setState(() {
          _filters = newFilters;
          _hasAppliedFilters = true;
        });
        _loadCandidates(filters: newFilters);
      },
    );
  }

  Future<void> _handleLike() async {
    if (_isActionInProgress || _cardIndex >= _candidates.length) return;

    final candidate = _candidates[_cardIndex];
    final originalIndex = _cardIndex;

    setState(() {
      _isActionInProgress = true;
      _cardIndex++;
      _activePhotoIndex = 0;
    });

    try {
      final result = await _discoveryRepo.sendLike(candidate.id);
      if (!mounted) return;

      if (result.isSuccess) {
        setState(() {
          _lastActionCandidate = candidate;
          _lastActionType = 'like';
          _lastActionIndex = originalIndex;
        });
      } else {
        setState(() {
          _cardIndex = originalIndex;
          _activePhotoIndex = 0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.errorMessage ?? 'Could not send like. Please try again.',
            ),
          ),
        );
        return;
      }

      if (result.isMatch) {
        AppEvents.matchCreated();
        _showMatchCelebration(candidate, result.conversationId);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Liked ${candidate.displayName}!'),
            duration: const Duration(milliseconds: 900),
            backgroundColor: const Color(0xFFFF6A2A),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionInProgress = false);
    }
  }

  Future<void> _handleUndo() async {
    if (_isActionInProgress ||
        _lastActionCandidate == null ||
        _lastActionType == null ||
        _lastActionIndex == null) {
      return;
    }

    setState(() => _isActionInProgress = true);

    try {
      final result = await _discoveryRepo.undoLatestAction();
      if (!mounted) return;

      if (!result.isSuccess) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.errorMessage ?? 'Could not undo the last action.',
            ),
          ),
        );
        return;
      }

      setState(() {
        final candidate = _lastActionCandidate!;
        final actionType = _lastActionType!;
        final actionIndex = _lastActionIndex!;

        if (actionType == 'pass') {
          _candidates.insert(
            actionIndex.clamp(0, _candidates.length),
            candidate,
          );
        }

        _cardIndex = actionIndex.clamp(0, _candidates.length - 1);
        _activePhotoIndex = 0;
        _lastActionCandidate = null;
        _lastActionType = null;
        _lastActionIndex = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Last action undone.'),
          duration: Duration(milliseconds: 900),
        ),
      );
    } finally {
      if (mounted) setState(() => _isActionInProgress = false);
    }
  }

  void _showMatchCelebration(
    DiscoveryCandidate candidate,
    String? conversationId,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 28,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Congratulations!',
              style: GoogleFonts.fredoka(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFFF4124),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'You are matched !!',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.lovyText,
              ),
            ),
            const SizedBox(height: 24),

            // User 1 <3 User 2 side-by-side avatars
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // User 1 (Current User)
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFFF6A2A),
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF6A2A).withValues(alpha: 0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: _myProfile != null && _myProfile!.photos.isNotEmpty
                        ? Image.network(
                            ApiConfig.resolveImageUrl(_myProfile!.photos.first),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: const Color(0xFFF3EDE8),
                              child: const Icon(
                                Icons.person,
                                size: 40,
                                color: Colors.grey,
                              ),
                            ),
                          )
                        : Container(
                            color: const Color(0xFFF3EDE8),
                            child: const Icon(
                              Icons.person,
                              size: 40,
                              color: Colors.grey,
                            ),
                          ),
                  ),
                ),

                const SizedBox(width: 12),

                // <3 Glowing Heart
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF4124),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF4124).withValues(alpha: 0.5),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.favorite_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),

                const SizedBox(width: 12),

                // User 2 (Partner)
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFFF6A2A),
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF6A2A).withValues(alpha: 0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: candidate.photos.isNotEmpty
                        ? ProgressiveDiscoverImage(
                            photo: candidate.photoAssets.isNotEmpty
                                ? candidate.photoAssets.first
                                : DiscoveryPhoto(url: candidate.photos.first),
                            fit: BoxFit.cover,
                            placeholder: Container(
                              color: const Color(0xFFF3EDE8),
                              child: const Icon(
                                Icons.person,
                                size: 40,
                                color: Colors.grey,
                              ),
                            ),
                          )
                        : Container(
                            color: const Color(0xFFF3EDE8),
                            child: const Icon(
                              Icons.person,
                              size: 40,
                              color: Colors.grey,
                            ),
                          ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),
            Text(
              '${_myProfile?.displayName ?? 'You'} & ${candidate.displayName}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.lovyText,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'You both liked each other! Start chatting right now.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                color: AppColors.lovyMuted,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 24),

            // Continue Chatting Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(dlgCtx).pop();
                  final conversation = ChatConversation(
                    id: conversationId ?? candidate.id,
                    matchId: candidate.id,
                    partnerUserId: candidate.id,
                    partnerName: candidate.displayName,
                    partnerPhotoUrl: candidate.photos.isNotEmpty
                        ? candidate.photos.first
                        : '',
                    partnerAge: candidate.age,
                    partnerCity: candidate.city ?? '',
                    lastMessageContent: '',
                    lastMessageCreatedAt: DateTime.now().toIso8601String(),
                    unreadCount: 0,
                  );
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          ChatConversationScreen(conversation: conversation),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.chat_bubble_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                label: const Text('Continue chatting'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6A2A),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                  textStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(),
              child: Text(
                'Keep Browsing',
                style: GoogleFonts.plusJakartaSans(
                  color: AppColors.lovyMuted,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handlePass() async {
    if (_isActionInProgress || _cardIndex >= _candidates.length) return;

    final originalIndex = _cardIndex;
    final candidate = _candidates[originalIndex];

    setState(() {
      _isActionInProgress = true;
      _candidates.removeAt(originalIndex);
      _activePhotoIndex = 0;
      if (_cardIndex >= _candidates.length && _cardIndex > 0) {
        _cardIndex = _candidates.length - 1;
      }
    });

    try {
      final result = await _discoveryRepo.sendPass(candidate.id);
      if (!mounted) return;

      if (result.isSuccess) {
        setState(() {
          _lastActionCandidate = candidate;
          _lastActionType = 'pass';
          _lastActionIndex = originalIndex;
        });
      } else {
        setState(() {
          _candidates.insert(originalIndex, candidate);
          _cardIndex = originalIndex;
          _activePhotoIndex = 0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.errorMessage ??
                  'Could not pass this profile. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionInProgress = false);
    }
  }

  void _openCandidateProfile(DiscoveryCandidate candidate) {
    final cityStr = candidate.city != null && candidate.city!.isNotEmpty
        ? candidate.city!
        : 'Kathmandu, Nepal';

    final profile = UserProfile(
      id: candidate.id,
      displayName: candidate.displayName,
      age: candidate.age,
      city: cityStr,
      bio: candidate.bio,
      photos: candidate.photos,
      interests: candidate.interests,
      distanceKm: candidate.distanceKm,
    );
    UserProfileDetailScreen.show(context, profile).then((result) {
      if (!mounted) return;
      final isDismissed =
          result == true ||
          (result is Map &&
              (result['action'] == 'block' ||
                  result['action'] == 'dislike' ||
                  result['action'] == 'pass'));
      if (isDismissed) {
        setState(() {
          _candidates.removeWhere((c) => c.id == candidate.id);
          if (_cardIndex >= _candidates.length && _cardIndex > 0) {
            _cardIndex = _candidates.length - 1;
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasProfiles = !_isLoading && _cardIndex < _candidates.length;
    final currentCandidate = hasProfiles ? _candidates[_cardIndex] : null;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildTopBar(),

                _buildDiscoverModeSwitch(),
                const SizedBox(height: 6),
                Expanded(
                  child: _showBlindDate
                      ? const BlindDateScreen(isEmbedded: true)
                      : _isLoading
                      ? const Center(
                          child: CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Color(0xFFFF6A2A),
                            ),
                          ),
                        )
                      : hasProfiles
                      ? _buildCandidateCard(currentCandidate!)
                      : _buildEmptyState(),
                ),
                if (!widget.isEmbedded) _buildBottomNav(),
              ],
            ),
          ),

          // In-screen interactive spotlight tour overlay
          if (!_showBlindDate && _showGuidance && hasProfiles)
            _buildSpotlightTourOverlay(),
        ],
      ),
    );
  }

  Widget _buildDiscoverModeSwitch() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF1EA),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            _discoverModeOption('Discover People', false),
            _discoverModeOption('Blind Date', true),
          ],
        ),
      ),
    );
  }

  Widget _discoverModeOption(String label, bool blindDate) {
    final selected = _showBlindDate == blindDate;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_showBlindDate != blindDate) {
            setState(() => _showBlindDate = blindDate);
          }
        },
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity.abs() > 100) {
            setState(() => _showBlindDate = velocity < 0);
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFF6A2A) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF80594A),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 8,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Semantics(
            label: 'Discovery Filters',
            button: true,
            child: GestureDetector(
              onTap: _openFilters,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F3EF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFEADBCE)),
                ),
                child: const Icon(
                  Icons.tune_rounded,
                  color: Color(0xFFFF6A2A),
                  size: 22,
                ),
              ),
            ),
          ),
          Text(
            'LovyDate',
            style: GoogleFonts.fredoka(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: const Color(0xFFFF4124),
            ),
          ),
          IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
              color: Color(0xFFFF6A2A),
              size: 24,
            ),
            tooltip: 'Reset Discover',
            onPressed: _isLoading || _isActionInProgress
                ? null
                : _resetDiscovery,
          ),
        ],
      ),
    );
  }

  Widget _buildCandidateCard(DiscoveryCandidate candidate) {
    final activePhotoIndex = _activePhotoIndex.clamp(
      0,
      candidate.photos.isEmpty ? 0 : candidate.photos.length - 1,
    );
    final photoUrl = candidate.photos.isNotEmpty
        ? candidate.photos[activePhotoIndex]
        : '';
    final photoAsset = candidate.photoAssets.length > activePhotoIndex
        ? candidate.photoAssets[activePhotoIndex]
        : DiscoveryPhoto(url: photoUrl);
    final mediaQuery = MediaQuery.of(context);
    final imageCacheWidth =
        ((mediaQuery.size.width - (AppSpacing.lg * 2)) *
                mediaQuery.devicePixelRatio)
            .round()
            .clamp(480, 1440)
            .toInt();

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 6,
      ),
      child: Dismissible(
        key: Key(candidate.id + _cardIndex.toString()),
        direction: DismissDirection.horizontal,
        background: _buildSwipeBackground(
          alignment: Alignment.centerLeft,
          color: const Color(0xFF16A66A),
          icon: Icons.favorite_rounded,
          label: 'LIKE',
        ),
        secondaryBackground: _buildSwipeBackground(
          alignment: Alignment.centerRight,
          color: const Color(0xFF6B7280),
          icon: Icons.close_rounded,
          label: 'IGNORE',
        ),
        onDismissed: (direction) {
          switch (direction) {
            // Physical swipe right: like.
            case DismissDirection.startToEnd:
              _handleLike();
              break;
            // Physical swipe left: ignore/pass.
            case DismissDirection.endToStart:
              _handlePass();
              break;
            default:
              break;
          }
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF6A2A).withValues(alpha: 0.12),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Stack(
                      fit: StackFit.expand,
                      children: [
                        GestureDetector(
                          onTap: () => _openCandidateProfile(candidate),
                          child: photoUrl.isNotEmpty
                              ? ProgressiveDiscoverImage(
                                  photo: photoAsset,
                                  fit: BoxFit.cover,
                                  cacheWidth: imageCacheWidth,
                                  placeholder: _buildPhotoPlaceholder(),
                                )
                              : _buildPhotoPlaceholder(),
                        ),
                        if (candidate.photos.length > 1) ...[
                          Positioned(
                            top: 12,
                            left: 12,
                            right: 12,
                            child: Row(
                              children: List.generate(candidate.photos.length, (
                                index,
                              ) {
                                return Expanded(
                                  child: Container(
                                    height: 3,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: index == _activePhotoIndex
                                          ? Colors.white
                                          : Colors.white.withValues(alpha: 0.4),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            top: 35,
                            bottom: 120,
                            width: 72,
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTap: () => setState(() {
                                _activePhotoIndex = (_activePhotoIndex - 1)
                                    .clamp(0, candidate.photos.length - 1);
                              }),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            top: 35,
                            bottom: 120,
                            width: 72,
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTap: () => setState(() {
                                _activePhotoIndex = (_activePhotoIndex + 1)
                                    .clamp(0, candidate.photos.length - 1);
                              }),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: const [0.45, 0.70, 1.0],
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.40),
                                Colors.black.withValues(alpha: 0.88),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 20,
                      right: 80,
                      bottom: 24,
                      child: GestureDetector(
                        onTap: () => _openCandidateProfile(candidate),
                        behavior: HitTestBehavior.opaque,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // 1st line: Name, Age
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    '${candidate.displayName}, ${candidate.age}',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      letterSpacing: -0.3,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (candidate.isVerified) ...[
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.verified_rounded,
                                    color: Color(0xFFFF6A2A),
                                    size: 20,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),

                            // 2nd line: km away
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_rounded,
                                  color: Color(0xFFFF6A2A),
                                  size: 15,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  candidate.distanceKm != null
                                      ? '${candidate.distanceKm} km away'
                                      : ((candidate.city != null &&
                                                candidate.city!.isNotEmpty)
                                            ? candidate.city!
                                            : 'Nearby'),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withValues(alpha: 0.95),
                                  ),
                                ),
                              ],
                            ),

                            // 3rd line: Bio if added
                            if (candidate.bio.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                candidate.bio,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  color: Colors.white.withValues(alpha: 0.90),
                                  height: 1.35,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 18,
              bottom: 104,
              child: _buildCompatibilityButton(candidate),
            ),
            if (_lastActionCandidate != null)
              Positioned(left: 12, bottom: 110, child: _buildUndoButton()),
            Positioned(right: 12, bottom: 28, child: _buildRadiantLikeButton()),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoPlaceholder() {
    return Container(
      color: const Color(0xFFF3EDE8),
      alignment: Alignment.center,
      child: const Icon(
        Icons.person_rounded,
        size: 80,
        color: Color(0xFFD6CDC7),
      ),
    );
  }

  Widget _buildCompatibilityButton(DiscoveryCandidate candidate) {
    final isLoading = _loadingCompatibilityUserId == candidate.id;

    return Semantics(
      button: true,
      label: 'View compatibility',
      child: GestureDetector(
        onTap: isLoading ? null : () => _openCompatibility(candidate),
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF7F1),
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0xFFFF6A2A).withValues(alpha: 0.75),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: isLoading
              ? const SizedBox(
                  width: 21,
                  height: 21,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.3,
                    color: Color(0xFFFF6A2A),
                  ),
                )
              : const Icon(
                  Icons.science_rounded,
                  color: Color(0xFFFF6A2A),
                  size: 25,
                ),
        ),
      ),
    );
  }

  Future<void> _openCompatibility(DiscoveryCandidate candidate) async {
    final userId = candidate.id.trim();

    if (userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Compatibility is unavailable for this profile.'),
        ),
      );
      return;
    }

    if (_loadingCompatibilityUserId != null) return;

    setState(() => _loadingCompatibilityUserId = userId);

    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => CompatibilityAnalysisScreen(
            myProfile: _myProfile,
            candidate: candidate,
            repository: _compatibilityRepo,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open compatibility analysis.')),
      );
    } finally {
      if (mounted) {
        setState(() => _loadingCompatibilityUserId = null);
      }
    }
  }

  Widget _buildSwipeBackground({
    required Alignment alignment,
    required Color color,
    required IconData icon,
    required String label,
  }) {
    final isLeftAligned = alignment == Alignment.centerLeft;
    return Container(
      alignment: alignment,
      padding: EdgeInsets.only(
        left: isLeftAligned ? 28 : 0,
        right: isLeftAligned ? 0 : 28,
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 38),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUndoButton() {
    return GestureDetector(
      onTap: _handleUndo,
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Icon(
          Icons.undo_rounded,
          color: Color(0xFFFF6A2A),
          size: 27,
        ),
      ),
    );
  }

  Widget _buildRadiantLikeButton() {
    return GestureDetector(
      onTap: _handleLike,
      child: Container(
        width: 62,
        height: 62,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFFFF7A28), Color(0xFFFF4124)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF4124).withValues(alpha: 0.4),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: const Icon(
          Icons.favorite_rounded,
          color: Colors.white,
          size: 30,
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              'No Profiles to show !!',
              textAlign: TextAlign.center,
              style: GoogleFonts.fredoka(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: AppColors.lovyText,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              "You've caught up on everyone nearby.\nAdjust your filters or check back shortly for new people.",
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14.5,
                color: AppColors.lovyMuted,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),
            TextButton.icon(
              onPressed: () => _loadCandidates(),
              icon: const Icon(
                Icons.refresh_rounded,
                size: 20,
                color: Color(0xFFFF6A2A),
              ),
              label: Text(
                'Refresh Candidates',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFFF6A2A),
                ),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ],
        ),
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
          _buildNavItem(0, Icons.home_filled, 'Discover'),
          _buildNavItem(1, Icons.favorite_border_rounded, 'Matches'),
          _buildNavItem(2, Icons.chat_bubble_outline_rounded, 'Chat'),
          _buildNavItem(3, Icons.style_outlined, 'Feed'),
          _buildNavItem(4, Icons.person_outline_rounded, 'Profile'),
        ],
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _currentTabIndex == index;
    final color = isSelected
        ? const Color(0xFFFF6A2A)
        : const Color(0xFF757575);

    return InkWell(
      onTap: () {
        if (widget.onTabSelected != null) {
          widget.onTabSelected!(index);
          return;
        }
        if (index == 1) {
          Navigator.of(context).pushReplacementNamed(AuthRoutes.matches);
        } else if (index == 3) {
          Navigator.of(context).pushReplacementNamed(AuthRoutes.feed);
        } else if (index == 4) {
          Navigator.of(context).pushReplacementNamed(AuthRoutes.profile);
        } else {
          setState(() => _currentTabIndex = index);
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

  // ==========================================
  // IN-SCREEN ARROW SPOTLIGHT TOUR OVERLAY
  // ==========================================
  Widget _buildSpotlightTourOverlay() {
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final bottomNavHeight = widget.isEmbedded ? 0.0 : 66.0;
    final buttonBottom = bottomNavHeight + bottomPadding + 34.0;

    return Positioned.fill(
      child: Material(
        color: Colors.black.withValues(alpha: 0.72),
        child: Stack(
          children: [
            // STEP 0: Top-left Filter Button Pointer
            if (_guidanceStep == 0) ...[
              Positioned(
                top: topPadding + 6,
                left: 14,
                child: ScaleTransition(
                  scale: _pulseAnimation,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFFF6A2A),
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF6A2A).withValues(alpha: 0.6),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.tune_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: topPadding + 68,
                left: 20,
                right: 20,
                child: _buildTourTooltipCard(
                  arrowAlignment: Alignment.topLeft,
                  arrowIcon: Icons.arrow_upward_rounded,
                  stepNumber: '1 of 3',
                  title: 'Filter Matches',
                  desc:
                      'Tap here anytime to customize preferred age, distance, and gender preferences.',
                  onNext: () => setState(() => _guidanceStep = 1),
                  onSkip: _dismissGuidance,
                ),
              ),
            ],

            // STEP 1: Main Card Profile View & Gestures
            if (_guidanceStep == 1) ...[
              Positioned(
                top: topPadding + 70,
                left: 20,
                right: 20,
                bottom: 120,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: const Color(0xFFFF6A2A),
                      width: 2.5,
                    ),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ScaleTransition(
                          scale: _pulseAnimation,
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF6A2A),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFFFF6A2A,
                                  ).withValues(alpha: 0.4),
                                  blurRadius: 20,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.touch_app_rounded,
                              color: Colors.white,
                              size: 40,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.arrow_back_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Swipe Left: Pass',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Row(
                                children: [
                                  Text(
                                    'Swipe Right: Like',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                  SizedBox(width: 4),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 110,
                left: 20,
                right: 20,
                child: _buildTourTooltipCard(
                  arrowAlignment: Alignment.topCenter,
                  arrowIcon: Icons.touch_app_rounded,
                  stepNumber: '2 of 3',
                  title: 'Tap to View Profile',
                  desc:
                      'Tap anywhere on the card to open their full profile with high-res photos, bio, passions, and lifestyle.',
                  onNext: () => setState(() => _guidanceStep = 2),
                  onSkip: _dismissGuidance,
                ),
              ),
            ],

            // STEP 2: Radiant Like Button
            if (_guidanceStep == 2) ...[
              Positioned(
                bottom: buttonBottom - 4,
                right: 24,
                child: ScaleTransition(
                  scale: _pulseAnimation,
                  child: Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(
                            0xFFFF4124,
                          ).withValues(alpha: 0.85),
                          blurRadius: 24,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: buttonBottom + 85,
                left: 20,
                right: 20,
                child: _buildTourTooltipCard(
                  arrowAlignment: Alignment.bottomRight,
                  arrowIcon: Icons.arrow_downward_rounded,
                  stepNumber: '3 of 3',
                  title: 'Send a Like',
                  desc:
                      'Tap the heart button to send an instant like. When you both like each other, you match instantly and chat unlocks!',
                  nextButtonText: "Got it! Let's Go",
                  onNext: _dismissGuidance,
                  onSkip: _dismissGuidance,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTourTooltipCard({
    required Alignment arrowAlignment,
    required IconData arrowIcon,
    required String stepNumber,
    required String title,
    required String desc,
    String nextButtonText = 'Next',
    required VoidCallback onNext,
    required VoidCallback onSkip,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF2EC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Step $stepNumber',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFFFF6A2A),
                  ),
                ),
              ),
              TextButton(
                onPressed: onSkip,
                child: const Text(
                  'Skip Tour',
                  style: TextStyle(color: Color(0xFF888888), fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: GoogleFonts.fredoka(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.lovyText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            desc,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13.5,
              color: const Color(0xFF555555),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onNext,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6A2A),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              child: Text(
                nextButtonText,
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
