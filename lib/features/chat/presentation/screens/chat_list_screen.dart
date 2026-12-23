import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../stories/data/stories_repository.dart';
import '../../../stories/models/story.dart';
import '../../../stories/presentation/screens/story_viewer_screen.dart';
import '../../../stories/presentation/widgets/animated_story_ring.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/services/app_events.dart';
import '../../../../core/services/world_unread_service.dart';
import '../../../auth/auth_routes.dart';
import '../../data/chat_repository.dart';
import '../../models/chat_conversation.dart';
import 'chat_conversation_screen.dart';
import '../../../world/presentation/screens/world_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';

class ChatListScreen extends StatefulWidget {
  final ChatRepository? chatRepository;
  final bool isEmbedded;
  final Function(int)? onTabSelected;
  final bool isActive;

  const ChatListScreen({
    super.key,
    this.chatRepository,
    this.isEmbedded = false,
    this.onTabSelected,
    this.isActive = true,
  });

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen>
    with WidgetsBindingObserver {
  late final ChatRepository _chatRepo;
  List<ChatConversation> _conversations = [];
  final StoriesRepository _storiesRepo = StoriesRepository();
  List<StoryUser> _storyUsers = [];
  bool _isLoading = true;
  String _searchQuery = '';
  StreamSubscription<AppEvent>? _eventSubscription;
  Timer? _refreshTimer;
  int _requestVersion = 0;
  bool _isFetching = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _chatRepo = widget.chatRepository ?? ChatRepository();

    if (widget.isActive) {
      _loadConversations();
      _loadStories();
      _startRefreshTimer();
    }

    _eventSubscription = AppEvents.stream.listen((event) {
      if (event == AppEvent.conversationsChanged && widget.isActive) {
        _loadConversations(showLoader: false);
      }
    });
  }

