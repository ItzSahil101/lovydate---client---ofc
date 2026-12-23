import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:video_player/video_player.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_config.dart';
import '../../../stories/data/stories_repository.dart';
import '../../../stories/models/story.dart';
import '../../../stories/presentation/screens/story_viewer_screen.dart';
import '../../../stories/presentation/widgets/animated_story_ring.dart';
import '../../../../core/services/app_events.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../profile/models/user_profile.dart';
import '../../../profile/presentation/screens/user_profile_detail_screen.dart';
import '../../data/chat_repository.dart';
import '../../models/chat_conversation.dart';
import '../../models/chat_message.dart';
import '../widgets/chat_image_viewer.dart';
import '../widgets/slide_to_reply.dart';
import 'package:cached_network_image/cached_network_image.dart';

Map<String, String> get _chatMediaHeaders {
  final token = ApiClient().accessToken;
  if (token == null || token.isEmpty) return const {};
  return {'Authorization': 'Bearer $token'};
}

class ChatConversationScreen extends StatefulWidget {
  final ChatConversation conversation;
  final ChatRepository? chatRepository;
  final ProfileRepository? profileRepository;

  const ChatConversationScreen({
    super.key,
    required this.conversation,
    this.chatRepository,
    this.profileRepository,
  });

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  late final ChatRepository _chatRepo;
  late final ProfileRepository _profileRepo;
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _mediaPicker = ImagePicker();
  final AudioRecorder _audioRecorder = AudioRecorder();

  List<ChatMessage> _messages = [];
  bool _isLoading = true;
  bool _isPolling = false;
  String? _loadError;
  ChatMessage? _replyingTo;
  String? _expandedMessageId;
  final FocusNode _composerFocus = FocusNode();
  final Set<String> _busyMessageIds = {};
  int _messageRevision = 0;
  bool _isSending = false;
  bool _isUploading = false;
  bool _isRecording = false;
  Duration _recordingDuration = Duration.zero;
  Timer? _recordingTimer;
  // Poll for new messages every four seconds.
  Timer? _pollTimer;
  StreamSubscription<AppEvent>? _eventSubscription;
  String _currentUserId = '';
  late ChatConversation _convo;
  final StoriesRepository _storiesRepo = StoriesRepository();
  List<StoryUser> _storyUsers = [];
  int _pollCount = 0;

