import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../stories/data/stories_repository.dart';
import '../../../stories/models/story.dart';
import '../../../stories/presentation/screens/story_viewer_screen.dart';
import '../../../stories/presentation/widgets/animated_story_ring.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/auth_routes.dart';
import '../../../world/presentation/screens/world_screen.dart';
import '../../../feed/data/feed_repository.dart';
import '../../../feed/models/feed_post.dart';
import '../../../feed/models/post_comment.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../profile/models/user_profile.dart';
import '../../data/notification_repository.dart';
import '../../models/notification_item.dart';
import 'package:cached_network_image/cached_network_image.dart';

class NotificationsScreen extends StatefulWidget {
  final NotificationRepository? notificationRepository;
  final ProfileRepository? profileRepository;

  const NotificationsScreen({
    super.key,
    this.notificationRepository,
    this.profileRepository,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with SingleTickerProviderStateMixin {
  late final NotificationRepository _repo;
  late final ProfileRepository _profileRepo;
  late final FeedRepository _feedRepo;
  late final TabController _tabController;

  List<NotificationItem> _notifications = [];
  final StoriesRepository _storiesRepo = StoriesRepository();
  List<StoryUser> _storyUsers = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _repo = widget.notificationRepository ?? NotificationRepository();
    _profileRepo = widget.profileRepository ?? ProfileRepository();
    _feedRepo = FeedRepository();
    _tabController = TabController(length: 3, vsync: this);
    _loadNotifications();
    _loadStories();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadNotifications() async {
    setState(() => _isLoading = true);
    final items = await _repo.fetchNotifications();
    if (mounted) {
      setState(() {
        _notifications = items;
        _isLoading = false;
      });
    }
  }

  Future<void> _markAllRead() async {
    final success = await _repo.markAllAsRead();
    if (success && mounted) {
      setState(() {
        _notifications = _notifications
            .map((n) => n.copyWith(isRead: true))
            .toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All notifications marked as read'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _loadStories() async {
    try {
      final users = await _storiesRepo.fetchStories();
      if (mounted) setState(() => _storyUsers = users);
    } catch (_) {
      // Notifications remain usable if stories fail to load.
    }
  }

  Future<void> _openSenderStories(NotificationItem item) async {
    final index = _storyUsers.indexWhere(
      (user) => user.userId == item.senderId && user.stories.isNotEmpty,
    );
    if (index < 0) return;

    if (!item.isRead) {
      _repo.markAsRead(item.id);
      if (mounted) {
        setState(() {
          _notifications = _notifications
              .map((n) => n.id == item.id ? n.copyWith(isRead: true) : n)
              .toList();
        });
      }
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StoryViewerScreen(
          storyUsers: _storyUsers,
          initialUserIndex: index,
          currentUserId: ApiClient().currentUserId ?? '',
          repository: _storiesRepo,
        ),
      ),
    );
    if (mounted) _loadStories();
  }

  // ── Tap handler ─────────────────────────────────────────
  Future<void> _handleNotificationTap(NotificationItem item) async {
    // 1. Mark as read immediately (optimistic)
    if (!item.isRead) {
      _repo.markAsRead(item.id); // fire-and-forget
      if (mounted) {
        setState(() {
          _notifications = _notifications.map((n) {
            return n.id == item.id ? n.copyWith(isRead: true) : n;
          }).toList();
        });
      }
    }

    // 2. Navigate based on type
    switch (item.type) {
      case 'like':
      case 'comment':
      case 'mention':
        // These all relate to a post - open the post's comments sheet
        if (item.entityId != null && item.entityId!.isNotEmpty) {
          await _openPostComments(item.entityId!);
        } else {
          // Fallback: open feed if we have no post id
          _navigateToFeed();
        }
        break;
      case 'world_message':
        Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const WorldScreen()));
        break;
      case 'match':
        // Open the sender's profile
        if (item.senderId.isNotEmpty) {
          _openUserProfile(item.senderId, item.senderName);
        }
        break;
      default:
        if (item.senderId.isNotEmpty) {
          _openUserProfile(item.senderId, item.senderName);
        }
    }
  }

  // ── Navigate to Feed tab ─────────────────────────────────
  void _navigateToFeed() {
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AuthRoutes.feed, (route) => false);
  }

  // ── Fetch the post then show comments sheet ──────────────
  Future<void> _openPostComments(String postId) async {
    // Show a loading indicator while we fetch
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: Color(0xFFFF6A2A)),
      ),
    );