  void _startRefreshTimer() {
    _refreshTimer?.cancel();

    _refreshTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted &&
          widget.isActive &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _loadConversations(showLoader: false);
      }
    });
  }

  @override
  void didUpdateWidget(covariant ChatListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!oldWidget.isActive && widget.isActive) {
      _loadConversations(showLoader: false);
      _loadStories();
      _startRefreshTimer();
    } else if (oldWidget.isActive && !widget.isActive) {
      _refreshTimer?.cancel();
      _refreshTimer = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _eventSubscription?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.isActive) {
      _loadConversations(showLoader: false);
    }
  }

  Future<void> _loadConversations({bool showLoader = true}) async {
    if (_isFetching || !widget.isActive) return;

    _isFetching = true;
    final requestVersion = ++_requestVersion;

    if (showLoader && mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final items = await _chatRepo.fetchConversations();

      if (mounted && requestVersion == _requestVersion) {
        setState(() {
          _conversations = items;
          _isLoading = false;
        });
      }
    } finally {
      _isFetching = false;
    }
  }

  Future<void> _loadStories() async {
    try {
      final stories = await _storiesRepo.fetchStories();
      if (!mounted) return;
      setState(() => _storyUsers = stories);
    } catch (e) {
      debugPrint('CHAT STORIES LOAD ERROR: $e');
    }
  }

  Future<void> _openPartnerStories(ChatConversation convo) async {
    final index = _storyUsers.indexWhere(
      (user) => user.userId == convo.partnerUserId && user.stories.isNotEmpty,
    );

    if (index < 0) return;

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

  Widget _buildAvatarImage(String url) {
    final resolvedUrl = ApiConfig.resolveImageUrl(url);

    if (resolvedUrl.isEmpty) {
      return Container(
        color: const Color(0xFFF3EDE8),
        child: const Center(
          child: Icon(Icons.person_rounded, color: Color(0xFFD6CDC7)),
        ),
      );
    }

    return CachedNetworkImage(
      imageUrl: resolvedUrl,
      fit: BoxFit.cover,
      memCacheWidth: 180,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (context, url) => Container(
        color: const Color(0xFFF3EDE8),
        child: const Center(
          child: SizedBox(
            width: 18,
            height: 18,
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
          child: Icon(Icons.person_rounded, color: Color(0xFFD6CDC7)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _conversations.where((c) {
      if (_searchQuery.isEmpty) return true;
      return c.partnerName.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildTopBar(),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: 8,
              ),
              child: TextField(
                onChanged: (val) => setState(() => _searchQuery = val),
                decoration: InputDecoration(
                  hintText: 'Search chats...',
                  hintStyle: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 14,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: Color(0xFFFF6A2A),
                    size: 22,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFFBF6F2),
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            _buildWorldEntryCard(),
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
                      onRefresh: _loadConversations,
                      color: const Color(0xFFFF6A2A),
                      child: filtered.isEmpty
                          ? _buildEmptyState()
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.lg,
                                vertical: 8,
                              ),
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) => const Divider(
                                height: 1,
                                color: Color(0xFFF6EFEA),
                              ),
                              itemBuilder: (ctx, idx) =>
                                  _buildConversationItem(filtered[idx]),
                            ),
                    ),
            ),
            if (!widget.isEmbedded) _buildBottomNav(),
          ],
        ),
      ),
    );
  }

  Widget _buildWorldEntryCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Material(
        color: const Color(0xFFFFF1E9),
        borderRadius: BorderRadius.circular(17),
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const WorldScreen()),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: const Color(0xFFFFE0D0)),
            ),
            child: Row(
              children: [
                Container(
                  width: 43,
                  height: 43,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFF6A2A),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.public_rounded,
                    color: Colors.white,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lovy World',
                        style: GoogleFonts.plusJakartaSans(
                          color: AppColors.lovyText,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'One world. One chat. Stay anonymous.',
                        style: GoogleFonts.plusJakartaSans(
                          color: AppColors.lovyMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const WorldUnreadBadge(),
                const SizedBox(width: 8),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Color(0xFFFF6A2A),
                  size: 16,
                ),
              ],
            ),
          ),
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
    );
  }

  Widget _buildConversationItem(ChatConversation convo) {
    return InkWell(
      onTap: () async {
        final wasBlocked = await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ChatConversationScreen(
              conversation: convo,
              chatRepository: _chatRepo,
            ),
          ),
        );

        if (wasBlocked == true && mounted) {
          setState(() {
            _conversations.removeWhere(
              (c) => c.id == convo.id || c.partnerUserId == convo.partnerUserId,
            );
          });
        }

        _loadConversations();
      },
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Stack(
              children: [
                GestureDetector(
                  onTap:
                      _storyUsers.any(
                        (user) =>
                            user.userId == convo.partnerUserId &&
                            user.stories.isNotEmpty,
                      )
                      ? () => _openPartnerStories(convo)
                      : null,
                  child:
                      _storyUsers.any(
                        (user) =>
                            user.userId == convo.partnerUserId &&
                            user.stories.isNotEmpty,
                      )
                      ? AnimatedStoryRing(
                          size: 54,
                          padding: 3,
                          child: ClipOval(
                            child: _buildAvatarImage(convo.partnerPhotoUrl),
                          ),
                        )
                      : Container(
                          width: 54,
                          height: 54,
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
                              child: _buildAvatarImage(convo.partnerPhotoUrl),
                            ),
                          ),
                        ),
                ),
                Positioned(
                  bottom: 2,
                  right: 2,
                  child: Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      color: convo.partnerIsOnline
                          ? const Color(0xFF2E7D32)
                          : const Color(0xFF9E9E9E),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        convo.partnerName,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: convo.unreadCount > 0
                              ? FontWeight.w800
                              : FontWeight.w700,
                          color: AppColors.lovyText,
                        ),
                      ),
                      if (convo.timeAgo.isNotEmpty)
                        Text(
                          convo.timeAgo,
                          style: TextStyle(
                            fontSize: 12,
                            color: convo.unreadCount > 0
                                ? const Color(0xFFFF6A2A)
                                : const Color(0xFF8E8E93),
                            fontWeight: convo.unreadCount > 0
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          convo.lastMessagePreview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: convo.unreadCount > 0
                                ? const Color(0xFF1E1E1E)
                                : const Color(0xFF757575),
                            fontWeight: convo.unreadCount > 0
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (convo.unreadCount > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFF7A28), Color(0xFFFF4124)],
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${convo.unreadCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      children: [
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.58,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF2EC),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: Color(0xFFFF6A2A),
                    size: 36,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'No Messages Yet',
                  style: GoogleFonts.fredoka(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lovyText,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'When you match with someone,\nyou can chat with them here.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    color: AppColors.lovyMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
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
          _buildNavItem(2, Icons.chat_bubble_rounded, 'Chat'),
          _buildNavItem(3, Icons.style_outlined, 'Feed'),
          _buildNavItem(4, Icons.person_outline_rounded, 'Profile'),
        ],
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = index == 2;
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