  @override
  void initState() {
    super.initState();
    _chatRepo = widget.chatRepository ?? ChatRepository();
    _profileRepo = widget.profileRepository ?? ProfileRepository();
    _convo = widget.conversation;
    _currentUserId = ApiClient().currentUserId ?? '';
    _loadPartnerStories();
    NotificationService.instance.setActiveConversation(_convo.id);
    _eventSubscription = AppEvents.stream.listen((event) {
      if (event == AppEvent.conversationsChanged && mounted) {
        _pollMessages();
      }
    });
    _loadMessages(initial: true);

    // If conversation details are sparse (e.g. redirected from push notification), fetch fresh metadata
    if (_convo.partnerName == 'Match' || _convo.partnerPhotoUrl.isEmpty) {
      _chatRepo.fetchConversationDetails(_convo.id).then((updated) {
        if (updated != null && mounted) {
          setState(() => _convo = updated);
        }
      });
    }

    // Poll for new messages and active status every 4 seconds
    _pollTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _pollMessages(),
    );
  }

  @override
  void dispose() {
    NotificationService.instance.clearActiveConversation(_convo.id);
    _eventSubscription?.cancel();
    _pollTimer?.cancel();
    _recordingTimer?.cancel();
    _audioRecorder.dispose();
    _composerFocus.dispose();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // Load messages and show the initial loading state.
  Future<void> _loadMessages({bool initial = false}) async {
    setState(() {
      _isLoading = initial;
      _loadError = null;
    });
    try {
      final msgs = await _chatRepo.fetchMessages(
        _convo.id,
        currentUserId: _currentUserId,
      );
      if (!mounted) return;
      setState(() {
        _messages = msgs;
        _isLoading = false;
      });
      _scrollToBottom();
      _markLatestRead();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Messages could not be loaded. Please try again.';
      });
    }
  }

  bool get _isAtBottom =>
      !_scrollController.hasClients || _scrollController.position.pixels <= 80;

  void _markLatestRead() {
    if (_messages.isEmpty || !_isAtBottom) return;
    final messages = _messages.where((m) => !m.id.startsWith('temp_'));
    if (messages.isNotEmpty) {
      _chatRepo.markRead(_convo.id, messages.last.id);
    }
  }

  Future<void> _pollMessages() async {
    if (_isLoading ||
        _isPolling ||
        _isSending ||
        _isUploading ||
        _busyMessageIds.isNotEmpty) {
      return;
    }
    _isPolling = true;
    final revision = _messageRevision;
    try {
      _pollCount++;
      if (_pollCount % 3 == 0) {
        final updated = await _chatRepo.fetchConversationDetails(_convo.id);
        if (updated != null && mounted) setState(() => _convo = updated);
      }
      final msgs = await _chatRepo.fetchMessages(
        _convo.id,
        currentUserId: _currentUserId,
      );
      if (!mounted || revision != _messageRevision) return;
      final atBottom = _isAtBottom;
      final previousLastId = _messages.isEmpty ? null : _messages.last.id;
      // The same IDs may carry new receipts, reactions, or an unsent notice.
      setState(() {
        _messages = msgs;
        _loadError = null;
        if (_replyingTo != null) {
          final target = msgs.where((m) => m.id == _replyingTo!.id);
          if (target.isEmpty || target.first.isUnsent) _replyingTo = null;
        }
      });
      if (atBottom && msgs.isNotEmpty && msgs.last.id != previousLastId) {
        _scrollToBottom();
      }
      if (atBottom) _markLatestRead();
    } catch (_) {
      // Keep the current conversation visible during temporary network failures.
    } finally {
      _isPolling = false;
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      // A reversed list keeps the newest edge at zero even as media loads or
      // the keyboard changes the viewport height.
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _handleSendMessage() async {
    final text = _textController.text.trim();
    if (!_convo.isMatched || text.isEmpty || _isSending) return;

    final reply = _replyingTo;
    _messageRevision++;
    _textController.clear();
    setState(() {
      _isSending = true;
      _replyingTo = null;
    });

    final optimisticMsg = ChatMessage(
      id: 'temp_${DateTime.now().millisecondsSinceEpoch}',
      conversationId: _convo.id,
      senderId: _currentUserId,
      content: text,
      replyTo: _replySnapshot(reply),
      createdAt: DateTime.now().toIso8601String(),
      isMe: true,
    );

    setState(() => _messages.add(optimisticMsg));
    _scrollToBottom();

    final sent = await _chatRepo.sendMessage(
      _convo.id,
      text,
      replyToMessageId: reply?.id,
      currentUserId: _currentUserId,
    );
    if (!mounted) return;
    _messageRevision++;
    setState(() {
      _isSending = false;
      final idx = _messages.indexWhere((m) => m.id == optimisticMsg.id);
      if (idx != -1) {
        if (sent == null) {
          _messages.removeAt(idx);
        } else {
          _messages[idx] = sent;
        }
      }
    });
    if (sent == null) {
      if (_textController.text.isEmpty) {
        _textController.text = text;
        setState(() => _replyingTo = reply);
      }
      _showError('Message could not be sent. Please try again.');
    }
  }

  Future<void> _pickAndSendMedia() async {
    if (!_convo.isMatched) return;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(
                Icons.photo_camera_rounded,
                color: Color(0xFFFF6A2A),
              ),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickMedia(ImageSource.camera, isVideo: false);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library_rounded,
                color: Color(0xFFFF6A2A),
              ),
              title: const Text('Choose Photo from Gallery'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickMedia(ImageSource.gallery, isVideo: false);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickMedia(ImageSource source, {bool isVideo = false}) async {
    try {
      final XFile? file = isVideo
          ? await _mediaPicker.pickVideo(source: source)
          : await _mediaPicker.pickImage(source: source, imageQuality: 85);

      if (file == null) return;
      await _uploadAndSendFile(file);
    } catch (e) {
      _showError('Could not pick media: $e');
    }
  }

  Future<void> _toggleVoiceRecording() async {
    if (!_convo.isMatched) return;
    if (_isRecording) {
      await _stopAndSendVoiceRecording();
    } else {
      await _startVoiceRecording();
    }
  }

  Future<void> _startVoiceRecording() async {
    final hasPermission = await _audioRecorder.hasPermission();
    if (!hasPermission) {
      _showError('Microphone permission is required to record audio.');
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final path =
        '${tempDir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

    await _audioRecorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000),
      path: path,
    );

    setState(() {
      _isRecording = true;
      _recordingDuration = Duration.zero;
    });

    _recordingTimer?.cancel();
    _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;

      setState(() {
        _recordingDuration += const Duration(seconds: 1);
      });

      if (_recordingDuration.inSeconds >= 32) {
        _recordingTimer?.cancel();
        _stopAndSendVoiceRecording();
      }
    });
  }

  Future<void> _stopAndSendVoiceRecording() async {
    _recordingTimer?.cancel();
    final path = await _audioRecorder.stop();

    setState(() => _isRecording = false);

    if (path == null) return;

    if (_recordingDuration.inSeconds < 1) {
      _showError('Recording was too short.');
      return;
    }

    final file = XFile(path);
    await _uploadAndSendFile(file, duration: _recordingDuration);
  }

  Future<void> _discardVoiceRecording() async {
    _recordingTimer?.cancel();

    await _audioRecorder.stop();

    if (!mounted) return;

    setState(() {
      _isRecording = false;
      _recordingDuration = Duration.zero;
    });
  }

  Future<void> _uploadAndSendFile(XFile file, {Duration? duration}) async {
    if (!_convo.isMatched) return;
    final reply = _replyingTo;
    _messageRevision++;
    final optimisticId = 'temp_${DateTime.now().millisecondsSinceEpoch}';
    final nameLower = file.name.toLowerCase();

    // Determine media type for the optimistic bubble
    String optimisticType = 'image';
    String optimisticMime = 'image/jpeg';
    if (nameLower.endsWith('.mp4') ||
        nameLower.endsWith('.mov') ||
        nameLower.endsWith('.webm') ||
        nameLower.endsWith('.mkv')) {
      optimisticType = 'video';
      optimisticMime = 'video/mp4';
    } else if (nameLower.endsWith('.m4a') ||
        nameLower.endsWith('.aac') ||
        nameLower.endsWith('.mp3') ||
        nameLower.endsWith('.wav') ||
        nameLower.endsWith('.ogg')) {
      optimisticType = 'audio';
      optimisticMime = 'audio/m4a';
    }

    // Show an optimistic bubble immediately so the user sees feedback
    final optimisticMsg = ChatMessage(
      id: optimisticId,
      conversationId: _convo.id,
      senderId: _currentUserId,
      content: '',
      replyTo: _replySnapshot(reply),
      type: optimisticType,
      mediaUrl: (optimisticType == 'image' && !kIsWeb) ? file.path : '',
      mimeType: optimisticMime,
      durationSeconds: duration != null
          ? (duration.inMilliseconds / 1000).ceil()
          : 0,
      createdAt: DateTime.now().toIso8601String(),
      isMe: true,
    );

    setState(() {
      _isUploading = true;
      _replyingTo = null;
      _messages.add(optimisticMsg);
    });
    _scrollToBottom();

    // Upload
    final uploadResponse = await ApiClient().uploadChatMedia(
      file,
      duration: duration,
    );
    if (!mounted) return;

    if (!uploadResponse.isSuccess || uploadResponse.data == null) {
      setState(() {
        _isUploading = false;
        _messages.removeWhere((m) => m.id == optimisticId);
        _replyingTo ??= reply;
      });
      _showError(uploadResponse.errorMessage ?? 'Media upload failed.');
      return;
    }

    // Send the message to the server
    final sent = await _chatRepo.sendAttachment(
      _convo.id,
      uploadResponse.data!,
      replyToMessageId: reply?.id,
      currentUserId: _currentUserId,
    );
    if (!mounted) return;

    _messageRevision++;
    setState(() {
      _isUploading = false;
      final idx = _messages.indexWhere((m) => m.id == optimisticId);
      if (sent != null) {
        if (idx != -1) {
          _messages[idx] = sent;
        } else {
          _messages.add(sent);
        }
      } else {
        if (idx != -1) _messages.removeAt(idx);
        _replyingTo ??= reply;
      }
    });

    if (sent == null) {
      _showError('The upload completed, but the message could not be sent.');
    } else {
      _scrollToBottom();
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _openPartnerProfile() async {
    final prof = await _profileRepo.fetchUserProfile(_convo.partnerUserId);
    if (!mounted) return;
    if (prof != null) {
      final wasBlocked = await UserProfileDetailScreen.show(context, prof);
      if (wasBlocked == true && mounted) Navigator.of(context).pop(true);
    } else {
      final fallback = UserProfile(
        id: _convo.partnerUserId,
        displayName: _convo.partnerName,
        age: _convo.partnerAge,
        city: _convo.partnerCity,
        bio: '',
        photos: _convo.partnerPhotoUrl.isNotEmpty
            ? [_convo.partnerPhotoUrl]
            : [],
      );
      final wasBlocked = await UserProfileDetailScreen.show(context, fallback);
      if (wasBlocked == true && mounted) Navigator.of(context).pop(true);
    }
  }

  void _showBlockConfirmation() {
    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Block ${_convo.partnerName}?',
          style: GoogleFonts.fredoka(fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'They will no longer be able to message you or see your profile. This conversation will be removed immediately.',
          style: TextStyle(fontSize: 14, color: Color(0xFF555555)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(dlgCtx).pop();
              try {
                await ApiClient().post(
                  '/blocks',
                  body: {'targetUserId': _convo.partnerUserId},
                );
              } catch (_) {}
              if (mounted) {
                Navigator.of(context).pop(true);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Blocked ${_convo.partnerName}')),
                );
              }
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

  void _showReportDialog() {
    final reasons = [
      'Inappropriate messages or harassment',
      'Fake profile or scam',
      'Spam or advertising',
      'Other concerns',
    ];
    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Report ${_convo.partnerName}',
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
                    body: {'targetUserId': _convo.partnerUserId, 'reason': r},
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

  bool get _hasPartnerStory => _storyUsers.any(
    (user) => user.userId == _convo.partnerUserId && user.stories.isNotEmpty,
  );

  Future<void> _loadPartnerStories() async {
    try {
      final users = await _storiesRepo.fetchStories();
      if (mounted) setState(() => _storyUsers = users);
    } catch (_) {
      // Chat remains available if stories cannot be loaded.
    }
  }

  Future<void> _openPartnerStories() async {
    final index = _storyUsers.indexWhere(
      (user) => user.userId == _convo.partnerUserId && user.stories.isNotEmpty,
    );
    if (index < 0) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StoryViewerScreen(
          storyUsers: _storyUsers,
          initialUserIndex: index,
          currentUserId: _currentUserId,
          repository: _storiesRepo,
        ),
      ),
    );
    if (mounted) _loadPartnerStories();
  }

  Widget _buildAvatarImage(String url) {
    final resolvedUrl = ApiConfig.resolveImageUrl(url);

    Widget placeholder() => Container(
      color: const Color(0xFFF3EDE8),
      child: const Center(
        child: Icon(Icons.person_rounded, color: Color(0xFFD6CDC7)),
      ),
    );

    if (resolvedUrl.isEmpty) return placeholder();

    return CachedNetworkImage(
      httpHeaders: _chatMediaHeaders,
      imageUrl: resolvedUrl,
      fit: BoxFit.cover,
      memCacheWidth: 120,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (_, _) => placeholder(),
      errorWidget: (_, _, _) => placeholder(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF7F4),
      resizeToAvoidBottomInset: true,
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
        titleSpacing: 0,
        title: GestureDetector(
          onTap: _openPartnerProfile,
          child: Row(
            children: [
              Stack(
                children: [
                  GestureDetector(
                    onTap: _hasPartnerStory ? _openPartnerStories : null,
                    child: _hasPartnerStory
                        ? AnimatedStoryRing(
                            size: 40,
                            padding: 2.5,
                            child: _buildAvatarImage(_convo.partnerPhotoUrl),
                          )
                        : Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFFFF7A28), Color(0xFFFF4124)],
                              ),
                            ),
                            padding: const EdgeInsets.all(1.5),
                            child: ClipOval(
                              child: _buildAvatarImage(_convo.partnerPhotoUrl),
                            ),
                          ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: _convo.partnerIsOnline
                            ? const Color(0xFF2E7D32)
                            : const Color(0xFF9E9E9E),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _convo.partnerName,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.lovyText,
                      ),
                    ),
                    Row(
                      children: [
                        if (_convo.partnerIsOnline) ...[
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(right: 4),
                            decoration: const BoxDecoration(
                              color: Color(0xFF2E7D32),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                        Text(
                          _convo.activeStatus,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            color: _convo.partnerIsOnline
                                ? const Color(0xFF2E7D32)
                                : const Color(0xFF757575),
                            fontWeight: _convo.partnerIsOnline
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(
              Icons.more_vert_rounded,
              color: Color(0xFF1E1E1E),
              size: 22,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onSelected: (val) {
              if (val == 'profile') _openPartnerProfile();
              if (val == 'report') _showReportDialog();
              if (val == 'block') _showBlockConfirmation();
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'profile',
                child: Row(
                  children: [
                    Icon(
                      Icons.person_outline_rounded,
                      size: 20,
                      color: Color(0xFF555555),
                    ),
                    SizedBox(width: 10),
                    Text(
                      'View Profile',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'report',
                child: Row(
                  children: [
                    Icon(Icons.flag_outlined, size: 20, color: Colors.orange),
                    SizedBox(width: 10),
                    Text(
                      'Report User',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.orange,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'block',
                child: Row(
                  children: [
                    Icon(Icons.block_rounded, size: 20, color: Colors.red),
                    SizedBox(width: 10),
                    Text(
                      'Block User',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.red,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Color(0xFFFF6A2A),
                        ),
                      ),
                    )
                  : _loadError != null && _messages.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_loadError!),
                          TextButton(
                            onPressed: () => _loadMessages(initial: true),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  : _messages.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: const BoxDecoration(
                              color: Color(0xFFFFF2EC),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              color: Color(0xFFFF6A2A),
                              size: 30,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Say hello to ${_convo.partnerName}!',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.lovyText,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Break the ice and start a conversation.',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
                              color: const Color(0xFF757575),
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      key: const ValueKey('chat-message-list'),
                      controller: _scrollController,
                      reverse: true,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      itemCount: _messages.length,
                      itemBuilder: (ctx, idx) {
                        final messageIndex = _messages.length - 1 - idx;
                        final msg = _messages[messageIndex];
                        final isLastInGroup =
                            messageIndex == _messages.length - 1 ||
                            _messages[messageIndex + 1].senderId !=
                                msg.senderId;
                        return Padding(
                          key: ValueKey(msg.id),
                          padding: EdgeInsets.only(
                            bottom: isLastInGroup ? 8 : 3,
                          ),
                          child: _buildMessageBubble(msg, isLastInGroup),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Container(
            color: Colors.white,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_replyingTo != null) _buildReplyComposer(),
                _buildInputBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _isOnlyEmoji(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    final emojiRegex = RegExp(
      r'^[\u{1F300}-\u{1F9FF}\u{2600}-\u{26FF}\u{2700}-\u{27BF}\u{1F1E6}-\u{1F1FF}\u{1F600}-\u{1F64F}\u{1F680}-\u{1F6FF}\u{1F900}-\u{1F9FF}\u{1FA70}-\u{1FAFF}\u{200D}\u{FE0F}\s]+$',
      unicode: true,
    );
    if (!emojiRegex.hasMatch(trimmed)) return false;
    final runesCount = trimmed.replaceAll(RegExp(r'\s+'), '').runes.length;
    return runesCount >= 1 && runesCount <= 8;
  }

  ChatMessageReply? _replySnapshot(ChatMessage? message) => message == null
      ? null
      : ChatMessageReply(
          id: message.id,
          senderId: message.senderId,
          content: message.content,
          type: message.type,
          isUnsent: message.isUnsent,
        );

  String _preview(String content, String type, bool isUnsent) {
    if (isUnsent) return 'Message unsent';
    if (content.isNotEmpty) return content;
    return switch (type) {
      'image' => 'Photo',
      'video' => 'Video',
      'audio' => 'Voice message',
      _ => 'Message',
    };
  }

  void _startReply(ChatMessage msg) {
    if (!_convo.isMatched || msg.isUnsent || msg.id.startsWith('temp_')) return;
    setState(() => _replyingTo = msg);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _composerFocus.requestFocus();
    });
  }

  Widget _buildReplyComposer() {
    final msg = _replyingTo!;
    return Container(
      key: const ValueKey('reply-composer'),
      color: Colors.white,
      padding: const EdgeInsets.only(left: 16, top: 8, bottom: 4),
      child: Row(
        children: [
          const Icon(Icons.reply_rounded, color: Color(0xFFFF6A2A)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Replying to ${msg.isMe ? 'yourself' : _convo.partnerName}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                Text(
                  _preview(msg.content, msg.type, msg.isUnsent),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Cancel reply',
            onPressed: () => setState(() => _replyingTo = null),
            icon: const Icon(Icons.close, size: 20),
          ),
        ],
      ),
    );
  }

  Future<void> _showMessageActions(ChatMessage msg) async {
    if (msg.id.startsWith('temp_') || _busyMessageIds.contains(msg.id)) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!msg.isUnsent) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children:
                      [
                        '\u2764\uFE0F',
                        '\u{1F602}',
                        '\u{1F62E}',
                        '\u{1F622}',
                        '\u{1F44D}',
                        '\u{1F525}',
                      ].map((emoji) {
                        final selected = msg.reactions.any(
                          (r) => r.userId == _currentUserId && r.emoji == emoji,
                        );
                        return Flexible(
                          child: IconButton(
                            tooltip: selected
                                ? 'Remove $emoji reaction'
                                : 'React $emoji',
                            style: IconButton.styleFrom(
                              backgroundColor: selected
                                  ? const Color(0xFFFFE3D8)
                                  : null,
                            ),
                            icon: Text(
                              emoji,
                              style: const TextStyle(fontSize: 26),
                            ),
                            onPressed: () => Navigator.pop(
                              ctx,
                              'react:${selected ? '' : emoji}',
                            ),
                          ),
                        );
                      }).toList(),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.reply_rounded),
                title: const Text('Reply'),
                onTap: () => Navigator.pop(ctx, 'reply'),
              ),
            ],
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Delete for me'),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
            if (msg.isMe && !msg.isUnsent)
              ListTile(
                leading: const Icon(Icons.undo_rounded),
                title: const Text('Unsend message'),
                subtitle: const Text('Remove for everyone'),
                onTap: () => Navigator.pop(ctx, 'unsend'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    // A poll may have unsent or deleted this message while the sheet was open.
    final current = _messages.where((m) => m.id == msg.id);
    if (current.isEmpty) return;
    if (action == 'reply') {
      _startReply(current.first);
      return;
    }
    await _applyMessageAction(current.first, action);
  }

  Future<void> _applyMessageAction(ChatMessage msg, String action) async {
    if (_busyMessageIds.contains(msg.id)) return;
    _messageRevision++;
    setState(() => _busyMessageIds.add(msg.id));
    try {
      if (action == 'delete') {
        final deleted = await _chatRepo.deleteMessageForMe(_convo.id, msg.id);
        if (!mounted) return;
        if (!deleted) throw StateError('delete failed');
        setState(() {
          _messages.removeWhere((m) => m.id == msg.id);
          if (_replyingTo?.id == msg.id) _replyingTo = null;
        });
      } else {
        final ChatMessage? updated;
        if (action == 'unsend') {
          updated = await _chatRepo.unsendMessage(
            _convo.id,
            msg.id,
            currentUserId: _currentUserId,
          );
        } else {
          updated = await _chatRepo.reactToMessage(
            _convo.id,
            msg.id,
            action.substring(6),
            currentUserId: _currentUserId,
          );
        }
        if (!mounted) return;
        if (updated == null) throw StateError('message action failed');
        final updatedMessage = updated;
        setState(() {
          _messages = _messages.map((m) {
            if (m.id == updatedMessage.id) return updatedMessage;
            if (updatedMessage.isUnsent && m.replyTo?.id == updatedMessage.id) {
              return m.copyWith(replyTo: _replySnapshot(updatedMessage));
            }
            return m;
          }).toList();
          if (updatedMessage.isUnsent && _replyingTo?.id == updatedMessage.id) {
            _replyingTo = null;
          }
        });
      }
    } catch (_) {
      _showError('Could not update this message. Please try again.');
    } finally {
      _messageRevision++;
      if (mounted) setState(() => _busyMessageIds.remove(msg.id));
    }
  }

  void _openImage(ChatMessage msg) {
    final ImageProvider provider = msg.id.startsWith('temp_') && !kIsWeb
        ? FileImage(File(msg.mediaUrl))
        : CachedNetworkImageProvider(
            ApiConfig.resolveImageUrl(msg.mediaUrl),
            headers: _chatMediaHeaders,
          );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatImageViewer(
          image: provider,
          senderName: msg.isMe ? 'You' : _convo.partnerName,
          time: msg.formattedTime,
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg, bool isLastInGroup) {
    final isMe = msg.isMe;
    final isPending = msg.id.startsWith('temp_');
    final emojiOnly =
        !msg.isUnsent &&
        msg.replyTo == null &&
        msg.type == 'text' &&
        _isOnlyEmoji(msg.content);
    final isMediaOnly =
        !msg.isUnsent &&
        (msg.type == 'image' || msg.type == 'video') &&
        msg.content.isEmpty &&
        msg.replyTo == null;
    final alignment = isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final latestOutgoing = _messages.lastWhere(
      (m) => m.isMe && !m.isUnsent,
      orElse: () => msg,
    );
    final showReceipt = isMe && !msg.isUnsent && latestOutgoing.id == msg.id;
    final bubble = GestureDetector(
      key: ValueKey('message-bubble-${msg.id}'),
      onTap: () => setState(
        () => _expandedMessageId = _expandedMessageId == msg.id ? null : msg.id,
      ),
      onLongPress: isPending ? null : () => _showMessageActions(msg),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.72,
        ),
        decoration: emojiOnly || msg.isUnsent
            ? null
            : isMediaOnly
            ? BoxDecoration(
                color: const Color(0xFFF0EBE5),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(!isMe && isLastInGroup ? 4 : 18),
                  bottomRight: Radius.circular(isMe && isLastInGroup ? 4 : 18),
                ),
              )
            : BoxDecoration(
                gradient: isMe
                    ? const LinearGradient(
                        colors: [Color(0xFFFF6A2A), Color(0xFFFF385C)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: isMe ? null : Colors.white,
                border: isMe
                    ? null
                    : Border.all(color: const Color(0xFFEDE5DE)),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(!isMe && isLastInGroup ? 4 : 18),
                  bottomRight: Radius.circular(isMe && isLastInGroup ? 4 : 18),
                ),
              ),
        clipBehavior: emojiOnly || msg.isUnsent ? Clip.none : Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (msg.replyTo != null && !msg.isUnsent)
              Container(
                margin: const EdgeInsets.fromLTRB(8, 8, 8, 2),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isMe
                      ? Colors.white.withValues(alpha: 0.18)
                      : const Color(0xFFFFF0E8),
                  borderRadius: BorderRadius.circular(10),
                  border: const Border(
                    left: BorderSide(color: Color(0xFFFFB89A), width: 3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg.replyTo!.senderId == _currentUserId
                          ? 'You'
                          : _convo.partnerName,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        color: isMe ? Colors.white : const Color(0xFFFF6A2A),
                      ),
                    ),
                    Text(
                      _preview(
                        msg.replyTo!.content,
                        msg.replyTo!.type,
                        msg.replyTo!.isUnsent,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: isMe ? Colors.white70 : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            _buildBubbleContent(msg, emojiOnly, isLastInGroup),
          ],
        ),
      ),
    );
    final counts = <String, int>{};
    for (final reaction in msg.reactions) {
      counts.update(reaction.emoji, (count) => count + 1, ifAbsent: () => 1);
    }
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignment,
      children: [
        bubble,
        if (counts.isNotEmpty && !msg.isUnsent)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Wrap(
              spacing: 4,
              children: counts.entries
                  .map(
                    (entry) => ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '${entry.key} ${entry.value}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () {
                        final selected = msg.reactions.any(
                          (r) =>
                              r.userId == _currentUserId &&
                              r.emoji == entry.key,
                        );
                        _applyMessageAction(
                          msg,
                          'react:${selected ? '' : entry.key}',
                        );
                      },
                    ),
                  )
                  .toList(),
            ),
          ),
        if (_expandedMessageId == msg.id || showReceipt)
          Padding(
            key: ValueKey('message-metadata-${msg.id}'),
            padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_expandedMessageId == msg.id)
                  Text(
                    msg.formattedTime,
                    style: const TextStyle(fontSize: 10, color: Colors.black54),
                  ),
                if (showReceipt) ...[
                  if (_expandedMessageId == msg.id) const SizedBox(width: 6),
                  Icon(
                    isPending
                        ? Icons.schedule
                        : msg.isSeen
                        ? Icons.done_all_rounded
                        : Icons.done_rounded,
                    size: 13,
                    color: msg.isSeen
                        ? const Color(0xFF2683CC)
                        : Colors.black45,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    isPending
                        ? 'Sending'
                        : msg.isSeen
                        ? 'Seen'
                        : 'Sent',
                    style: const TextStyle(fontSize: 10, color: Colors.black54),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
    return SlideToReply(
      key: ValueKey('reply-swipe-${msg.id}'),
      onReply: isPending || msg.isUnsent ? null : () => _startReply(msg),
      child: Row(
        mainAxisAlignment: isMe
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            if (isLastInGroup)
              SizedBox(
                width: 28,
                height: 28,
                child: ClipOval(
                  child: _buildAvatarImage(_convo.partnerPhotoUrl),
                ),
              )
            else
              const SizedBox(width: 28),
            const SizedBox(width: 8),
          ],
          Flexible(child: body),
        ],
      ),
    );
  }

  Widget _buildBubbleContent(
    ChatMessage msg,
    bool emojiOnly,
    bool isLastInGroup,
  ) {
    if (msg.isUnsent) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Text(
          '${msg.isMe ? 'You' : _convo.partnerName} unsent a message',
          style: const TextStyle(
            color: Colors.black45,
            fontStyle: FontStyle.italic,
            fontSize: 13,
          ),
        ),
      );
    }
    final pending = msg.id.startsWith('temp_');
    if (msg.type == 'image') {
      final placeholder = Container(
        color: const Color(0xFFF0EBE5),
        child: const Center(
          child: Icon(Icons.image_outlined, color: Color(0xFFBDBDBD), size: 28),
        ),
      );
      final resolvedNetworkUrl = ApiConfig.resolveImageUrl(msg.mediaUrl);
      final bool hasLocalFile =
          pending &&
          !kIsWeb &&
          msg.mediaUrl.isNotEmpty &&
          File(msg.mediaUrl).existsSync();

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: pending || msg.mediaUrl.isEmpty
                ? null
                : () => _openImage(msg),
            child: SizedBox(
              key: ValueKey('message-image-${msg.id}'),
              width: 240,
              height: 220,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasLocalFile)
                    Image.file(
                      File(msg.mediaUrl),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => placeholder,
                    )
                  else if (resolvedNetworkUrl.isNotEmpty)
                    CachedNetworkImage(
                      httpHeaders: _chatMediaHeaders,
                      imageUrl: resolvedNetworkUrl,
                      fit: BoxFit.cover,
                      memCacheWidth: 720,
                      fadeInDuration: const Duration(milliseconds: 150),
                      placeholder: (_, _) => placeholder,
                      errorWidget: (_, _, _) => placeholder,
                    )
                  else
                    placeholder,
                  if (pending)
                    Container(
                      color: Colors.black.withValues(alpha: 0.35),
                      child: const Center(
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  if (!pending && resolvedNetworkUrl.isNotEmpty)
                    const Positioned(
                      bottom: 8,
                      right: 8,
                      child: Icon(
                        Icons.open_in_full_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (msg.content.isNotEmpty) _messageText(msg.content, msg.isMe),
        ],
      );
    }
    if (pending && msg.type != 'text') {
      return Container(
        width: 200,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        color: const Color(0xFFF0EBE5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFFFF6A2A),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Uploading media...',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF555555),
              ),
            ),
          ],
        ),
      );
    }
    if (msg.type == 'video' && msg.mediaUrl.isNotEmpty) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 240,
            height: 180,
            child: _VideoMessageBubble(
              url: ApiConfig.resolveImageUrl(msg.mediaUrl),
            ),
          ),
          if (msg.content.isNotEmpty) _messageText(msg.content, msg.isMe),
        ],
      );
    }
    if (msg.type == 'audio' && msg.mediaUrl.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: _AudioMessageBubble(
          url: ApiConfig.resolveImageUrl(msg.mediaUrl),
          durationSeconds: msg.durationSeconds,
          isMe: msg.isMe,
        ),
      );
    }
    if (emojiOnly) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(
          msg.content,
          style: const TextStyle(fontSize: 38, height: 1.15),
        ),
      );
    }
    return _messageText(msg.content, msg.isMe);
  }

  Widget _messageText(String content, bool isMe) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
    child: Text(
      content,
      style: GoogleFonts.plusJakartaSans(
        color: isMe ? Colors.white : const Color(0xFF1E1E1E),
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        height: 1.38,
      ),
    ),
  );
  Widget _buildInputBar() {
    if (!_convo.isMatched) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 15),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFF0EAE4))),
        ),
        child: Text(
          "You aren't matched",
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFF8E8E93),
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
        border: const Border(top: BorderSide(color: Color(0xFFF0EAE4))),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Add photo',
            icon: const Icon(
              Icons.add_circle_outline_rounded,
              color: Color(0xFFFF6A2A),
              size: 26,
            ),
            onPressed: _isRecording ? null : _pickAndSendMedia,
          ),
          Expanded(
            child: _isRecording
                ? Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFEEEE),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFFFCDD2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.fiber_manual_record,
                          color: Colors.red,
                          size: 15,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Recording ${_formatDuration(_recordingDuration)}',
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700,
                              color: Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: _discardVoiceRecording,
                          child: const Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.red,
                            size: 21,
                          ),
                        ),
                      ],
                    ),
                  )
                : TextField(
                    controller: _textController,
                    focusNode: _composerFocus,
                    minLines: 1,
                    maxLines: 5,
                    enabled: true,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14.5,
                      color: const Color(0xFF1E1E1E),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Type a message',
                      hintStyle: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF8E8E93),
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
                    onSubmitted: (_) => _handleSendMessage(),
                  ),
          ),
          IconButton(
            tooltip: _isRecording
                ? 'Send voice message'
                : 'Record voice message',
            icon: Icon(
              _isRecording ? Icons.stop_circle_rounded : Icons.mic_none_rounded,
              color: _isRecording ? Colors.red : const Color(0xFFFF6A2A),
              size: 26,
            ),
            onPressed: _toggleVoiceRecording,
          ),
          if (!_isRecording)
            IconButton(
              icon: const Icon(
                Icons.send_rounded,
                color: Color(0xFFFF6A2A),
                size: 24,
              ),
              onPressed: _handleSendMessage,
            ),
        ],
      ),
    );
  }
}

