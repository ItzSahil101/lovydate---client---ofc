import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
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
import '../../../profile/models/user_profile.dart';
import '../../../profile/presentation/screens/user_profile_detail_screen.dart';
import '../../data/feed_repository.dart';
import '../../models/feed_post.dart';
import '../../models/post_comment.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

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
  final ImagePicker _picker = ImagePicker();
  List<FeedPost> _posts = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _currentPage = 1;

  final ScrollController _feedScrollController = ScrollController();
  int _unreadNotificationCount = 0;
  String _currentUserId = '';
  String _currentCity = '';
  UserProfile? _currentUserProfile;

  @override
  void initState() {
    super.initState();
    _feedRepo = widget.feedRepository ?? FeedRepository();
    _notificationRepo =
        widget.notificationRepository ?? NotificationRepository();
    _profileRepo = widget.profileRepository ?? ProfileRepository();
    if (FeedRepository.isCacheValid && FeedRepository.cachedFeed != null) {
      _posts = List<FeedPost>.from(FeedRepository.cachedFeed!);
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

  Future<void> _initData() async {
    _loadUnreadNotifications();
    _loadCurrentUser();
    await _loadFeed();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final myProfile = await _profileRepo.getMyProfile();
      if (myProfile != null && mounted) {
        setState(() {
          _currentUserProfile = myProfile;
          _currentUserId = myProfile.userId;
          _currentCity = myProfile.city;
        });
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

  Future<void> _loadFeed({bool forceRefresh = false}) async {
    if (!mounted) return;

    if (!forceRefresh &&
        FeedRepository.isCacheValid &&
        FeedRepository.cachedFeed != null &&
        FeedRepository.cachedFeed!.isNotEmpty) {
      setState(() {
        _posts = List<FeedPost>.from(FeedRepository.cachedFeed!);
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
          _posts = List<FeedPost>.from(result.items);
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

        for (final post in result.items) {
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

  void _handleToggleLike(int index) {
    if (index >= _posts.length) return;
    final post = _posts[index];
    final bool willLike = !post.isLiked;
    final int newCount = willLike
        ? post.likesCount + 1
        : (post.likesCount > 0 ? post.likesCount - 1 : 0);

    setState(() {
      _posts[index] = post.copyWith(isLiked: willLike, likesCount: newCount);
    });

    _feedRepo.toggleLike(post.id);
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
    final defaultLocation = _currentCity.isNotEmpty
        ? _currentCity
        : (_currentUserProfile?.city ?? '');
    final locationController = TextEditingController(text: defaultLocation);
    List<String> uploadedPhotos = [];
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
                        Text(
                          'Create Post',
                          style: GoogleFonts.fredoka(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppColors.lovyText,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextField(
                          controller: textController,
                          maxLines: 3,
                          onChanged: handleTextChange,
                          decoration: InputDecoration(
                            hintText:
                                'What’s on your mind? Tag friends with @Jane #Vibes',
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
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              Color(0xFFFF6A2A),
                                            ),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.my_location_rounded,
                                      color: Color(0xFFFF6A2A),
                                      size: 20,
                                    ),
                              tooltip: 'Detect current location',
                              onPressed: isDetectingLocation
                                  ? null
                                  : () async {
                                      setSheetState(
                                        () => isDetectingLocation = true,
                                      );
                                      final city =
                                          await LocationService.getCurrentCity();
                                      if (city != null && city.isNotEmpty) {
                                        locationController.text = city;
                                        _currentCity = city;
                                      }
                                      setSheetState(
                                        () => isDetectingLocation = false,
                                      );
                                    },
                            ),
                            hintText: 'Add location (e.g. Kathmandu, NY)',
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
                          onPressed: (isUploading || uploadedPhotos.length >= 6)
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

                                      final res = await ApiClient().uploadPhoto(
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
                        const SizedBox(height: AppSpacing.xl),
                        LovyPrimaryButton(
                          text: 'Share Post',
                          onPressed: () async {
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
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              Color(0xFFFF6A2A),
                                            ),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.my_location_rounded,
                                      color: Color(0xFFFF6A2A),
                                      size: 20,
                                    ),
                              tooltip: 'Detect current location',
                              onPressed: isDetectingLocation
                                  ? null
                                  : () async {
                                      setSheetState(
                                        () => isDetectingLocation = true,
                                      );
                                      final city =
                                          await LocationService.getCurrentCity();
                                      if (city != null && city.isNotEmpty) {
                                        locationController.text = city;
                                        _currentCity = city;
                                      }
                                      setSheetState(
                                        () => isDetectingLocation = false,
                                      );
                                    },
                            ),
                            hintText: 'Location (e.g. Kathmandu, NY)',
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
                  : _posts.isEmpty
                  ? _buildEmptyState()
                  : RefreshIndicator(
                      onRefresh: () async {
                        _loadUnreadNotifications();
                        await _loadFeed(forceRefresh: true);
                      },
                      color: const Color(0xFFFF6A2A),
                      child: ListView.separated(
                        controller: _feedScrollController,
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.only(bottom: 90),
                        itemCount: _posts.length + (_isLoadingMore ? 1 : 0),
                        separatorBuilder: (context, index) => Container(
                          height: 8,
                          color: const Color(0xFFF8F5F2),
                        ),
                        itemBuilder: (context, index) {
                          if (index >= _posts.length) {
                            return const Padding(
                              padding: EdgeInsets.all(20),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: Color(0xFFFF6A2A),
                                ),
                              ),
                            );
                          }

                          // Keep this post's state and image widgets alive after it
                          // scrolls off-screen. The key keeps state attached to the
                          // same post when the list is updated.
                          return _FeedPostKeepAlive(
                            key: ValueKey(_posts[index].id),
                            child: _buildFeedPostItem(_posts[index], index),
                          );
                        },
                      ),
                    ),
            ),
            if (!widget.isEmbedded) _buildBottomNav(),
          ],
        ),
      ),
      floatingActionButton: Padding(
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
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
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
                      if (post.locationName.isNotEmpty ||
                          post.timeAgo.isNotEmpty ||
                          post.isEdited) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (post.locationName.isNotEmpty) ...[
                              const Icon(
                                Icons.location_on_rounded,
                                color: Color(0xFFFF6A2A),
                                size: 13,
                              ),
                              const SizedBox(width: 2.5),
                              Flexible(
                                child: Text(
                                  post.locationName,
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
                                  ' • ',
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
                                '• Edited',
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
