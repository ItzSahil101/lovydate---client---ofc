import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../../stories/data/stories_repository.dart';
import '../../../stories/models/story.dart';
import '../../../stories/models/music_track.dart';
import '../../../stories/presentation/screens/story_viewer_screen.dart';
import '../../../stories/presentation/widgets/animated_story_ring.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_config.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/image_viewer_screen.dart';
import '../../../../core/widgets/lovy_primary_button.dart';
import '../../../auth/auth_routes.dart';
import '../../../notifications/data/notification_repository.dart';
import '../../../notifications/presentation/screens/notifications_screen.dart';
import '../../../profile/data/profile_repository.dart';
import 'package:lovydate/features/profile/presentation/screens/user_profile_detail_screen.dart';
import '../../data/feed_repository.dart';
import '../../models/feed_post.dart';
import '../../models/post_comment.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

class _StoryThumbnailPlaceholder extends StatelessWidget {
  const _StoryThumbnailPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF633B79), Color(0xFFE1306C), Color(0xFFFF8A50)],
        ),
      ),
    );
  }
}

class _StoryThumbnail extends StatefulWidget {
  final String imageUrl;
  final String? lqipUrl;
  final String? previewUrl;
  final bool isVideo;
  final Future<Uint8List?>? videoThumbnail;
  final Map<String, String> headers;

  const _StoryThumbnail({
    required this.imageUrl,
    this.lqipUrl,
    this.previewUrl,
    required this.isVideo,
    required this.videoThumbnail,
    required this.headers,
  });

  @override
  State<_StoryThumbnail> createState() => _StoryThumbnailState();
}

class _StoryThumbnailState extends State<_StoryThumbnail> {
  int _visibleIndex = -1;
  int? _activeIndex = 0;
  final Set<int> _reportedLoads = {};
  final Set<int> _reportedErrors = {};

  List<String> get _imageUrls {
    final urls = <String>[
      if (widget.lqipUrl?.trim().isNotEmpty == true) widget.lqipUrl!.trim(),
      if (widget.previewUrl?.trim().isNotEmpty == true)
        widget.previewUrl!.trim(),
      if (widget.imageUrl.trim().isNotEmpty) widget.imageUrl.trim(),
    ];

    return urls.toSet().toList();
  }

  @override
  void didUpdateWidget(covariant _StoryThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.lqipUrl != widget.lqipUrl ||
        oldWidget.previewUrl != widget.previewUrl ||
        oldWidget.isVideo != widget.isVideo) {
      _visibleIndex = -1;
      _activeIndex = 0;
      _reportedLoads.clear();
      _reportedErrors.clear();
    }
  }

  void _onImageLoaded(int index) {
    if (!mounted || _activeIndex != index) return;

    setState(() {
      _visibleIndex = index;
      _activeIndex = index + 1 < _imageUrls.length ? index + 1 : null;
    });
  }

  void _onImageError(int index) {
    if (!mounted || _activeIndex != index) return;

    setState(() {
      _activeIndex = index + 1 < _imageUrls.length ? index + 1 : null;
    });
  }

  Widget _fadeInImage(
    BuildContext context,
    Widget child,
    int? frame,
    bool wasSynchronouslyLoaded,
  ) {
    return AnimatedOpacity(
      opacity: wasSynchronouslyLoaded || frame != null ? 1 : 0,
      duration: const Duration(milliseconds: 250),
      child: child,
    );
  }

  Widget _networkImage(int index) {
    final urls = _imageUrls;
    final isLoading = _activeIndex == index;

    return Image.network(
      urls[index],
      key: ValueKey('story-thumbnail-$index-${urls[index]}'),
      headers: widget.headers,
      fit: BoxFit.cover,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (isLoading &&
            (wasSynchronouslyLoaded || frame != null) &&
            _reportedLoads.add(index)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _onImageLoaded(index);
          });
        }

        return _fadeInImage(context, child, frame, wasSynchronouslyLoaded);
      },
      errorBuilder: (context, error, stackTrace) {
        if (isLoading && _reportedErrors.add(index)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _onImageError(index);
          });
        }

        return const SizedBox.shrink();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isVideo) {
      return FutureBuilder<Uint8List?>(
        future: widget.videoThumbnail,
        builder: (context, snapshot) {
          if (snapshot.data == null) {
            return const _StoryThumbnailPlaceholder();
          }

          return Image.memory(
            snapshot.data!,
            fit: BoxFit.cover,
            frameBuilder: _fadeInImage,
          );
        },
      );
    }

    final urls = _imageUrls;

    return Stack(
      fit: StackFit.expand,
      children: [
        const _StoryThumbnailPlaceholder(),
        if (_visibleIndex >= 0 && _visibleIndex < urls.length)
          _networkImage(_visibleIndex),
        if (_activeIndex != null &&
            _activeIndex != _visibleIndex &&
            _activeIndex! < urls.length)
          _networkImage(_activeIndex!),
      ],
    );
  }
}

class FeedScreen extends StatefulWidget {
  final FeedRepository? feedRepository;
  final NotificationRepository? notificationRepository;
  final ProfileRepository? profileRepository;
  final bool isEmbedded;
  final Function(int)? onTabSelected;

  const FeedScreen({
    super.key,
    this.feedRepository,
    this.notificationRepository,
    this.profileRepository,
    this.isEmbedded = false,
    this.onTabSelected,
  });

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  late final FeedRepository _feedRepo;
  late final NotificationRepository _notificationRepo;
  late final ProfileRepository _profileRepo;
  late final StoriesRepository _storiesRepo;
  List<StoryUser> _storyUsers = [];
  final Map<String, Future<Uint8List?>> _storyThumbnailCache = {};
  bool _isLoadingStories = false;
  bool _showStories = false;
  final ImagePicker _picker = ImagePicker();
  List<FeedPost> _posts = [];
  final Map<String, bool> _pendingLikeStates = {};
  final Set<String> _persistedLikedPostIds = {};
  final Set<String> _likeRequestsInFlight = {};
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _currentPage = 1;

  final ScrollController _feedScrollController = ScrollController();
  int _unreadNotificationCount = 0;
  String _currentUserId = '';

  @override
  void initState() {
    super.initState();
    _feedRepo = widget.feedRepository ?? FeedRepository();
    _notificationRepo =
        widget.notificationRepository ?? NotificationRepository();
    _profileRepo = widget.profileRepository ?? ProfileRepository();
    _storiesRepo = StoriesRepository();
    if (FeedRepository.isCacheValid && FeedRepository.cachedFeed != null) {
      _posts = _applyPendingLikes(FeedRepository.cachedFeed!);
      _isLoading = false;
    }
    _feedScrollController.addListener(_onFeedScroll);
    _initData();
  }

  @override
  void dispose() {
    _feedScrollController.removeListener(_onFeedScroll);
    _feedScrollController.dispose();
    super.dispose();
  }

  Future<Uint8List?> _getStoryVideoThumbnail(Story story) {
    return _storyThumbnailCache.putIfAbsent(story.id, () async {
      try {
        final token = ApiClient().accessToken;
        return await VideoThumbnail.thumbnailData(
          video: story.mediaUrl,
          imageFormat: ImageFormat.JPEG,
          maxWidth: 600,
          quality: 75,
          headers: {
            if (token != null && token.isNotEmpty)
              'Authorization': 'Bearer $token',
          },
        );
      } catch (e) {
        debugPrint('STORY THUMBNAIL ERROR: $e');
        return null;
      }
    });
  }

  Future<void> _loadStories() async {
    if (_isLoadingStories || !mounted) return;

    _isLoadingStories = true;
    try {
      final stories = await _storiesRepo.fetchStories();
      if (!mounted) return;

      setState(() {
        _storyUsers = stories;
      });
    } catch (e) {
      debugPrint('STORIES LOAD ERROR: $e');
    } finally {
      _isLoadingStories = false;
    }
  }