    FeedPost? post;
    try {
      final res = await _feedRepo.fetchPostById(postId);
      post = res;
    } catch (_) {}

    if (!mounted) return;
    Navigator.of(context).pop(); // close loading dialog

    if (post == null) {
      // Couldn't fetch post - fall back to opening the feed
      _navigateToFeed();
      return;
    }

    // Show the inline comments bottom sheet
    _showCommentsSheet(post);
  }

  // ── Inline comments sheet ────────────────────────────────
  void _showCommentsSheet(FeedPost post) {
    final commentController = TextEditingController();
    List<PostComment> comments = [];
    bool isLoadingComments = true;
    bool isSending = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          // Fetch comments once when sheet first renders
          if (isLoadingComments) {
            _feedRepo.fetchComments(post.id).then((items) {
              if (ctx.mounted) {
                setSheetState(() {
                  comments = items;
                  isLoadingComments = false;
                });
              }
            });
          }

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.88,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                // Handle bar
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Comments (${post.commentsCount})',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lovyText,
                  ),
                ),
                const Divider(height: 16),
                // Comments list
                Expanded(
                  child: isLoadingComments
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFFFF6A2A),
                          ),
                        )
                      : comments.isEmpty
                      ? Center(
                          child: Text(
                            'No comments yet.\nBe the first to comment!',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              color: const Color(0xFF8E8E93),
                              height: 1.4,
                            ),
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
                          itemBuilder: (_, idx) {
                            final c = comments[idx];
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ClipOval(
                                  child: SizedBox(
                                    width: 32,
                                    height: 32,
                                    child: c.authorAvatar.isNotEmpty
                                        ? CachedNetworkImage(
                                            imageUrl: ApiConfig.resolveImageUrl(
                                              c.authorAvatar,
                                            ),
                                            fit: BoxFit.cover,
                                            memCacheWidth: 96,
                                            fadeInDuration: const Duration(
                                              milliseconds: 150,
                                            ),
                                            placeholder: (_, _) => Container(
                                              color: const Color(0xFFF3EDE8),
                                            ),
                                            errorWidget: (_, _, _) => Container(
                                              color: const Color(0xFFF3EDE8),
                                              child: const Icon(
                                                Icons.person,
                                                size: 18,
                                                color: Color(0xFFD6CDC7),
                                              ),
                                            ),
                                          )
                                        : Container(
                                            color: const Color(0xFFF3EDE8),
                                            child: const Icon(
                                              Icons.person,
                                              size: 18,
                                              color: Color(0xFFD6CDC7),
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
                                      Text(
                                        c.authorName,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.lovyText,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        c.commentText,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 13.5,
                                          color: const Color(0xFF2C2C2C),
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
                // Comment input
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    8,
                    12,
                    MediaQuery.of(ctx).viewInsets.bottom + 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: commentController,
                          decoration: InputDecoration(
                            hintText: 'Add a comment...',
                            hintStyle: const TextStyle(
                              color: Color(0xFF8E8E93),
                              fontSize: 14,
                            ),
                            filled: true,
                            fillColor: const Color(0xFFFBF6F2),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      isSending
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFFFF6A2A),
                              ),
                            )
                          : IconButton(
                              icon: const Icon(
                                Icons.send_rounded,
                                color: Color(0xFFFF6A2A),
                              ),
                              onPressed: () async {
                                final text = commentController.text.trim();
                                if (text.isEmpty) return;
                                setSheetState(() => isSending = true);
                                final newComment = await _feedRepo.addComment(
                                  post.id,
                                  text,
                                );
                                if (newComment != null && ctx.mounted) {
                                  commentController.clear();
                                  setSheetState(() {
                                    comments.add(newComment);
                                    isSending = false;
                                  });
                                } else {
                                  setSheetState(() => isSending = false);
                                }
                              },
                            ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── User profile preview sheet ──────────────────────────
  void _openUserProfile(String userId, String fallbackName) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _UserProfilePreviewSheet(
        userId: userId,
        fallbackName: fallbackName,
        profileRepository: _profileRepo,
      ),
    );
  }

  List<NotificationItem> _getFilteredList(int tabIndex) {
    if (tabIndex == 1) {
      return _notifications.where((n) => n.type == 'mention').toList();
    } else if (tabIndex == 2) {
      return _notifications
          .where((n) => n.type == 'like' || n.type == 'comment')
          .toList();
    }
    return _notifications;
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _notifications.where((n) => !n.isRead).length;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF7F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Color(0xFF1E1E1E),
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            Text(
              'Notifications',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.lovyText,
              ),
            ),
            if (unreadCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF7A28), Color(0xFFFF4124)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$unreadCount new',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (_notifications.any((n) => !n.isRead))
            TextButton(
              onPressed: _markAllRead,
              child: Text(
                'Mark all read',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFFF6A2A),
                ),
              ),
            ),
          const SizedBox(width: 4),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFFFF6A2A),
          unselectedLabelColor: const Color(0xFF8E8E93),
          indicatorColor: const Color(0xFFFF6A2A),
          indicatorWeight: 3,
          labelStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          tabs: const [
            Tab(text: 'All'),
            Tab(text: 'Mentions'),
            Tab(text: 'Likes & Comments'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF6A2A)),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                _buildNotificationList(_getFilteredList(0)),
                _buildNotificationList(_getFilteredList(1)),
                _buildNotificationList(_getFilteredList(2)),
              ],
            ),
    );
  }

  Widget _buildNotificationList(List<NotificationItem> list) {
    if (list.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadNotifications,
        color: const Color(0xFFFF6A2A),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.22),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFEBE3),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.notifications_none_rounded,
                      size: 38,
                      color: Color(0xFFFF6A2A),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No notifications yet',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.lovyText,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'When people like, comment, or mention you,\nyou\'ll see them right here.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      color: const Color(0xFF8E8E93),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadNotifications,
      color: const Color(0xFFFF6A2A),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 12),
        itemCount: list.length,
        separatorBuilder: (_, _) =>
            const Divider(height: 1, color: Color(0xFFF0EBE6)),
        itemBuilder: (ctx, idx) => _buildNotificationTile(list[idx]),
      ),
    );
  }

  Widget _buildNotificationTile(NotificationItem item) {
    final (iconData, iconColor, bgIconColor) = _getTypeVisuals(item.type);

    // Sub-label shown under the timestamp to hint what the tap will do
    final String actionHint;
    switch (item.type) {
      case 'like':
      case 'comment':
      case 'mention':
        actionHint = item.entityId != null && item.entityId!.isNotEmpty
            ? 'Tap to view post'
            : 'Tap to view feed';
        break;
      case 'world_message':
        actionHint = 'Tap to open Lovy World';
        break;
      case 'match':
        actionHint = 'Tap to view profile';
        break;
      default:
        actionHint = '';
    }

    return InkWell(
      onTap: () => _handleNotificationTap(item),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        color: item.isRead ? Colors.white : const Color(0xFFFFF8F4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                GestureDetector(
                  onTap:
                      _storyUsers.any(
                        (user) =>
                            user.userId == item.senderId &&
                            user.stories.isNotEmpty,
                      )
                      ? () => _openSenderStories(item)
                      : null,
                  child:
                      _storyUsers.any(
                        (user) =>
                            user.userId == item.senderId &&
                            user.stories.isNotEmpty,
                      )
                      ? AnimatedStoryRing(
                          size: 48,
                          padding: 2.5,
                          child: ClipOval(
                            child: item.senderAvatar.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: ApiConfig.resolveImageUrl(
                                      item.senderAvatar,
                                    ),
                                    fit: BoxFit.cover,
                                    memCacheWidth: 144,
                                    fadeInDuration: const Duration(
                                      milliseconds: 150,
                                    ),
                                    placeholder: (_, _) => Container(
                                      color: const Color(0xFFF3EDE8),
                                    ),
                                    errorWidget: (_, _, _) => const Icon(
                                      Icons.person_rounded,
                                      color: Color(0xFFD6CDC7),
                                      size: 28,
                                    ),
                                  )
                                : const Icon(
                                    Icons.person_rounded,
                                    color: Color(0xFFD6CDC7),
                                    size: 28,
                                  ),
                          ),
                        )
                      : Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: item.isRead
                                  ? Colors.grey.shade200
                                  : const Color(0xFFFF7A28),
                              width: 2,
                            ),
                          ),
                          child: ClipOval(
                            child: item.senderAvatar.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: ApiConfig.resolveImageUrl(
                                      item.senderAvatar,
                                    ),
                                    fit: BoxFit.cover,
                                    memCacheWidth: 144,
                                    fadeInDuration: const Duration(
                                      milliseconds: 150,
                                    ),
                                    placeholder: (_, _) => Container(
                                      color: const Color(0xFFF3EDE8),
                                    ),
                                    errorWidget: (_, _, _) => const Icon(
                                      Icons.person_rounded,
                                      color: Color(0xFFD6CDC7),
                                      size: 28,
                                    ),
                                  )
                                : const Icon(
                                    Icons.person_rounded,
                                    color: Color(0xFFD6CDC7),
                                    size: 28,
                                  ),
                          ),
                        ),
                ),
                Positioned(
                  bottom: -2,
                  right: -2,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: bgIconColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Center(
                      child: Icon(iconData, size: 11, color: iconColor),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        color: AppColors.lovyText,
                        height: 1.35,
                      ),
                      children: [
                        TextSpan(
                          text: '${item.senderName} ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text: item.message.startsWith(item.senderName)
                              ? item.message
                                    .substring(item.senderName.length)
                                    .trim()
                              : item.message,
                          style: const TextStyle(fontWeight: FontWeight.w400),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        item.timeAgo.isNotEmpty ? item.timeAgo : 'Just now',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          color: const Color(0xFF8E8E93),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (actionHint.isNotEmpty) ...[
                        const SizedBox(width: 5),
                        const Text(
                          '·',
                          style: TextStyle(
                            color: Color(0xFF8E8E93),
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          actionHint,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            color: const Color(0xFFFF6A2A),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (!item.isRead) ...[
                        const SizedBox(width: 6),
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF6A2A),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              color: Colors.grey.shade400,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  (IconData, Color, Color) _getTypeVisuals(String type) {
    switch (type) {
      case 'like':
        return (Icons.favorite_rounded, Colors.white, const Color(0xFFFF3B30));
      case 'comment':
        return (
          Icons.chat_bubble_rounded,
          Colors.white,
          const Color(0xFF007AFF),
        );
      case 'mention':
        return (
          Icons.alternate_email_rounded,
          Colors.white,
          const Color(0xFFFF6A2A),
        );
      case 'match':
        return (
          Icons.local_fire_department_rounded,
          Colors.white,
          const Color(0xFFFF2D55),
        );
      default:
        return (
          Icons.notifications_rounded,
          Colors.white,
          const Color(0xFFFF6A2A),
        );
    }
  }
}

// ── User profile preview sheet ──────────────────────────

class _UserProfilePreviewSheet extends StatefulWidget {
  final String userId;
  final String fallbackName;
  final ProfileRepository profileRepository;

  const _UserProfilePreviewSheet({
    required this.userId,
    required this.fallbackName,
    required this.profileRepository,
  });

  @override
  State<_UserProfilePreviewSheet> createState() =>
      _UserProfilePreviewSheetState();
}

class _UserProfilePreviewSheetState extends State<_UserProfilePreviewSheet> {
  UserProfile? _profile;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    final prof = await widget.profileRepository.getProfileById(widget.userId);
    if (mounted) {
      setState(() {
        _profile = prof;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: _isLoading
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: CircularProgressIndicator(color: Color(0xFFFF6A2A)),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFFF7A28),
                            width: 2.5,
                          ),
                        ),
                        child: ClipOval(
                          child: (_profile?.photos.isNotEmpty == true)
                              ? CachedNetworkImage(
                                  imageUrl: ApiConfig.resolveImageUrl(
                                    _profile!.photos.first,
                                  ),
                                  fit: BoxFit.cover,
                                  memCacheWidth: 228,
                                  fadeInDuration: const Duration(
                                    milliseconds: 150,
                                  ),
                                  placeholder: (_, _) =>
                                      Container(color: const Color(0xFFF3EDE8)),
                                  errorWidget: (_, _, _) => const Icon(
                                    Icons.person_rounded,
                                    size: 40,
                                    color: Color(0xFFD6CDC7),
                                  ),
                                )
                              : const Icon(
                                  Icons.person_rounded,
                                  size: 40,
                                  color: Color(0xFFD6CDC7),
                                ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    _profile?.displayName ??
                                        widget.fallbackName,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.lovyText,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (_profile != null && _profile!.age > 0) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    '${_profile!.age}',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF757575),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (_profile?.city.isNotEmpty == true) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on_outlined,
                                    color: Color(0xFFFF6A2A),
                                    size: 14,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    _profile!.city,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      color: const Color(0xFF757575),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_profile?.bio.isNotEmpty == true) ...[
                    const SizedBox(height: 18),
                    Text(
                      'About',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.lovyText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _profile!.bio,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        color: const Color(0xFF4A4A4A),
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (_profile?.interests.isNotEmpty == true) ...[
                    const SizedBox(height: 18),
                    Text(
                      'Interests',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.lovyText,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _profile!.interests.map((it) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF2EC),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFFFDEC9)),
                          ),
                          child: Text(
                            it,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFFF6A2A),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }
}