class _AudioMessageBubble extends StatefulWidget {
  final String url;
  final int durationSeconds;
  final bool isMe;

  const _AudioMessageBubble({
    required this.url,
    required this.durationSeconds,
    required this.isMe,
  });

  @override
  State<_AudioMessageBubble> createState() => _AudioMessageBubbleState();
}

class _AudioMessageBubbleState extends State<_AudioMessageBubble> {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _stateSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<void>? _completeSubscription;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  double _playbackRate = 1.0;

  static const List<double> _waveformAmplitudes = [
    0.3,
    0.55,
    0.85,
    0.45,
    0.95,
    0.7,
    0.5,
    0.8,
    1.0,
    0.65,
    0.45,
    0.8,
    0.6,
    0.9,
    0.55,
    0.35,
    0.65,
    0.4,
  ];

  @override
  void initState() {
    super.initState();
    _stateSubscription = _player.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _isPlaying = state == PlayerState.playing);
    });
    _positionSubscription = _player.onPositionChanged.listen((pos) {
      if (mounted) setState(() => _position = pos);
    });
    _completeSubscription = _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _position = Duration.zero);
    });
  }

  @override
  void dispose() {
    _stateSubscription?.cancel();
    _positionSubscription?.cancel();
    _completeSubscription?.cancel();
    _player.dispose();
    super.dispose();
  }

  void _toggleSpeed() {
    setState(() {
      if (_playbackRate == 1.0) {
        _playbackRate = 1.5;
      } else if (_playbackRate == 1.5) {
        _playbackRate = 2.0;
      } else {
        _playbackRate = 1.0;
      }
    });
    _player.setPlaybackRate(_playbackRate);
  }

  String _formatTotalTime() {
    final totalSec = widget.durationSeconds > 0 ? widget.durationSeconds : 1;
    if (_position > Duration.zero && _isPlaying) {
      final curSec = _position.inSeconds;
      return '${curSec}s / ${totalSec}s';
    }
    return '${totalSec}s';
  }

  @override
  Widget build(BuildContext context) {
    final total = Duration(
      seconds: widget.durationSeconds > 0 ? widget.durationSeconds : 1,
    );
    final progress = total.inMilliseconds > 0
        ? (_position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    final primaryColor = widget.isMe ? Colors.white : const Color(0xFFFF6A2A);

    return SizedBox(
      width: 235,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Play / Pause Circle
          GestureDetector(
            onTap: () async {
              if (_isPlaying) {
                await _player.pause();
              } else if (_position > Duration.zero) {
                await _player.resume();
                await _player.setPlaybackRate(_playbackRate);
              } else {
                final response = await ApiClient().getBytes(widget.url);
                if (!response.isSuccess || response.data == null) return;
                await _player.play(BytesSource(response.data!));
                await _player.setPlaybackRate(_playbackRate);
              }
            },
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: widget.isMe
                    ? Colors.white.withValues(alpha: 0.22)
                    : const Color(0xFFFF6A2A).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: primaryColor,
                size: 24,
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Waveform and Duration / Speed Row
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Waveform Bars
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragUpdate: (details) {
                    final box = context.findRenderObject() as RenderBox?;
                    if (box != null) {
                      final local = box.globalToLocal(details.globalPosition);
                      final frac = (local.dx / 150).clamp(0.0, 1.0);
                      _player.seek(
                        Duration(
                          milliseconds: (total.inMilliseconds * frac).round(),
                        ),
                      );
                    }
                  },
                  onTapUp: (details) {
                    final frac = (details.localPosition.dx / 150).clamp(
                      0.0,
                      1.0,
                    );
                    _player.seek(
                      Duration(
                        milliseconds: (total.inMilliseconds * frac).round(),
                      ),
                    );
                  },
                  child: SizedBox(
                    height: 22,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: List.generate(_waveformAmplitudes.length, (i) {
                        final barFraction =
                            (i + 1) / _waveformAmplitudes.length;
                        final isPlayed = progress >= barFraction;
                        final barHeight = 6.0 + (_waveformAmplitudes[i] * 14.0);
                        return Container(
                          width: 3.0,
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: isPlayed
                                ? primaryColor
                                : primaryColor.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: 3),

                // Info Row: Duration (total seconds) & Speed Button
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatTotalTime(),
                      style: GoogleFonts.plusJakartaSans(
                        color: primaryColor.withValues(alpha: 0.9),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    // Speed selector chip
                    GestureDetector(
                      onTap: _toggleSpeed,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: widget.isMe
                              ? Colors.white.withValues(alpha: 0.25)
                              : const Color(0xFFFF6A2A).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${_playbackRate == 1.0 ? '1' : _playbackRate.toString()}x',
                          style: GoogleFonts.plusJakartaSans(
                            color: primaryColor,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VideoMessageBubble extends StatefulWidget {
  final String url;
  const _VideoMessageBubble({required this.url});

  @override
  State<_VideoMessageBubble> createState() => _VideoMessageBubbleState();
}

class _VideoMessageBubbleState extends State<_VideoMessageBubble> {
  late final VideoPlayerController _controller;
  bool _controllerCreated = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadVideo();
  }

  Future<void> _loadVideo() async {
    try {
      final response = await ApiClient().getBytes(widget.url);
      if (!response.isSuccess || response.data == null) {
        throw Exception(response.errorMessage ?? 'Video download failed');
      }

      final directory = await getTemporaryDirectory();
      final file = File(
        '${directory.path}/chat_video_${widget.url.hashCode}.mp4',
      );
      await file.writeAsBytes(response.data!, flush: true);

      if (!mounted) return;

      _controller = VideoPlayerController.file(file);
      _controllerCreated = true;
      await _controller.initialize();

      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    if (_controllerCreated) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return const SizedBox(
        width: 230,
        height: 130,
        child: Center(child: Icon(Icons.videocam_off_outlined)),
      );
    }
    if (!_controllerCreated || !_controller.value.isInitialized) {
      return const SizedBox(
        width: 230,
        height: 150,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    final ratio = _controller.value.aspectRatio > 0
        ? _controller.value.aspectRatio
        : 16 / 9;
    return SizedBox(
      width: 240,
      child: AspectRatio(
        aspectRatio: ratio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            VideoPlayer(_controller),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => setState(() {
                  _controller.value.isPlaying
                      ? _controller.pause()
                      : _controller.play();
                }),
                child: Center(
                  child: AnimatedOpacity(
                    opacity: _controller.value.isPlaying ? 0 : 1,
                    duration: const Duration(milliseconds: 150),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