  Future<void> _initData() async {
    await _loadCurrentUser();
    await _loadStories();
    _loadUnreadNotifications();
    await _loadFeed();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final myProfile = await _profileRepo.getMyProfile();
      if (myProfile != null && mounted) {
        setState(() {
          _currentUserId = myProfile.userId;
        });
        await _loadPersistedLikedPosts();
      }
    } catch (_) {}
  }

  Future<void> _loadUnreadNotifications() async {
    final count = await _notificationRepo.fetchUnreadCount();
    if (mounted) {
      setState(() {
        _unreadNotificationCount = count;
      });
    }
  }

  String get _likedPostsStorageKey => 'feed_liked_post_ids_$_currentUserId';

  Future<void> _loadPersistedLikedPosts() async {
    if (_currentUserId.isEmpty) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedIds = prefs.getStringList(_likedPostsStorageKey) ?? [];

      if (!mounted) return;

      setState(() {
        _persistedLikedPostIds
          ..clear()
          ..addAll(savedIds);
        _posts = _applyPendingLikes(_posts);
      });
    } catch (e) {
      debugPrint('SAVED LIKES LOAD ERROR: $e');
    }
  }

  Future<void> _savePersistedLikedPosts() async {
    if (_currentUserId.isEmpty) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _likedPostsStorageKey,
        _persistedLikedPostIds.toList(),
      );
    } catch (e) {
      debugPrint('SAVED LIKES SAVE ERROR: $e');
    }
  }

  List<FeedPost> _applyPendingLikes(List<FeedPost> posts) {
    return posts.map((post) {
      final desiredLike =
          _pendingLikeStates[post.id] ??
          (_persistedLikedPostIds.contains(post.id) ? true : null);
      if (desiredLike == null || post.isLiked == desiredLike) {
        return post;
      }

      final count = post.likesCount + (desiredLike ? 1 : -1);
      return post.copyWith(
        isLiked: desiredLike,
        likesCount: count < 0 ? 0 : count,
      );
    }).toList();
  }

  Future<void> _loadFeed({bool forceRefresh = false}) async {
    if (!mounted) return;

    if (!forceRefresh &&
        FeedRepository.isCacheValid &&
        FeedRepository.cachedFeed != null &&
        FeedRepository.cachedFeed!.isNotEmpty) {
      setState(() {
        _posts = _applyPendingLikes(FeedRepository.cachedFeed!);
        _currentPage = (_posts.length / 15).ceil();
        _hasMore = _posts.length >= 15;
        _isLoading = false;
        _isLoadingMore = false;
      });
      return;
    }

    if (_posts.isEmpty) {
      setState(() => _isLoading = true);
    }

    try {
      final result = await _feedRepo.fetchFeedPage(
        page: 1,
        limit: 15,
        forceRefresh: forceRefresh,
      );

      if (!mounted) return;

      setState(() {
        // Preserve existing posts if a refresh returns no items.
        if (result.items.isNotEmpty || _posts.isEmpty) {
          _posts = _applyPendingLikes(result.items);
        }

        _currentPage = (_posts.length / 15).ceil();
        _hasMore = result.hasMore;
        _isLoading = false;
        _isLoadingMore = false;
      });
    } catch (e) {
      debugPrint('FEED SCREEN ERROR: $e');

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  void _onFeedScroll() {
    if (!_feedScrollController.hasClients) return;

    if (_feedScrollController.position.extentAfter < 500) {
      _loadMoreFeed();
    }
  }

  Future<void> _loadMoreFeed() async {
    if (_isLoadingMore || !_hasMore || _isLoading || !mounted) {
      return;
    }

    setState(() => _isLoadingMore = true);

    final nextPage = _currentPage + 1;

    try {
      final result = await _feedRepo.fetchFeedPage(page: nextPage, limit: 15);

      if (!mounted) return;

      setState(() {
        final existingIds = _posts.map((post) => post.id).toSet();

        for (final post in _applyPendingLikes(result.items)) {
          if (existingIds.add(post.id)) {
            _posts.add(post);
          }
        }

        if (result.items.isEmpty) {
          _hasMore = false;
        } else {
          _currentPage = nextPage;
          _hasMore = result.hasMore;
        }

        _isLoadingMore = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  Future<void> _handleToggleLike(int index) async {
    if (index >= _posts.length) return;

    final post = _posts[index];
    if (!_likeRequestsInFlight.add(post.id)) return;

    final bool willLike = !post.isLiked;
    final int newCount = willLike
        ? post.likesCount + 1
        : (post.likesCount > 0 ? post.likesCount - 1 : 0);

    final optimisticPost = post.copyWith(
      isLiked: willLike,
      likesCount: newCount,
    );

    _pendingLikeStates[post.id] = willLike;

    setState(() {
      final currentIndex = _posts.indexWhere((p) => p.id == post.id);
      if (currentIndex != -1) {
        _posts[currentIndex] = optimisticPost;
      }
    });

    FeedRepository.updateCachedPost(optimisticPost);

    final success = await _feedRepo.toggleLike(post.id);

    if (success) {
      if (willLike) {
        _persistedLikedPostIds.add(post.id);
      } else {
        _persistedLikedPostIds.remove(post.id);
      }
      await _savePersistedLikedPosts();
    }

    if (!mounted) return;

    _likeRequestsInFlight.remove(post.id);

    if (success) {
      _pendingLikeStates.remove(post.id);
      return;
    }

    _pendingLikeStates.remove(post.id);

    setState(() {
      final currentIndex = _posts.indexWhere((p) => p.id == post.id);
      if (currentIndex != -1) {
        final current = _posts[currentIndex];
        final rollbackCount = current.likesCount + (post.isLiked ? 1 : -1);

        final restored = current.copyWith(
          isLiked: post.isLiked,
          likesCount: rollbackCount < 0 ? 0 : rollbackCount,
        );

        _posts[currentIndex] = restored;
        FeedRepository.updateCachedPost(restored);
      }
    });

    debugPrint('Feed like failed for post: ');
  }

  void _openNotificationsScreen() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NotificationsScreen(
          notificationRepository: _notificationRepo,
          profileRepository: _profileRepo,
        ),
      ),
    );
    _loadUnreadNotifications();
  }

  void _showPostOptionsMenu(FeedPost post, int index) {
    final bool isMyPost =
        _currentUserId.isNotEmpty && post.userId == _currentUserId;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD6CDC7),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (isMyPost || _currentUserId.isEmpty)
                  ListTile(
                    leading: const Icon(
                      Icons.edit_outlined,
                      color: Color(0xFFFF6A2A),
                    ),
                    title: const Text(
                      'Edit Post',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _openEditPostSheet(post, index);
                    },
                  ),
                ListTile(
                  leading: const Icon(
                    Icons.flag_outlined,
                    color: Color(0xFFFF6A2A),
                  ),
                  title: const Text(
                    'Report Post',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showReportDialog(post);
                  },
                ),
                if (isMyPost || _currentUserId.isEmpty)
                  ListTile(
                    leading: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.red,
                    ),
                    title: const Text(
                      'Delete Post',
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _confirmDeletePost(post, index);
                    },
                  ),
                if (!isMyPost && _currentUserId.isNotEmpty)
                  ListTile(
                    leading: const Icon(
                      Icons.block_outlined,
                      color: Colors.red,
                    ),
                    title: const Text(
                      'Block User',
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _blockPostAuthor(post);
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _blockPostAuthor(FeedPost post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Block ${post.authorName}?',
          style: GoogleFonts.fredoka(fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'They will no longer be able to see your profile, message you, or interact with your posts.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Block User',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final res = await ApiClient().post(
        '/blocks',
        body: {'targetUserId': post.userId},
      );

      if (!mounted) return;

      if (res.isSuccess) {
        setState(() {
          _posts.removeWhere((p) => p.userId == post.userId);
        });

        FeedRepository.cachedFeed?.removeWhere((p) => p.userId == post.userId);

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Blocked ${post.authorName}')));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res.errorMessage ?? 'Could not block this user.'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Something went wrong. Please try again.'),
          ),
        );
      }
    }
  }

  void _confirmDeletePost(FeedPost post, int index) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Delete Post?',
          style: GoogleFonts.fredoka(fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Are you sure you want to delete this post? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Color(0xFF757575)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final success = await _feedRepo.deletePost(post.id);
              if (success && mounted) {
                setState(() {
                  _posts.removeAt(index);
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Post deleted successfully'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: const Text(
              'Delete',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showReportDialog(FeedPost post) {
    final reasons = [
      'Inappropriate content',
      'Spam or fake profile',
      'Harassment or hate speech',
      'Underage user',
      'Other',
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD6CDC7),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Report Post',
                  style: GoogleFonts.fredoka(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lovyText,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ...reasons.map(
                  (r) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      r,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () async {
                      Navigator.of(ctx).pop();
                      await _feedRepo.reportPost(post.id, reason: r);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Thank you! Report submitted for review.',
                            ),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openMentionedUserProfile(String username) async {
    final clean = username.replaceAll(RegExp(r'^@|[^\w\.\-\s]'), '').trim();
    if (clean.isEmpty) return;

    var profile = await _feedRepo.getProfileByName(clean);
    if (profile == null && clean.contains('_')) {
      profile = await _feedRepo.getProfileByName(clean.replaceAll('_', ' '));
    }
    if (!mounted) return;

    if (profile != null) {
      final targetProfile = profile;
      final result = await UserProfileDetailScreen.show(context, targetProfile);
      if (!mounted) return;
      final isBlocked =
          result == true || (result is Map && result['action'] == 'block');
      if (isBlocked) {
        setState(() {
          _posts.removeWhere(
            (p) =>
                p.userId == targetProfile.userId ||
                p.authorName.toLowerCase() ==
                    targetProfile.displayName.toLowerCase(),
          );
        });
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Profile for @$clean not found'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _openCommentsSheet(FeedPost post, int postIndex) {
    final commentController = TextEditingController();
    final commentFocusNode = FocusNode();
    List<PostComment> comments = [];
    List<MentionUser> mentionSuggestions = [];
    PostComment? replyingToComment;
    bool isLoadingComments = true;
    bool isSending = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (isLoadingComments) {
            _feedRepo.fetchComments(post.id).then((items) {
              setSheetState(() {
                comments = items;
                isLoadingComments = false;
              });
            });
          }

          void handleCommentTextChange(String value) async {
            final lastWord = value.split(' ').last;
            if (lastWord.startsWith('@')) {
              final q = lastWord.substring(1);
              final results = await _feedRepo.searchUsers(q);
              setSheetState(() {
                mentionSuggestions = results;
              });
            } else {
              if (mentionSuggestions.isNotEmpty) {
                setSheetState(() {
                  mentionSuggestions = [];
                });
              }
            }
          }

          void insertMention(MentionUser user) {
            final words = commentController.text.split(' ');
            words.removeLast();
            final tag = user.displayName.contains(' ')
                ? user.displayName.replaceAll(' ', '_')
                : user.displayName;
            words.add('@$tag ');
            commentController.text = words.join(' ');
            commentController.selection = TextSelection.fromPosition(
              TextPosition(offset: commentController.text.length),
            );
            setSheetState(() {
              mentionSuggestions = [];
            });
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Material(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.65,
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD6CDC7),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Comments (${post.commentsCount})',
                      style: GoogleFonts.fredoka(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.lovyText,
                      ),
                    ),
                    const Divider(),
                    Expanded(
                      child: isLoadingComments
                          ? const Center(
                              child: CircularProgressIndicator(
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFFFF6A2A),
                                ),
                              ),
                            )
                          : comments.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 40,
                                    color: Color(0xFFD6CDC7),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'No comments yet',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.lovyMuted,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              itemCount: comments.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (ctx, idx) {
                                final c = comments[idx];
                                final isReply =
                                    c.parentCommentId != null &&
                                    c.parentCommentId!.isNotEmpty;
                                final currentUserId =
                                    ApiClient().currentUserId ?? '';
                                final canDelete =
                                    c.userId == currentUserId ||
                                    post.userId == currentUserId;

                                void showCommentOptions() {
                                  showModalBottomSheet(
                                    context: context,
                                    backgroundColor: Colors.transparent,
                                    builder: (modalCtx) => Material(
                                      color: Colors.white,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(20),
                                      ),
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
                                                borderRadius:
                                                    BorderRadius.circular(2),
                                              ),
                                            ),
                                            ListTile(
                                              leading: const Icon(
                                                Icons.copy_rounded,
                                                color: Color(0xFF555555),
                                              ),
                                              title: const Text('Copy Comment'),
                                              onTap: () {
                                                Clipboard.setData(
                                                  ClipboardData(
                                                    text: c.commentText,
                                                  ),
                                                );
                                                Navigator.of(modalCtx).pop();
                                                ScaffoldMessenger.of(
                                                  context,
                                                ).showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      'Comment copied to clipboard',
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                            if (canDelete)
                                              ListTile(
                                                leading: const Icon(
                                                  Icons.delete_outline_rounded,
                                                  color: Colors.red,
                                                ),
                                                title: const Text(
                                                  'Delete Comment',
                                                  style: TextStyle(
                                                    color: Colors.red,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                onTap: () async {
                                                  Navigator.of(modalCtx).pop();
                                                  final ok = await _feedRepo
                                                      .deleteComment(
                                                        post.id,
                                                        c.id,
                                                      );
                                                  if (ok) {
                                                    setSheetState(() {
                                                      comments.removeWhere(
                                                        (item) =>
                                                            item.id == c.id,
                                                      );
                                                    });
                                                    setState(() {
                                                      _posts[postIndex] = post.copyWith(
                                                        commentsCount:
                                                            post.commentsCount >
                                                                0
                                                            ? post.commentsCount -
                                                                  1
                                                            : 0,
                                                      );
                                                    });
                                                    if (mounted) {
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        const SnackBar(
                                                          content: Text(
                                                            'Comment deleted',
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  }
                                                },
                                              ),
                                            const SizedBox(height: 8),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }

                                return GestureDetector(
                                  onLongPress: showCommentOptions,
                                  behavior: HitTestBehavior.opaque,
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      left: isReply ? 24.0 : 0.0,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        GestureDetector(
                                          onTap: () =>
                                              _openMentionedUserProfile(
                                                c.authorName,
                                              ),
                                          child: ClipOval(
                                            child: SizedBox(
                                              width: isReply ? 30 : 36,
                                              height: isReply ? 30 : 36,
                                              child: _buildImageWidget(
                                                c.authorAvatar,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              if (isReply &&
                                                  c.replyToUserName != null &&
                                                  c
                                                      .replyToUserName!
                                                      .isNotEmpty) ...[
                                                Row(
                                                  children: [
                                                    const Icon(
                                                      Icons.reply_rounded,
                                                      size: 13,
                                                      color: Color(0xFFFF6A2A),
                                                    ),
                                                    const SizedBox(width: 3),
                                                    Text(
                                                      'Replying to @${c.replyToUserName}',
                                                      style:
                                                          GoogleFonts.plusJakartaSans(
                                                            fontSize: 11,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: const Color(
                                                              0xFFFF6A2A,
                                                            ),
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                              ],
                                              Row(
                                                children: [
                                                  GestureDetector(
                                                    onTap: () =>
                                                        _openMentionedUserProfile(
                                                          c.authorName,
                                                        ),
                                                    child: Text(
                                                      c.authorName,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontSize: 13.5,
                                                      ),
                                                    ),
                                                  ),
                                                  if (c.timeAgo.isNotEmpty) ...[
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      c.timeAgo,
                                                      style: const TextStyle(
                                                        color: Color(
                                                          0xFF8E8E93,
                                                        ),
                                                        fontSize: 11.5,
                                                      ),
                                                    ),
                                                  ],
                                                  const Spacer(),
                                                  GestureDetector(
                                                    onTap: showCommentOptions,
                                                    child: const Padding(
                                                      padding:
                                                          EdgeInsets.symmetric(
                                                            horizontal: 4,
                                                          ),
                                                      child: Icon(
                                                        Icons
                                                            .more_horiz_rounded,
                                                        size: 16,
                                                        color: Color(
                                                          0xFFB0A8A2,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              _buildMentionableText(
                                                c.commentText,
                                              ),
                                              const SizedBox(height: 4),
                                              GestureDetector(
                                                onTap: () {
                                                  setSheetState(() {
                                                    replyingToComment = c;
                                                    final tag =
                                                        '@${c.authorName.replaceAll(' ', '_')} ';
                                                    if (!commentController.text
                                                        .startsWith(tag)) {
                                                      commentController.text =
                                                          '$tag${commentController.text}';
                                                      commentController
                                                              .selection =
                                                          TextSelection.fromPosition(
                                                            TextPosition(
                                                              offset:
                                                                  commentController
                                                                      .text
                                                                      .length,
                                                            ),
                                                          );
                                                    }
                                                  });
                                                  commentFocusNode
                                                      .requestFocus();
                                                },
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      Icons.reply_rounded,
                                                      size: 13,
                                                      color: Color(0xFFFF6A2A),
                                                    ),
                                                    const SizedBox(width: 3),
                                                    Text(
                                                      'Reply',
                                                      style:
                                                          GoogleFonts.plusJakartaSans(
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: const Color(
                                                              0xFFFF6A2A,
                                                            ),
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    if (mentionSuggestions.isNotEmpty)
                      _buildMentionSuggestionsBar(
                        mentionSuggestions,
                        insertMention,
                      ),
                    if (replyingToComment != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        color: const Color(0xFFFFF2EC),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.reply_rounded,
                              size: 16,
                              color: Color(0xFFFF6A2A),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Replying to ${replyingToComment!.authorName}',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFFFF6A2A),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            GestureDetector(
                              onTap: () =>
                                  setSheetState(() => replyingToComment = null),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: Color(0xFFFF6A2A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    SafeArea(
                      top: false,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          border: Border(
                            top: BorderSide(color: Color(0xFFF3ECE6)),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: commentController,
                                focusNode: commentFocusNode,
                                onChanged: handleCommentTextChange,
                                decoration: InputDecoration(
                                  hintText: replyingToComment != null
                                      ? 'Reply to ${replyingToComment!.authorName}...'
                                      : 'Add a comment... (use @ to mention)',
                                  filled: true,
                                  fillColor: const Color(0xFFFBF6F2),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: isSending
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              Color(0xFFFF6A2A),
                                            ),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.send_rounded,
                                      color: Color(0xFFFF6A2A),
                                    ),
                              onPressed: isSending
                                  ? null
                                  : () async {
                                      final text = commentController.text
                                          .trim();
                                      if (text.isEmpty) return;

                                      setSheetState(() => isSending = true);
                                      final newComment = await _feedRepo
                                          .addComment(
                                            post.id,
                                            text,
                                            parentCommentId:
                                                replyingToComment?.id,
                                          );
                                      if (newComment != null) {
                                        commentController.clear();
                                        setSheetState(() {
                                          comments.add(newComment);
                                          replyingToComment = null;
                                          isSending = false;
                                          mentionSuggestions = [];
                                        });
                                        setState(() {
                                          _posts[postIndex] = post.copyWith(
                                            commentsCount:
                                                post.commentsCount + 1,
                                          );
                                        });
                                      } else {
                                        setSheetState(() => isSending = false);
                                      }
                                    },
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
        },
      ),
    );
  }

  Future<XFile> _prepareFeedImage(XFile file) async {
    if (kIsWeb || file.path.isEmpty) return file;

    try {
      final compressedBytes = await FlutterImageCompress.compressWithFile(
        file.path,
        minWidth: 2048,
        minHeight: 2048,
        quality: 82,
        format: CompressFormat.jpeg,
      );

      if (compressedBytes == null || compressedBytes.isEmpty) {
        return file;
      }

      return XFile.fromData(
        compressedBytes,
        name: 'feed_${DateTime.now().millisecondsSinceEpoch}.jpg',
        mimeType: 'image/jpeg',
      );
    } catch (e) {
      debugPrint('FEED IMAGE COMPRESSION ERROR: $e');
      return file;
    }
  }

  void _openCreatePostSheet() {
    final textController = TextEditingController();
    final pollQuestionController = TextEditingController();
    final pollOptionControllers = <TextEditingController>[
      TextEditingController(),
      TextEditingController(),
    ];
    bool isPoll = false;
    const defaultLocation = '';
    final locationController = TextEditingController(text: defaultLocation);
    List<String> uploadedPhotos = [];
    List<MentionUser> mentionSuggestions = [];
    bool isUploading = false;
    bool isDetectingLocation = true;
    bool locationLookupStarted = false;
    bool hasDetectedLocation = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (!locationLookupStarted) {
            locationLookupStarted = true;
            Future.microtask(() async {
              try {
                final city = await LocationService.getCurrentCity();
                if (!ctx.mounted) return;
                setSheetState(() {
                  if (city != null && city.trim().isNotEmpty) {
                    locationController.text = city.trim();
                    hasDetectedLocation = true;
                  }
                  isDetectingLocation = false;
                });
              } catch (_) {
                if (!ctx.mounted) return;
                setSheetState(() => isDetectingLocation = false);
              }
            });
          }
          void handleTextChange(String value) async {
            final lastWord = value.split(' ').last;
            if (lastWord.startsWith('@')) {
              final q = lastWord.substring(1);
              final results = await _feedRepo.searchUsers(q);
              setSheetState(() {
                mentionSuggestions = results;
              });
            } else {
              if (mentionSuggestions.isNotEmpty) {
                setSheetState(() {
                  mentionSuggestions = [];
                });
              }
            }
          }

          void insertMention(MentionUser user) {
            final words = textController.text.split(' ');
            words.removeLast();
            final tag = user.displayName.contains(' ')
                ? user.displayName.replaceAll(' ', '_')
                : user.displayName;
            words.add('@$tag ');
            textController.text = words.join(' ');
            textController.selection = TextSelection.fromPosition(
              TextPosition(offset: textController.text.length),
            );
            setSheetState(() {
              mentionSuggestions = [];
            });
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Material(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 38,
                            height: 4,
                            decoration: BoxDecoration(
                              color: const Color(0xFFD6CDC7),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Create Post',
                          style: GoogleFonts.fredoka(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppColors.lovyText,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () =>
                                    setSheetState(() => isPoll = false),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: !isPoll
                                      ? const Color(0xFFFFF2EC)
                                      : Colors.white,
                                  side: BorderSide(
                                    color: !isPoll
                                        ? const Color(0xFFFF6A2A)
                                        : const Color(0xFFEADBCE),
                                  ),
                                ),
                                child: const Text('Post'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () =>
                                    setSheetState(() => isPoll = true),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: isPoll
                                      ? const Color(0xFFFFF2EC)
                                      : Colors.white,
                                  side: BorderSide(
                                    color: isPoll
                                        ? const Color(0xFFFF6A2A)
                                        : const Color(0xFFEADBCE),
                                  ),
                                ),
                                child: const Text('Poll'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        if (!isPoll) ...[
                          TextField(
                            controller: textController,
                            maxLines: 3,
                            onChanged: handleTextChange,
                            decoration: InputDecoration(
                              hintText:
                                  'What'
                                  's on your mind? Tag friends with @Jane #Vibes',
                              filled: true,
                              fillColor: const Color(0xFFFBF6F2),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(
                                  color: Color(0xFFEADBCE),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(
                                  color: Color(0xFFFF6A2A),
                                  width: 1.8,
                                ),
                              ),
                            ),
                          ),
                          if (mentionSuggestions.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            _buildMentionSuggestionsBar(
                              mentionSuggestions,
                              insertMention,
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          if (isDetectingLocation) ...[
                            const Row(
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFFFF6A2A),
                                  ),
                                ),
                                SizedBox(width: 10),
                                Text("Detecting your location..."),
                              ],
                            ),
                          ] else if (hasDetectedLocation) ...[
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_rounded,
                                  color: Color(0xFFFF6A2A),
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(locationController.text)),
                              ],
                            ),
                          ] else ...[
                            TextField(
                              controller: locationController,
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.location_on_rounded),
                                hintText: 'Enter your location',
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          if (uploadedPhotos.isNotEmpty) ...[
                            SizedBox(
                              height: 80,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: uploadedPhotos.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (ctx, idx) => Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: CachedNetworkImage(
                                        imageUrl: ApiConfig.resolveImageUrl(
                                          uploadedPhotos[idx],
                                        ),
                                        width: 80,
                                        height: 80,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 240,
                                        fadeInDuration: const Duration(
                                          milliseconds: 150,
                                        ),
                                        placeholder: (_, _) => Container(
                                          width: 80,
                                          height: 80,
                                          color: const Color(0xFFF0DFD7),
                                        ),
                                        errorWidget: (_, _, _) => Container(
                                          width: 80,
                                          height: 80,
                                          color: const Color(0xFFF0DFD7),
                                          child: const Icon(
                                            Icons.image_rounded,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 2,
                                      right: 2,
                                      child: GestureDetector(
                                        onTap: () {
                                          setSheetState(() {
                                            uploadedPhotos.removeAt(idx);
                                          });
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: const BoxDecoration(
                                            color: Colors.black54,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.close_rounded,
                                            color: Colors.white,
                                            size: 14,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          OutlinedButton.icon(
                            onPressed:
                                (isUploading || uploadedPhotos.length >= 6)
                                ? null
                                : () async {
                                    final remaining = 6 - uploadedPhotos.length;
                                    final pickedList = await _picker
                                        .pickMultiImage(
                                          limit: remaining,
                                          imageQuality: 85,
                                          maxWidth: 2048,
                                          maxHeight: 2048,
                                        );
                                    if (pickedList.isNotEmpty) {
                                      setSheetState(() => isUploading = true);
                                      for (final picked in pickedList.take(
                                        remaining,
                                      )) {
                                        final preparedImage =
                                            await _prepareFeedImage(picked);

                                        final res = await ApiClient()
                                            .uploadPhoto(
                                              preparedImage,
                                              forFeed: true,
                                            );
                                        if (res.isSuccess && res.data != null) {
                                          uploadedPhotos.add(res.data!);
                                        } else {
                                          if (ctx.mounted) {
                                            ScaffoldMessenger.of(
                                              ctx,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  res.errorMessage ??
                                                      'Photo upload failed.',
                                                ),
                                              ),
                                            );
                                          }
                                          break;
                                        }
                                      }
                                      setSheetState(() => isUploading = false);
                                    }
                                  },
                            icon: const Icon(
                              Icons.add_photo_alternate_outlined,
                              color: Color(0xFFFF6A2A),
                            ),
                            label: Text(
                              isUploading
                                  ? 'Uploading...'
                                  : 'Add Photos (${uploadedPhotos.length}/6)',
                              style: const TextStyle(
                                color: Color(0xFFFF6A2A),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFFF6A2A)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ],
                        if (isPoll) ...[
                          TextField(
                            controller: pollQuestionController,
                            maxLength: 180,
                            maxLines: 2,
                            decoration: InputDecoration(
                              labelText: 'Poll question',
                              hintText: 'Ask your community...',
                              filled: true,
                              fillColor: const Color(0xFFFBF6F2),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'Poll options',
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700,
                              color: AppColors.lovyText,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...pollOptionControllers.asMap().entries.map((entry) {
                            final index = entry.key;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: entry.value,
                                      maxLength: 80,
                                      decoration: InputDecoration(
                                        counterText: '',
                                        hintText: 'Option ${index + 1}',
                                        filled: true,
                                        fillColor: const Color(0xFFFBF6F2),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (pollOptionControllers.length > 2)
                                    IconButton(
                                      onPressed: () => setSheetState(() {
                                        pollOptionControllers
                                            .removeAt(index)
                                            .dispose();
                                      }),
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }),
                          if (pollOptionControllers.length < 4)
                            TextButton.icon(
                              onPressed: () => setSheetState(() {
                                pollOptionControllers.add(
                                  TextEditingController(),
                                );
                              }),
                              icon: const Icon(Icons.add_circle_outline),
                              label: const Text('Add option'),
                            ),
                        ],
                        const SizedBox(height: AppSpacing.xl),
                        LovyPrimaryButton(
                          text: isPoll ? 'Create Poll' : 'Share Post',
                          onPressed: () async {
                            if (isPoll) {
                              final question = pollQuestionController.text
                                  .trim();

                              final options = pollOptionControllers
                                  .map((c) => c.text.trim())
                                  .toList();

                              if (question.isEmpty ||
                                  options.any((option) => option.isEmpty)) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Enter a question and all poll options.',
                                    ),
                                  ),
                                );

                                return;
                              }

                              Navigator.of(ctx).pop();

                              final newPost = await _feedRepo.createPoll(
                                question: question,
                                options: options,
                              );

                              if (newPost != null && mounted) {
                                setState(() => _posts.insert(0, newPost));
                              } else if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      _feedRepo.lastErrorMessage ??
                                          'Could not create this poll.',
                                    ),
                                  ),
                                );
                              }

                              return;
                            }

                            final text = textController.text.trim();

                            if (text.isEmpty && uploadedPhotos.isEmpty) return;

                            Navigator.of(ctx).pop();
                            final newPost = await _feedRepo.createPost(
                              content: text,
                              photos: uploadedPhotos,
                              locationName: locationController.text.trim(),
                            );

                            if (newPost != null && mounted) {
                              setState(() {
                                _posts.insert(0, newPost);
                              });
                            } else if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    _feedRepo.lastErrorMessage ??
                                        'Could not share this post.',
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _openEditPostSheet(FeedPost post, int postIndex) {
    final textController = TextEditingController(text: post.content);
    final locationController = TextEditingController(text: post.locationName);
    List<String> currentPhotos = List<String>.from(post.photos);
    List<MentionUser> mentionSuggestions = [];
    bool isUploading = false;
    bool isDetectingLocation = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          void handleTextChange(String value) async {
            final lastWord = value.split(' ').last;
            if (lastWord.startsWith('@')) {
              final q = lastWord.substring(1);
              final results = await _feedRepo.searchUsers(q);
              setSheetState(() {
                mentionSuggestions = results;
              });
            } else {
              if (mentionSuggestions.isNotEmpty) {
                setSheetState(() {
                  mentionSuggestions = [];
                });
              }
            }
          }

          void insertMention(MentionUser user) {
            final words = textController.text.split(' ');
            words.removeLast();
            final tag = user.displayName.contains(' ')
                ? user.displayName.replaceAll(' ', '_')
                : user.displayName;
            words.add('@$tag ');
            textController.text = words.join(' ');
            textController.selection = TextSelection.fromPosition(
              TextPosition(offset: textController.text.length),
            );
            setSheetState(() {
              mentionSuggestions = [];
            });
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Material(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 38,
                            height: 4,
                            decoration: BoxDecoration(
                              color: const Color(0xFFD6CDC7),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Edit Post',
                              style: GoogleFonts.fredoka(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: AppColors.lovyText,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF2EC),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Edited Tag will show',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFFF6A2A),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextField(
                          controller: textController,
                          maxLines: 3,
                          onChanged: handleTextChange,
                          decoration: InputDecoration(
                            hintText: 'Edit your post content...',
                            filled: true,
                            fillColor: const Color(0xFFFBF6F2),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: const BorderSide(
                                color: Color(0xFFEADBCE),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: const BorderSide(
                                color: Color(0xFFFF6A2A),
                                width: 1.8,
                              ),
                            ),
                          ),
                        ),
                        if (mentionSuggestions.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _buildMentionSuggestionsBar(
                            mentionSuggestions,
                            insertMention,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        TextField(
                          controller: locationController,
                          decoration: InputDecoration(
                            prefixIcon: const Icon(
                              Icons.location_on_rounded,
                              color: Color(0xFFFF6A2A),
                            ),
                            suffixIcon: IconButton(
                              icon: isDetectingLocation
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.my_location_rounded,
                                      color: Color(0xFFFF6A2A),
                                    ),
                              onPressed: isDetectingLocation
                                  ? null
                                  : () async {
                                      setSheetState(
                                        () => isDetectingLocation = true,
                                      );
                                      try {
                                        final city =
                                            await LocationService.getCurrentCity();
                                        if (city != null && city.isNotEmpty) {
                                          locationController.text = city;
                                        }
                                      } finally {
                                        setSheetState(
                                          () => isDetectingLocation = false,
                                        );
                                      }
                                    },
                            ),
                            hintText: 'Add location',
                            filled: true,
                            fillColor: const Color(0xFFFBF6F2),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        if (currentPhotos.isNotEmpty) ...[
                          SizedBox(
                            height: 80,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: currentPhotos.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (ctx, idx) => Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: CachedNetworkImage(
                                      imageUrl: ApiConfig.resolveImageUrl(
                                        currentPhotos[idx],
                                      ),
                                      width: 80,
                                      height: 80,
                                      fit: BoxFit.cover,
                                      memCacheWidth: 240,
                                      fadeInDuration: const Duration(
                                        milliseconds: 150,
                                      ),
                                      placeholder: (_, _) => Container(
                                        width: 80,
                                        height: 80,
                                        color: const Color(0xFFF0DFD7),
                                      ),
                                      errorWidget: (_, _, _) => Container(
                                        width: 80,
                                        height: 80,
                                        color: const Color(0xFFF0DFD7),
                                        child: const Icon(Icons.image_rounded),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 2,
                                    right: 2,
                                    child: GestureDetector(
                                      onTap: () {
                                        setSheetState(() {
                                          currentPhotos.removeAt(idx);
                                        });
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(2),
                                        decoration: const BoxDecoration(
                                          color: Colors.black54,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          color: Colors.white,
                                          size: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        OutlinedButton.icon(
                          onPressed: (isUploading || currentPhotos.length >= 6)
                              ? null
                              : () async {
                                  final remaining = 6 - currentPhotos.length;
                                  final pickedList = await _picker
                                      .pickMultiImage(
                                        limit: remaining,
                                        imageQuality: 85,
                                        maxWidth: 2048,
                                        maxHeight: 2048,
                                      );
                                  if (pickedList.isNotEmpty) {
                                    setSheetState(() => isUploading = true);
                                    for (final picked in pickedList.take(
                                      remaining,
                                    )) {
                                      final preparedImage =
                                          await _prepareFeedImage(picked);

                                      final res = await ApiClient().uploadPhoto(
                                        preparedImage,
                                        forFeed: true,
                                      );
                                      if (res.isSuccess && res.data != null) {
                                        currentPhotos.add(res.data!);
                                      } else {
                                        if (ctx.mounted) {
                                          ScaffoldMessenger.of(
                                            ctx,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                res.errorMessage ??
                                                    'Photo upload failed.',
                                              ),
                                            ),
                                          );
                                        }
                                        break;
                                      }
                                    }
                                    setSheetState(() => isUploading = false);
                                  }
                                },
                          icon: const Icon(
                            Icons.add_photo_alternate_outlined,
                            color: Color(0xFFFF6A2A),
                          ),
                          label: Text(
                            isUploading
                                ? 'Uploading...'
                                : 'Add Photos (${currentPhotos.length}/6)',
                            style: const TextStyle(
                              color: Color(0xFFFF6A2A),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFFFF6A2A)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        LovyPrimaryButton(
                          text: 'Save Changes',
                          onPressed: () async {
                            final text = textController.text.trim();
                            if (text.isEmpty && currentPhotos.isEmpty) return;

                            Navigator.of(ctx).pop();
                            final updated = await _feedRepo.editPost(
                              post.id,
                              content: text,
                              photos: currentPhotos,
                              locationName: locationController.text.trim(),
                            );

                            if (updated != null && mounted) {
                              setState(() {
                                _posts[postIndex] = updated;
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Post updated successfully'),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            } else {
                              _loadFeed();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMentionSuggestionsBar(
    List<MentionUser> users,
    Function(MentionUser) onSelect,
  ) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: users.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (ctx, idx) {
          final user = users[idx];
          return ActionChip(
            avatar: CircleAvatar(
              backgroundColor: const Color(0xFFFFE0D2),
              child: user.avatarUrl.isNotEmpty
                  ? ClipOval(
                      child: CachedNetworkImage(
                        imageUrl: ApiConfig.resolveImageUrl(user.avatarUrl),
                        width: 32,
                        height: 32,
                        fit: BoxFit.cover,
                        memCacheWidth: 96,
                        fadeInDuration: const Duration(milliseconds: 150),
                        placeholder: (_, _) =>
                            const ColoredBox(color: Color(0xFFFFE0D2)),
                        errorWidget: (_, _, _) => const Icon(
                          Icons.person,
                          size: 14,
                          color: Color(0xFFFF6A2A),
                        ),
                      ),
                    )
                  : const Icon(
                      Icons.person,
                      size: 14,
                      color: Color(0xFFFF6A2A),
                    ),
            ),
            label: Text(
              '@${user.displayName}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFFF6A2A),
              ),
            ),
            backgroundColor: const Color(0xFFFFF2EC),
            side: const BorderSide(color: Color(0xFFFFD8C2)),
            onPressed: () => onSelect(user),
          );
        },
      ),
    );
  }

  List<TextSpan> _parseSpansWithMentions(String text) {
    final spans = <TextSpan>[];
    final tokenRegex = RegExp(
      r'(@[a-zA-Z0-9_\.\-]+|#[a-zA-Z0-9_]+|[^\s@#]+|\s+)',
    );
    final matches = tokenRegex.allMatches(text);

    for (final match in matches) {
      final token = match.group(0) ?? '';
      if (token.startsWith('@') && token.length > 1) {
        final clean = token.replaceAll(RegExp(r'^@|[^\w\.\-]'), '');
        final queryName = clean.replaceAll('_', ' ');
        spans.add(
          TextSpan(
            text: token,
            style: const TextStyle(
              color: Color(0xFFFF6A2A),
              fontWeight: FontWeight.w700,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () => _openMentionedUserProfile(queryName),
          ),
        );
      } else if (token.startsWith('#') && token.length > 1) {
        spans.add(
          TextSpan(
            text: token,
            style: const TextStyle(
              color: Color(0xFFFF6A2A),
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: token,
            style: const TextStyle(
              color: Color(0xFF2C2C2C),
              fontWeight: FontWeight.w400,
            ),
          ),
        );
      }
    }

    return spans;
  }

  Widget _buildMentionableText(String text) {
    return RichText(
      text: TextSpan(
        style: GoogleFonts.plusJakartaSans(fontSize: 13.5, height: 1.4),
        children: _parseSpansWithMentions(text),
      ),
    );
  }

  Widget _buildImageWidget(String photoUrl) {
    final resolvedUrl = ApiConfig.resolveImageUrl(photoUrl);

    if (resolvedUrl.isEmpty) {
      return Container(
        color: const Color(0xFFF3EDE8),
        child: const Center(
          child: Icon(Icons.broken_image_outlined, color: AppColors.lovyMuted),
        ),
      );
    }

    if (resolvedUrl.startsWith('http://') ||
        resolvedUrl.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: resolvedUrl,
        fit: BoxFit.cover,
        placeholder: (context, url) => Container(
          color: const Color(0xFFF3EDE8),
          child: const Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6A2A)),
              ),
            ),
          ),
        ),
        errorWidget: (context, url, error) => Container(
          color: const Color(0xFFF3EDE8),
          child: const Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: AppColors.lovyMuted,
            ),
          ),
        ),
      );
    }

    if (!kIsWeb && File(photoUrl).existsSync()) {
      return Image.file(
        File(photoUrl),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          color: const Color(0xFFF3EDE8),
          child: const Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: AppColors.lovyMuted,
            ),
          ),
        ),
      );
    }

    return Container(
      color: const Color(0xFFF3EDE8),
      child: const Center(
        child: Icon(Icons.broken_image_outlined, color: AppColors.lovyMuted),
      ),
    );
  }

  Widget _buildFeedModeSwitch() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 14),
      child: Container(
        height: 58,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F0EC),
          borderRadius: BorderRadius.circular(19),
        ),
        child: Row(
          children: [
            _buildFeedModeTab(
              'Post',
              Icons.favorite_rounded,
              !_showStories,
              () => setState(() => _showStories = false),
            ),
            _buildFeedModeTab(
              'Stories',
              Icons.auto_awesome_rounded,
              _showStories,
              () {
                setState(() => _showStories = true);
                if (_storyUsers.isEmpty) _loadStories();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedModeTab(
    String label,
    IconData icon,
    bool selected,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFFFF7845), Color(0xFFFF3F69)],
                )
              : null,
          borderRadius: BorderRadius.circular(15),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: const Color(0xFFFF6338).withValues(alpha: 0.22),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : const [],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: onTap,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: selected ? Colors.white : const Color(0xFF8B7D74),
                  size: 19,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? Colors.white : const Color(0xFF514943),
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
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
            _buildFeedModeSwitch(),
            if (_showStories)
              Expanded(child: _buildStoriesFeed())
            else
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
                        onRefresh: () async {
                          _loadUnreadNotifications();
                          await Future.wait([
                            _loadFeed(forceRefresh: true),
                            _loadStories(),
                          ]);
                        },
                        color: const Color(0xFFFF6A2A),
                        child: ListView.separated(
                          controller: _feedScrollController,
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: const EdgeInsets.only(bottom: 90),
                          itemCount:
                              (_posts.isEmpty ? 1 : _posts.length) +
                              (_posts.isNotEmpty && _isLoadingMore ? 1 : 0),
                          separatorBuilder: (context, index) => Container(
                            height: 8,
                            color: const Color(0xFFF8F5F2),
                          ),
                          itemBuilder: (context, index) {
                            if (_posts.isEmpty) {
                              return SizedBox(
                                height: 400,
                                child: _buildEmptyState(),
                              );
                            }

                            final postIndex = index;

                            if (postIndex >= _posts.length) {
                              return const Padding(
                                padding: EdgeInsets.all(20),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: Color(0xFFFF6A2A),
                                  ),
                                ),
                              );
                            }

                            return _FeedPostKeepAlive(
                              key: ValueKey(_posts[postIndex].id),
                              child: _buildFeedPostItem(
                                _posts[postIndex],
                                postIndex,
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
      floatingActionButton: _showStories
          ? null
          : Padding(
              padding: EdgeInsets.only(bottom: widget.isEmbedded ? 16 : 70),
              child: FloatingActionButton(
                onPressed: _openCreatePostSheet,
                backgroundColor: const Color(0xFFFF6A2A),
                elevation: 6,
                shape: const CircleBorder(),
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFFFF7A28), Color(0xFFFF4124)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildStoriesFeed() {
    final ownUsers = _storyUsers
        .where(
          (user) => user.userId == _currentUserId && user.stories.isNotEmpty,
        )
        .toList();
    final ownStory = ownUsers.isNotEmpty ? ownUsers.first.stories.first : null;

    final users = _storyUsers
        .where((user) => user.userId != _currentUserId)
        .toList();

    if (_isLoadingStories && _storyUsers.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFFF6338)),
      );
    }

    return RefreshIndicator(
      color: const Color(0xFFFF6338),
      onRefresh: _loadStories,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 100),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Stories',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF29212A),
                  ),
                ),
              ),
              Text(
                '${users.length} ${users.length == 1 ? 'person' : 'people'}',
                style: const TextStyle(
                  color: Color(0xFF958A91),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _createStory,
              icon: const Icon(Icons.add_rounded, size: 19),
              label: const Text('Create story'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFFF6338),
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = (constraints.maxWidth / 165).floor().clamp(2, 4);
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.68,
                ),
                itemCount: users.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return GestureDetector(
                      onTap: ownStory != null
                          ? () {
                              final ownIndex = _storyUsers.indexWhere(
                                (user) => user.userId == _currentUserId,
                              );
                              if (ownIndex >= 0) {
                                _openStoryViewer(_storyUsers, ownIndex);
                              }
                            }
                          : _createStory,
                      child: Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          color: ownStory == null
                              ? const Color(0xFFF5F0EC)
                              : null,
                          gradient: ownStory == null
                              ? null
                              : const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFFFFD54F),
                                    Color(0xFFFF6338),
                                    Color(0xFFE1306C),
                                    Color(0xFF8A3FFC),
                                  ],
                                ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(
                                0xFFE1306C,
                              ).withValues(alpha: 0.18),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              top: 10,
                              left: 10,
                              right: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.90),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  ownStory == null
                                      ? 'NO STORY YET'
                                      : 'YOUR STORY',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFF554A50),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ),
                            ),
                            if (ownStory != null)
                              Positioned.fill(
                                child: _StoryThumbnail(
                                  imageUrl: ownStory.mediaUrl,
                                  lqipUrl: ownStory.mediaLqipUrl,
                                  previewUrl: ownStory.mediaPreviewUrl,
                                  isVideo: ownStory.isVideo,
                                  videoThumbnail: ownStory.isVideo
                                      ? _getStoryVideoThumbnail(ownStory)
                                      : null,
                                  headers: {
                                    'Authorization':
                                        'Bearer ${ApiClient().accessToken ?? ''}',
                                  },
                                ),
                              ),
                            Positioned(
                              left: 12,
                              right: 12,
                              bottom: 15,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ownStory == null
                                        ? 'No story yet'
                                        : 'Your story',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    ownStory == null
                                        ? 'Tap to create'
                                        : 'Share a moment',
                                    style: TextStyle(
                                      color: ownStory == null
                                          ? Colors.black
                                          : Colors.white.withValues(alpha: 0.9),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final userIndex = index - 1;
                  final user = users[userIndex];
                  final story = user.stories.first;
                  final unseen = user.hasUnviewedStories;

                  return GestureDetector(
                    onTap: () => _openStoryViewer(users, userIndex),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: unseen
                              ? const Color(0xFFFF6338)
                              : const Color(0xFFE8E0E4),
                          width: unseen ? 2 : 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.07),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _StoryThumbnail(
                              imageUrl: story.mediaUrl,
                              lqipUrl: story.mediaLqipUrl,
                              previewUrl: story.mediaPreviewUrl,
                              isVideo: story.isVideo,
                              videoThumbnail: story.isVideo
                                  ? _getStoryVideoThumbnail(story)
                                  : null,
                              headers: {
                                'Authorization':
                                    'Bearer ${ApiClient().accessToken ?? ''}',
                              },
                            ),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0x55000000),
                                    Colors.transparent,
                                    Color(0xCC000000),
                                  ],
                                  stops: [0, 0.42, 1],
                                ),
                              ),
                            ),
                            Positioned(
                              top: 11,
                              left: 10,
                              right: 10,
                              child: Row(
                                children: [
                                  unseen
                                      ? AnimatedStoryRing(
                                          size: 39,
                                          padding: 2.5,
                                          child: CircleAvatar(
                                            radius: 17,
                                            backgroundColor: const Color(
                                              0xFFECE5DF,
                                            ),
                                            backgroundImage:
                                                user.avatarUrl.isNotEmpty
                                                ? CachedNetworkImageProvider(
                                                    user.avatarUrl,
                                                  )
                                                : null,
                                            child: user.avatarUrl.isEmpty
                                                ? const Icon(
                                                    Icons.person_rounded,
                                                    size: 18,
                                                  )
                                                : null,
                                          ),
                                        )
                                      : Container(
                                          padding: const EdgeInsets.all(2.5),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 1.5,
                                            ),
                                          ),
                                          child: CircleAvatar(
                                            radius: 17,
                                            backgroundColor: const Color(
                                              0xFFECE5DF,
                                            ),
                                            backgroundImage:
                                                user.avatarUrl.isNotEmpty
                                                ? CachedNetworkImageProvider(
                                                    user.avatarUrl,
                                                  )
                                                : null,
                                            child: user.avatarUrl.isEmpty
                                                ? const Icon(
                                                    Icons.person_rounded,
                                                    size: 18,
                                                  )
                                                : null,
                                          ),
                                        ),
                                  const Spacer(),
                                  if (story.isVideo)
                                    const Icon(
                                      Icons.play_circle_fill_rounded,
                                      color: Colors.white,
                                      size: 25,
                                    ),
                                ],
                              ),
                            ),
                            Positioned(
                              left: 11,
                              right: 9,
                              bottom: 13,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.displayName.isEmpty
                                        ? 'LovyDate user'
                                        : user.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      shadows: [
                                        Shadow(
                                          color: Colors.black54,
                                          blurRadius: 5,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    unseen ? 'New story' : 'Viewed',
                                    style: TextStyle(
                                      color: ownStory == null
                                          ? Colors.black
                                          : Colors.white.withValues(alpha: 0.9),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
          if (users.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 30),
              child: Column(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 42,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'No stories yet',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Share a moment or check back later.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openStoryViewer(List<StoryUser> users, int index) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => StoryViewerScreen(
          storyUsers: users,
          initialUserIndex: index,
          currentUserId: _currentUserId,
          repository: _storiesRepo,
        ),
      ),
    );
    if (mounted) await _loadStories();
  }

  Future<void> _createStory() async {
    XFile? file;
    try {
      file = await _picker.pickMedia();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not open gallery: $e')));
      }
      return;
    }

    if (file == null || !mounted) return;
    final selectedFile = file;

    final name = file.name.toLowerCase();
    final mime = file.mimeType?.toLowerCase() ?? '';
    final isVideo =
        mime.startsWith('video/') ||
        name.endsWith('.mp4') ||
        name.endsWith('.mov') ||
        name.endsWith('.m4v');

    VideoPlayerController? previewController;
    Duration? duration;

    if (isVideo) {
      try {
        previewController = VideoPlayerController.file(File(selectedFile.path));
        await previewController.initialize();
        duration = previewController.value.duration;

        if (duration.inMilliseconds > 40000) {
          await previewController.dispose();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Story videos cannot exceed 40 seconds.'),
              ),
            );
          }
          return;
        }

        await previewController.setLooping(true);
      } catch (_) {
        await previewController?.dispose();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not read this video.')),
          );
        }
        return;
      }
    }

    if (!mounted) {
      await previewController?.dispose();
      return;
    }

    final captionController = TextEditingController();
    String visibility = 'everyone';
    bool uploading = false;
    final videoPreviewController = previewController;

    final musicPreviewPlayer = AudioPlayer();
    List<MusicTrack> musicTracks = [];
    MusicTrack? selectedMusic;
    bool musicLoading = false;
    String? previewingTrackId;
    bool musicPreviewPaused = false;
    int? previewStopAtMs;
    musicPreviewPlayer.onPositionChanged.listen((position) {
      final stopAt = previewStopAtMs;
      if (stopAt != null && position.inMilliseconds >= stopAt) {
        previewStopAtMs = null;
        musicPreviewPaused = true;
        unawaited(musicPreviewPlayer.pause());
      }
    });
    bool originalAudioEnabled = true;
    int originalAudioVolume = 100;
    int musicVolume = 100;
    int musicStartMs = 0;
    int musicDurationMs = (duration?.inMilliseconds ?? 40000)
        .clamp(1, 40000)
        .toInt();

    Future<void> startSelectedSegmentPreview(StateSetter updateEditor) async {
      final track = selectedMusic;
      if (track == null) return;

      await musicPreviewPlayer.stop();
      await musicPreviewPlayer.setSource(UrlSource(track.audioUrl));

      final trackLength = await musicPreviewPlayer.getDuration();
      final maxStart = trackLength == null
          ? 120000
          : (trackLength.inMilliseconds - 1).clamp(0, 120000);
      final startMs = musicStartMs.clamp(0, maxStart).toInt();
      final availableMs = trackLength == null
          ? musicDurationMs
          : (trackLength.inMilliseconds - startMs).clamp(1, 40000);
      final segmentMs = musicDurationMs.clamp(1, availableMs).toInt();

      previewStopAtMs = startMs + segmentMs;
      await musicPreviewPlayer.setVolume(musicVolume / 100);
      await musicPreviewPlayer.seek(Duration(milliseconds: startMs));
      await musicPreviewPlayer.resume();

      updateEditor(() {
        musicStartMs = startMs;
        musicDurationMs = segmentMs;
        previewingTrackId = track.id;
        musicPreviewPaused = false;
      });
    }

    Future<void> openMusicPicker(StateSetter updateEditor) async {
      updateEditor(() => musicLoading = true);

      try {
        musicTracks = await _storiesRepo.fetchMusicCatalog();
      } catch (_) {
        musicTracks = [];
      }

      updateEditor(() => musicLoading = false);

      if (!mounted) return;

      final chosen = await showModalBottomSheet<MusicTrack>(
        context: context,
        isScrollControlled: true,
        backgroundColor: const Color(0xFF17151A),
        builder: (musicContext) => StatefulBuilder(
          builder: (musicContext, updatePicker) => SafeArea(
            child: SizedBox(
              height: MediaQuery.of(musicContext).size.height * 0.72,
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 22, 20, 16),
                    child: Row(
                      children: [
                        Icon(
                          Icons.music_note_rounded,
                          color: Color(0xFFFF6338),
                          size: 25,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Add music',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      'Choose a track for your story',
                      style: TextStyle(color: Colors.white60, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: musicLoading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: Color(0xFFFF6338),
                            ),
                          )
                        : musicTracks.isEmpty
                        ? const Center(
                            child: Text(
                              'No music available.',
                              style: TextStyle(color: Colors.white70),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                            itemCount: musicTracks.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final track = musicTracks[index];
                              final isSelected = selectedMusic?.id == track.id;
                              final isPreviewing =
                                  previewingTrackId == track.id;

                              return Material(
                                color: isSelected
                                    ? const Color(0xFF39251F)
                                    : const Color(0xFF252229),
                                borderRadius: BorderRadius.circular(16),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 5,
                                  ),
                                  leading: Container(
                                    width: 46,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFFFF6338,
                                      ).withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                    child: const Icon(
                                      Icons.music_note_rounded,
                                      color: Color(0xFFFF805D),
                                    ),
                                  ),
                                  title: Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    ' ',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      fontSize: 12,
                                    ),
                                  ),
                                  trailing: IconButton.filled(
                                    style: IconButton.styleFrom(
                                      backgroundColor: const Color(0xFFFF6338),
                                      foregroundColor: Colors.white,
                                    ),
                                    icon: Icon(
                                      isPreviewing
                                          ? (musicPreviewPaused
                                                ? Icons.play_arrow_rounded
                                                : Icons.pause_rounded)
                                          : Icons.play_arrow_rounded,
                                    ),
                                    onPressed: () async {
                                      if (isPreviewing && !musicPreviewPaused) {
                                        await musicPreviewPlayer.pause();
                                        updatePicker(() {
                                          musicPreviewPaused = true;
                                        });
                                      } else if (isPreviewing &&
                                          musicPreviewPaused) {
                                        await musicPreviewPlayer.resume();
                                        updatePicker(() {
                                          musicPreviewPaused = false;
                                        });
                                      } else {
                                        await musicPreviewPlayer.stop();
                                        updatePicker(() {
                                          previewingTrackId = track.id;
                                          musicPreviewPaused = false;
                                        });
                                        await musicPreviewPlayer.play(
                                          UrlSource(track.audioUrl),
                                        );
                                        if (musicContext.mounted) {
                                          updatePicker(() {
                                            musicPreviewPaused = false;
                                          });
                                        }
                                      }
                                    },
                                  ),
                                  onTap: () async {
                                    await musicPreviewPlayer.stop();
                                    if (musicContext.mounted) {
                                      Navigator.pop(musicContext, track);
                                    }
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton(
                        onPressed: () async {
                          await musicPreviewPlayer.stop();
                          if (musicContext.mounted) {
                            Navigator.pop(musicContext);
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white24),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      if (chosen != null) {
        updateEditor(() {
          selectedMusic = chosen;
          musicStartMs = 0;
          musicDurationMs = (duration?.inMilliseconds ?? 40000)
              .clamp(1, 40000)
              .toInt();
        });
      }
      await startSelectedSegmentPreview(updateEditor);
    }

    final uploaded = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFCFAF8),
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, sheetSetState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  8,
                  20,
                  MediaQuery.of(sheetContext).viewInsets.bottom + 22,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Create your story',
                              style: TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF292522),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFEEE8),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isVideo
                                      ? Icons.videocam_rounded
                                      : Icons.image_rounded,
                                  size: 15,
                                  color: Color(0xFFFF6338),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  isVideo ? 'VIDEO' : 'PHOTO',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    letterSpacing: 1,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFFF6338),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 17),

                      // Media preview
                      Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Container(
                            width: double.infinity,
                            constraints: const BoxConstraints(maxHeight: 390),
                            color: const Color(0xFF171717),
                            child: isVideo
                                ? AspectRatio(
                                    aspectRatio: videoPreviewController!
                                        .value
                                        .aspectRatio,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        VideoPlayer(videoPreviewController),
                                        Positioned(
                                          bottom: 12,
                                          right: 12,
                                          child: IconButton.filledTonal(
                                            style: IconButton.styleFrom(
                                              backgroundColor: Colors.black54,
                                              foregroundColor: Colors.white,
                                            ),
                                            onPressed: () {
                                              sheetSetState(() {
                                                if (videoPreviewController
                                                    .value
                                                    .isPlaying) {
                                                  videoPreviewController
                                                      .pause();
                                                } else {
                                                  videoPreviewController.play();
                                                }
                                              });
                                            },
                                            icon: Icon(
                                              videoPreviewController
                                                      .value
                                                      .isPlaying
                                                  ? Icons.pause_rounded
                                                  : Icons.play_arrow_rounded,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : Image.file(
                                    File(selectedFile.path),
                                    height: 390,
                                    width: double.infinity,
                                    fit: BoxFit.contain,
                                    errorBuilder: (context, error, stack) =>
                                        const SizedBox(
                                          height: 220,
                                          child: Icon(
                                            Icons.broken_image_outlined,
                                            color: Colors.white,
                                            size: 48,
                                          ),
                                        ),
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      const Text(
                        'Add a caption',
                        style: TextStyle(
                          color: Color(0xFF514943),
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: captionController,
                        maxLength: 300,
                        maxLines: 2,
                        enabled: !uploading,
                        decoration: InputDecoration(
                          hintText: 'Write something about this moment...',
                          filled: true,
                          fillColor: Colors.white,
                          counterStyle: const TextStyle(
                            color: Color(0xFF958980),
                          ),
                          contentPadding: const EdgeInsets.all(15),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFFE9E1DB),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFFE9E1DB),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const SizedBox(height: 14),

                      OutlinedButton.icon(
                        onPressed: uploading
                            ? null
                            : () => openMusicPicker(sheetSetState),
                        icon: const Icon(Icons.music_note_rounded),
                        label: Text(
                          selectedMusic == null ? 'Add music' : 'Change music ',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFFF6338),
                          side: const BorderSide(color: Color(0xFFFF6338)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),

                      if (selectedMusic != null) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(
                              Icons.music_note_rounded,
                              color: Color(0xFFFF6338),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip:
                                  previewingTrackId == selectedMusic!.id &&
                                      !musicPreviewPaused
                                  ? 'Pause preview'
                                  : 'Preview selected segment',
                              onPressed: uploading
                                  ? null
                                  : () async {
                                      if (previewingTrackId ==
                                              selectedMusic!.id &&
                                          !musicPreviewPaused) {
                                        await musicPreviewPlayer.pause();
                                        sheetSetState(() {
                                          musicPreviewPaused = true;
                                        });
                                      } else if (previewingTrackId ==
                                              selectedMusic!.id &&
                                          musicPreviewPaused) {
                                        await musicPreviewPlayer.resume();
                                        sheetSetState(() {
                                          musicPreviewPaused = false;
                                        });
                                      } else {
                                        await startSelectedSegmentPreview(
                                          sheetSetState,
                                        );
                                      }
                                    },
                              icon: Icon(
                                previewingTrackId == selectedMusic!.id &&
                                        !musicPreviewPaused
                                    ? Icons.pause_circle_filled_rounded
                                    : Icons.play_circle_fill_rounded,
                              ),
                              color: const Color(0xFFFF6338),
                            ),
                            IconButton(
                              tooltip: 'Remove music',
                              onPressed: uploading
                                  ? null
                                  : () async {
                                      await musicPreviewPlayer.stop();
                                      sheetSetState(() {
                                        selectedMusic = null;
                                      });
                                    },
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                        Text(
                          'Select song section',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          's - s',
                          style: const TextStyle(
                            color: Color(0xFFFF6338),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 58,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: List.generate(40, (i) {
                                  final h = 10.0 + ((i * 17 + 11) % 29);
                                  return Container(
                                    width: 3,
                                    height: h,
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFFFF6338,
                                      ).withValues(alpha: 0.55),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  );
                                }),
                              ),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  const timelineMs = 120000.0;
                                  final width = constraints.maxWidth;
                                  final selectionWidth =
                                      (musicDurationMs / timelineMs * width)
                                          .clamp(36.0, width);
                                  final maxStart = 120000 - musicDurationMs;
                                  final left =
                                      (musicStartMs / timelineMs * width).clamp(
                                        0.0,
                                        width - selectionWidth,
                                      );

                                  return GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTapDown: uploading
                                        ? null
                                        : (details) {
                                            final tappedMs =
                                                (details.localPosition.dx /
                                                        width *
                                                        timelineMs)
                                                    .round();
                                            sheetSetState(() {
                                              musicStartMs =
                                                  (tappedMs -
                                                          musicDurationMs ~/ 2)
                                                      .clamp(0, maxStart);
                                            });
                                            if (previewingTrackId ==
                                                    selectedMusic?.id &&
                                                !musicPreviewPaused) {
                                              unawaited(
                                                musicPreviewPlayer.seek(
                                                  Duration(
                                                    milliseconds: musicStartMs,
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                    child: SizedBox(
                                      height: 58,
                                      child: Stack(
                                        children: [
                                          Positioned.fill(
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.spaceEvenly,
                                              children: List.generate(40, (i) {
                                                final h =
                                                    10.0 + ((i * 17 + 11) % 29);
                                                return Container(
                                                  width: 3,
                                                  height: h,
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFFFF6338,
                                                    ).withValues(alpha: 0.45),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          4,
                                                        ),
                                                  ),
                                                );
                                              }),
                                            ),
                                          ),
                                          Positioned(
                                            left: left,
                                            top: 2,
                                            bottom: 2,
                                            width: selectionWidth,
                                            child: GestureDetector(
                                              onHorizontalDragUpdate: uploading
                                                  ? null
                                                  : (details) {
                                                      final shift =
                                                          (details.delta.dx /
                                                                  width *
                                                                  timelineMs)
                                                              .round();
                                                      final nextStart =
                                                          (musicStartMs + shift)
                                                              .clamp(
                                                                0,
                                                                maxStart,
                                                              )
                                                              .toInt();
                                                      sheetSetState(() {
                                                        musicStartMs =
                                                            nextStart;
                                                      });
                                                      if (previewingTrackId ==
                                                              selectedMusic
                                                                  ?.id &&
                                                          !musicPreviewPaused) {
                                                        unawaited(
                                                          musicPreviewPlayer
                                                              .seek(
                                                                Duration(
                                                                  milliseconds:
                                                                      nextStart,
                                                                ),
                                                              ),
                                                        );
                                                      }
                                                    },
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: const Color(
                                                    0xFFFF6338,
                                                  ).withValues(alpha: 0.22),
                                                  border: Border.all(
                                                    color: const Color(
                                                      0xFFFF6338,
                                                    ),
                                                    width: 2,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: const Center(
                                                  child: Icon(
                                                    Icons
                                                        .drag_indicator_rounded,
                                                    color: Color(0xFFFF6338),
                                                    size: 22,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Drag the highlighted section to choose which part of the song plays',
                          style: TextStyle(fontSize: 11, color: Colors.black54),
                        ),
                      ],

                      const SizedBox(height: 14),
                      if (isVideo) ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(24),
                            onTap: uploading
                                ? null
                                : () async {
                                    final enabled = !originalAudioEnabled;
                                    sheetSetState(() {
                                      originalAudioEnabled = enabled;
                                    });
                                    await videoPreviewController?.setVolume(
                                      enabled
                                          ? originalAudioVolume.clamp(0, 100) /
                                                100
                                          : 0,
                                    );
                                  },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: originalAudioEnabled
                                    ? const Color(
                                        0xFFFF6338,
                                      ).withValues(alpha: 0.12)
                                    : Colors.black12,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: originalAudioEnabled
                                      ? const Color(0xFFFF6338)
                                      : Colors.black26,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    originalAudioEnabled
                                        ? Icons.volume_up_rounded
                                        : Icons.volume_off_rounded,
                                    size: 19,
                                    color: originalAudioEnabled
                                        ? const Color(0xFFFF6338)
                                        : Colors.black54,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    originalAudioEnabled
                                        ? 'Original sound ON'
                                        : 'Original sound OFF',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: originalAudioEnabled
                                          ? const Color(0xFFFF6338)
                                          : Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 18),

                      const Text(
                        'Who can see your story?',
                        style: TextStyle(
                          color: Color(0xFF514943),
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _storyAudienceChoice(
                              label: 'Everyone',
                              subtitle: 'All allowed viewers',
                              icon: Icons.public_rounded,
                              selected: visibility == 'everyone',
                              enabled: !uploading,
                              onTap: () =>
                                  sheetSetState(() => visibility = 'everyone'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _storyAudienceChoice(
                              label: 'Friends',
                              subtitle: 'Your matches',
                              icon: Icons.favorite_rounded,
                              selected: visibility == 'matches',
                              enabled: !uploading,
                              onTap: () =>
                                  sheetSetState(() => visibility = 'matches'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      if (uploading) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: const LinearProgressIndicator(
                            minHeight: 4,
                            backgroundColor: Color(0xFFEADFD9),
                            color: Color(0xFFFF6338),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '%  Sharing your moment...',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF958980),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],

                      SizedBox(
                        height: 54,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFFF6338),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(17),
                            ),
                          ),
                          onPressed: uploading
                              ? null
                              : () async {
                                  sheetSetState(() {
                                    uploading = true;
                                  });

                                  final story = await _storiesRepo.uploadStory(
                                    file: selectedFile,
                                    duration: duration,
                                    caption: captionController.text.trim(),
                                    musicTrackId: selectedMusic?.id,
                                    musicStartMs: musicStartMs,
                                    musicDurationMs: selectedMusic == null
                                        ? null
                                        : musicDurationMs,
                                    musicVolume: musicVolume,
                                    originalAudioEnabled: originalAudioEnabled,
                                    originalAudioVolume: originalAudioVolume,
                                    visibility: visibility,
                                  );

                                  if (!sheetContext.mounted) return;

                                  if (story != null) {
                                    Navigator.of(sheetContext).pop(true);
                                  } else {
                                    sheetSetState(() {
                                      uploading = false;
                                    });
                                    ScaffoldMessenger.of(
                                      sheetContext,
                                    ).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          _storiesRepo.lastErrorMessage ??
                                              'Story upload failed.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                          icon: const Icon(Icons.send_rounded),
                          label: Text(
                            uploading ? 'Uploading...' : 'Share story',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    captionController.dispose();
    await musicPreviewPlayer.stop();
    await musicPreviewPlayer.dispose();
    await previewController?.dispose();

    if (uploaded == true && mounted) {
      await _loadStories();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Story uploaded successfully.')),
        );
      }
    }
  }

  Widget _storyAudienceChoice({
    required String label,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? const Color(0xFFFFF0EA) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? const Color(0xFFFF6338)
                  : const Color(0xFFE9E1DB),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 21,
                color: selected
                    ? const Color(0xFFFF6338)
                    : const Color(0xFF958980),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF292522),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF958980),
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFFFF6338),
                  size: 17,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF2EC),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFFFD1C0)),
              ),
              child: const Icon(
                Icons.dynamic_feed_rounded,
                color: Color(0xFFFF6A2A),
                size: 36,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No Posts Yet',
              style: GoogleFonts.fredoka(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.lovyText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Be the first to share your thoughts\nand moments with everyone!',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                color: AppColors.lovyMuted,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(
            color: Colors.black.withValues(alpha: 0.05),
            width: 1.0,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: _openNotificationsScreen,
            splashRadius: 24,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.notifications_outlined,
                  color: Color(0xFF1E1E1E),
                  size: 28,
                ),
                if (_unreadNotificationCount > 0)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF3B30),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Center(
                        child: Text(
                          _unreadNotificationCount > 99
                              ? '99+'
                              : '$_unreadNotificationCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: RichText(
                text: TextSpan(
                  style: GoogleFonts.fredoka(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                  children: const [
                    TextSpan(
                      text: 'Lovy',
                      style: TextStyle(color: Color(0xFFFF6A2A)),
                    ),
                    TextSpan(
                      text: 'Date',
                      style: TextStyle(color: Color(0xFFFF4124)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _buildFeedPostItem(FeedPost post, int index) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _openMentionedUserProfile(post.authorName),
                  child: Container(
                    width: 44,
                    height: 44,
                    padding: const EdgeInsets.all(2),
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
                        child: _buildImageWidget(post.authorAvatar),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () => _openMentionedUserProfile(post.authorName),
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                post.authorName,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.lovyText,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (post.isVerified) ...[
                              const SizedBox(width: 5),
                              const Icon(
                                Icons.verified_rounded,
                                color: Color(0xFFFF6A2A),
                                size: 16,
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (post.authorCity.isNotEmpty ||
                          post.timeAgo.isNotEmpty ||
                          post.isEdited) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (post.authorCity.isNotEmpty) ...[
                              const Icon(
                                Icons.location_on_rounded,
                                color: Color(0xFFFF6A2A),
                                size: 13,
                              ),
                              const SizedBox(width: 2.5),
                              Flexible(
                                child: Text(
                                  post.authorCity,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFFFF6A2A),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (post.timeAgo.isNotEmpty)
                                const Text(
                                  ' ',
                                  style: TextStyle(
                                    color: Color(0xFF757575),
                                    fontSize: 11.5,
                                  ),
                                ),
                            ],
                            if (post.timeAgo.isNotEmpty)
                              Text(
                                post.timeAgo,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  color: const Color(0xFF757575),
                                ),
                              ),
                            if (post.isEdited) ...[
                              const SizedBox(width: 4),
                              Text(
                                'Edited',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF8E8E93),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.more_horiz_rounded,
                    color: Color(0xFF757575),
                    size: 22,
                  ),
                  onPressed: () => _showPostOptionsMenu(post, index),
                ),
              ],
            ),
          ),
          if (post.content.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _buildPostContentText(post.content),
            ),
          ],
          if (post.poll != null) ...[
            const SizedBox(height: 12),
            _buildPollCard(post, index),
          ],
          if (post.photos.isNotEmpty) ...[
            const SizedBox(height: 10),
            _buildPostMedia(
              post.photos,
              postTitle: post.content.isNotEmpty
                  ? post.content
                  : post.authorName,
            ),
          ],
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _handleToggleLike(index),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        post.isLiked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: const Color(0xFFFF4124),
                        size: 24,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${post.likesCount}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.lovyText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 22),
                GestureDetector(
                  onTap: () => _openCommentsSheet(post, index),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: Color(0xFF757575),
                        size: 22,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${post.commentsCount}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.lovyText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPollCard(FeedPost post, int postIndex) {
    final poll = post.poll!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFAF7),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFF0E2D9)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.poll_rounded,
                  color: Color(0xFFFF6A2A),
                  size: 19,
                ),
                const SizedBox(width: 7),
                Text(
                  'COMMUNITY POLL',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: const Color(0xFFFF6A2A),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...poll.options.map((option) {
              final selected = poll.selectedOptionId == option.id;
              final showResults = poll.hasVoted;
              final progress = (option.percentage / 100)
                  .clamp(0.0, 1.0)
                  .toDouble();

              return Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(13),
                    onTap: showResults
                        ? null
                        : () async {
                            final updatedPoll = await _feedRepo.voteOnPoll(
                              post.id,
                              option.id,
                            );

                            if (updatedPoll != null &&
                                mounted &&
                                postIndex < _posts.length &&
                                _posts[postIndex].id == post.id) {
                              setState(() {
                                _posts[postIndex] = _posts[postIndex].copyWith(
                                  poll: updatedPoll,
                                );
                              });
                            } else if (updatedPoll == null && mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    _feedRepo.lastErrorMessage ??
                                        'Could not submit your vote.',
                                  ),
                                ),
                              );
                            }
                          },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: selected && showResults
                            ? const Color(0xFFFFF0E8)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: selected && showResults
                              ? const Color(0xFFFF6A2A)
                              : const Color(0xFFEFE5DF),
                          width: selected && showResults ? 1.4 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  option.text,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.lovyText,
                                  ),
                                ),
                              ),
                              if (showResults) ...[
                                Text(
                                  '${option.percentage.toStringAsFixed(0)}%',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFFFF6A2A),
                                  ),
                                ),
                                if (selected) ...[
                                  const SizedBox(width: 5),
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: Color(0xFFFF6A2A),
                                    size: 17,
                                  ),
                                ],
                              ],
                            ],
                          ),
                          if (showResults) ...[
                            const SizedBox(height: 9),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 5,
                                backgroundColor: const Color(0xFFF0E8E3),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Color(0xFFFF6A2A),
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${option.voteCount} ${option.voteCount == 1 ? 'vote' : 'votes'}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10.5,
                                color: const Color(0xFF858087),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
            if (poll.hasVoted)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '${poll.totalVotes} total ${poll.totalVotes == 1 ? 'vote' : 'votes'}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF858087),
                  ),
                ),
              )
            else
              Text(
                'Choose one option to vote',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: const Color(0xFF858087),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostContentText(String text) {
    return RichText(
      text: TextSpan(
        style: GoogleFonts.plusJakartaSans(fontSize: 14.5, height: 1.45),
        children: _parseSpansWithMentions(text),
      ),
    );
  }

  Widget _buildPostMedia(List<String> photos, {String? postTitle}) {
    if (photos.length == 1) {
      return GestureDetector(
        onTap: () => ImageViewerScreen.show(
          context,
          images: photos,
          initialIndex: 0,
          title: postTitle,
        ),
        child: SizedBox(
          width: double.infinity,
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: _buildImageWidget(photos.first),
          ),
        ),
      );
    }

    if (photos.length == 3) {
      return SizedBox(
        height: 220,
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: GestureDetector(
                onTap: () => ImageViewerScreen.show(
                  context,
                  images: photos,
                  initialIndex: 0,
                  title: postTitle,
                ),
                child: SizedBox(
                  height: double.infinity,
                  child: _buildImageWidget(photos[0]),
                ),
              ),
            ),
            const SizedBox(width: 2),
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => ImageViewerScreen.show(
                        context,
                        images: photos,
                        initialIndex: 1,
                        title: postTitle,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: _buildImageWidget(photos[1]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => ImageViewerScreen.show(
                        context,
                        images: photos,
                        initialIndex: 2,
                        title: postTitle,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: _buildImageWidget(photos[2]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: 240,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: photos.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (ctx, idx) => GestureDetector(
          onTap: () => ImageViewerScreen.show(
            context,
            images: photos,
            initialIndex: idx,
            title: postTitle,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: 220,
              height: 240,
              child: _buildImageWidget(photos[idx]),
            ),
          ),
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
          _buildNavItem(0, Icons.home_outlined, 'Discover'),
          _buildNavItem(1, Icons.favorite_border_rounded, 'Matches'),
          _buildNavItem(2, Icons.chat_bubble_outline_rounded, 'Chat'),
          _buildNavItem(3, Icons.style_rounded, 'Feed'),
          _buildNavItem(4, Icons.person_outline_rounded, 'Profile'),
        ],
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = index == 3;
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
        } else if (index == 1) {
          Navigator.of(context).pushReplacementNamed(AuthRoutes.matches);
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

/// Keeps an individual feed post mounted when it moves outside the viewport.
/// This lets its CachedNetworkImage widgets retain their state while scrolling.
class _FeedPostKeepAlive extends StatefulWidget {
  final Widget child;

  const _FeedPostKeepAlive({super.key, required this.child});

  @override
  State<_FeedPostKeepAlive> createState() => _FeedPostKeepAliveState();
}

class _FeedPostKeepAliveState extends State<_FeedPostKeepAlive>
    with AutomaticKeepAliveClientMixin<_FeedPostKeepAlive> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
