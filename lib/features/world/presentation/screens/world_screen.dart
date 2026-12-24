import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/navigation/app_route_names.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/services/world_unread_service.dart';

import '../../data/world_repository.dart';
import '../../../blind_date/data/blind_date_repository.dart';
import '../../data/world_socket_service.dart';
import '../../models/world_message.dart';
import '../../../profile/models/user_profile.dart';
import '../../../profile/presentation/screens/user_profile_detail_screen.dart';

class WorldScreen extends StatefulWidget {
  final bool isEmbedded;
  const WorldScreen({super.key, this.isEmbedded = false});

  @override
  State<WorldScreen> createState() => _WorldScreenState();
}

class _WorldScreenState extends State<WorldScreen> {
  final WorldRepository _repository = WorldRepository();
  final WorldSocketService _socket = WorldSocketService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<WorldMessage> _messages = [];
  final Set<String> _requestedProfileIds = <String>{};
  final Map<String, String> _profileRequestIds = <String, String>{};
  final Map<String, String> _outgoingBlindDateInvitationIds =
      <String, String>{};
  WorldMessage? _replyingTo;

  bool _loading = true;
  bool _initializing = false;
  bool _connected = false;
  int _incomingRequestCount = 0;
  int _onlineCount = 0;
  bool _sending = false;
  String? _error;
  DateTime? _lastSentAt;
  bool _worldNotificationsEnabled = true;
  String? _worldNotificationsMutedUntil;
  bool _worldNotificationsMutedForever = false;

  bool get _worldNotificationsEffectivelyEnabled {
    if (!_worldNotificationsEnabled || _worldNotificationsMutedForever) {
      return false;
    }
    final mutedUntil = _worldNotificationsMutedUntil;
    if (mutedUntil == null) return true;
    final date = DateTime.tryParse(mutedUntil);
    return date == null || !date.isAfter(DateTime.now());
  }

  static const Color _orange = Color(0xFFFF6A2A);

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    if (_initializing) return;

    _initializing = true;
    if (mounted) {
      setState(() {
        _loading = true;
        _connected = false;
        _error = null;
      });
    }

    try {
      await _repository.joinWorld();
      final messages = await _repository.fetchMessages();

      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(messages.take(150));
        _loading = messages.isNotEmpty;
      });

      await WorldUnreadService.instance.markSeenMessages(
        messages.take(150).toList(),
      );

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        if (_scrollController.hasClients) {
          _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
        }

        if (mounted) {
          setState(() => _loading = false);
        }
      });

      await _refreshIncomingRequestCount();
      await _refreshOutgoingBlindDateInvitations();

      await _showWorldGuideIfNeeded();

      _socket.connect(
        onConnected: () {
          if (mounted) {
            setState(() {
              _connected = true;
              _error = null;
            });
          }
        },
        onDisconnected: () {
          if (mounted) {
            setState(() => _connected = false);
          }
        },
        onMessage: _handleIncomingMessage,
        onMessageUnsent: _handleMessageUnsent,
        onMessageUpdated: _handleUpdatedMessage,
        onOnlineCount: (count) {
          if (mounted) setState(() => _onlineCount = count);
        },
        onProfileRequestReceived: _refreshIncomingRequestCount,
        onProfileRequestAccepted: (data) async {
          if (!mounted) return;
          final requestId = data is Map
              ? data['requestId']?.toString() ?? ''
              : '';
          final anonymousId = _profileRequestIds.remove(requestId);
          if (anonymousId != null && anonymousId.isNotEmpty) {
            await _openConsentedProfile(anonymousId);
          } else {
            _showMessage('A World profile request was accepted.');
          }
        },
        onWarning: _handleWorldWarning,
        onError: (message) {
          if (mounted) {
            setState(() {
              _connected = false;
              _error = message;
            });
          }
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _connected = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      _initializing = false;
    }
  }

  Future<void> _showWorldGuideIfNeeded() async {
    final prefs = await SharedPreferences.getInstance();
    const key = 'world_welcome_guide_seen';

    if (prefs.getBool(key) == true || !mounted) return;

    await prefs.setBool(key, true);
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0E9),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.public_rounded,
                  color: Color(0xFFFF6A2A),
                  size: 28,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Welcome to Lovy World',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF242424),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Connect with people around the world while keeping your identity private.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: Colors.black54,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              _guideItem(
                Icons.visibility_off_rounded,
                'Anonymous by default',
                'Your name and photo appear with a profile request. Your full profile stays private until acceptance.',
              ),
              _guideItem(
                Icons.tag_rounded,
                'Your World ID',
                'Use your anonymous ID to be recognized.',
              ),
              _guideItem(
                Icons.handshake_outlined,
                'Mutual consent',
                'Accept a profile request to reveal full profile details.',
              ),
              _guideItem(
                Icons.shield_outlined,
                'Stay safe',
                'Block or report members when needed. Keep personal details private.',
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6A2A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    "Got it, let's explore",
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _guideItem(IconData icon, String title, String description) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _orange, size: 21),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: Colors.black54,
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

  void _handleWorldWarning(dynamic data) {
    if (!mounted || data is! Map) return;
    final message = data['message']?.toString().trim() ?? '';
    final reason = data['reason']?.toString().trim() ?? '';
    _showMessage(
      [
        'Official World Warning',
        if (message.isNotEmpty) message,
        if (reason.isNotEmpty) 'Reason: $reason',
      ].join('\n'),
    );
  }

  void _handleIncomingMessage(dynamic data) {
    if (data is! Map) return;

    try {
      final message = WorldMessage.fromJson(Map<String, dynamic>.from(data));

      if (!mounted || message.id.isEmpty) return;

      setState(() {
        if (_messages.any((item) => item.id == message.id)) return;
        _messages.add(message);
        if (_messages.length > 150) _messages.removeAt(0);
      });

      unawaited(WorldUnreadService.instance.markSeenMessage(message));

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (_) {
      debugPrint('WORLD MESSAGE PARSE ERROR');
    }
  }

  void _handleMessageUnsent(String id) {
    if (!mounted) return;
    setState(() {
      final index = _messages.indexWhere((item) => item.id == id);
      if (index == -1) return;
      _messages[index] = _messages[index].copyWith(
        content: 'Message unsent',
        isUnsent: true,
        reactions: const [],
        clearReplyTo: true,
      );
    });
  }

  void _handleUpdatedMessage(dynamic data) {
    if (data is! Map || !mounted) return;

    try {
      final id = data['id']?.toString() ?? '';
      final rawReactions = data['reactions'];
      if (id.isEmpty || rawReactions is! List) return;

      final reactions = rawReactions
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      final index = _messages.indexWhere((message) => message.id == id);
      if (index == -1) return;

      setState(() {
        _messages[index] = _messages[index].copyWith(reactions: reactions);
      });
    } catch (error) {
      debugPrint('WORLD MESSAGE UPDATE ERROR: $error');
    }
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();

    if (content.isEmpty || _sending) return;

    if (!_connected) {
      _showMessage('Connecting to World. Please wait.');
      return;
    }

    final now = DateTime.now();
    if (_lastSentAt != null &&
        now.difference(_lastSentAt!) < const Duration(seconds: 1)) {
      _showMessage('Please wait before sending another message.');
      return;
    }

    setState(() => _sending = true);

    try {
      _socket.sendMessage(content, replyToMessageId: _replyingTo?.id);
      _lastSentAt = now;
      _messageController.clear();
      _replyingTo = null;
    } catch (e) {
      _showMessage('Message could not be sent. Please try again.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _requestProfile(String anonymousId) async {
    if (anonymousId.isEmpty || _requestedProfileIds.contains(anonymousId)) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'Request profile?',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            fontSize: 19,
          ),
        ),
        content: Text(
          'Send a request to view this member\'s profile? Their profile stays private until they accept.',
          style: GoogleFonts.plusJakartaSans(
            color: Colors.grey.shade700,
            height: 1.5,
            fontSize: 13,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.grey.shade700,
                    side: BorderSide(color: Colors.grey.shade300),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _orange,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Send request',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final result = await _repository.requestProfile(anonymousId);
      if (!mounted) return;

      final status = result['status']?.toString() ?? 'pending';

      if (status == 'accepted') {
        await _openConsentedProfile(anonymousId);
      } else if (status == 'received') {
        _showMessage(
          'This member has already sent you a profile request. Check Incoming requests.',
        );
      } else {
        final requestId = result['requestId']?.toString();
        if (requestId != null && requestId.isNotEmpty) {
          _profileRequestIds[requestId] = anonymousId;
        }
        setState(() => _requestedProfileIds.add(anonymousId));
        _showProfileRequestSentDialog();
      }
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _refreshOutgoingBlindDateInvitations() async {
    try {
      final invitations = await BlindDateRepository().getOutgoingInvitations();
      if (!mounted) return;

      final updated = <String, String>{};
      for (final invitation in invitations) {
        final recipient = invitation['recipient'];
        if (recipient is! Map) continue;

        final userId = recipient['userId']?.toString() ?? '';
        final invitationId = invitation['invitationId']?.toString() ?? '';
        if (userId.isNotEmpty && invitationId.isNotEmpty) {
          updated[userId] = invitationId;
        }
      }

      setState(() {
        _outgoingBlindDateInvitationIds
          ..clear()
          ..addAll(updated);
      });
    } catch (e) {
      debugPrint('Unable to refresh outgoing Blind Date invitations: $e');
    }
  }

  Future<void> _cancelBlindDateInvitation(
    WorldMessage message,
    String invitationId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel invitation?'),
        content: Text(
          'Cancel your Blind Date invitation to ${message.displayName.isEmpty ? 'this member' : message.displayName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep invitation'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancel invitation'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await BlindDateRepository().cancelInvitation(invitationId);
      if (!mounted) return;

      setState(() {
        _outgoingBlindDateInvitationIds.remove(message.senderId.trim());
      });
      _showMessage('Blind Date invitation cancelled.');
    } catch (e) {
      if (!mounted) return;
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _inviteToBlindDate(WorldMessage message) async {
    final receiverId = message.senderId.trim();
    if (receiverId.isEmpty || message.isMine || message.isSystem) {
      _showMessage('This member cannot be invited right now.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Invite to Blind Date?'),
        content: Text(
          'Send a voice-call invitation to ${message.displayName.isEmpty ? 'this member' : message.displayName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Send invite'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final invitationId = await BlindDateRepository().inviteMember(receiverId);
      if (!mounted) return;

      setState(
        () => _outgoingBlindDateInvitationIds[receiverId] = invitationId,
      );
      _showMessage('Blind Date invitation sent.');
    } catch (e) {
      if (!mounted) return;
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _openMessageProfile(WorldMessage message) async {
    if (message.isUnsent || message.isMine) return;

    if (message.isConsented) {
      await _openConsentedProfile(message.anonymousId);
    } else {
      await _requestProfile(message.anonymousId);
    }
  }

  Future<void> _openConsentedProfile(String anonymousId) async {
    try {
      final profileJson = await _repository.fetchConsentedProfile(anonymousId);
      if (!mounted) return;

      final profile = UserProfile.fromJson(profileJson);
      await UserProfileDetailScreen.show(context, profile);
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _reportMember(String anonymousId) async {
    const reasons = [
      'Spam',
      'Harassment',
      'Inappropriate content',
      'Impersonation',
      'Other',
    ];

    String selectedReason = reasons.first;
    final detailsController = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Report member'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedReason,
                items: reasons
                    .map(
                      (reason) =>
                          DropdownMenuItem(value: reason, child: Text(reason)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => selectedReason = value);
                  }
                },
                decoration: const InputDecoration(labelText: 'Reason'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: detailsController,
                maxLength: 2000,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Additional details (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _orange,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Submit report'),
            ),
          ],
        ),
      ),
    );

    final details = detailsController.text.trim();
    detailsController.dispose();

    if (submitted != true) return;

    try {
      await _repository.reportMember(
        anonymousId,
        selectedReason,
        details: details.isEmpty ? null : details,
      );
      _showMessage('Report submitted.');
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _refreshIncomingRequestCount() async {
    try {
      final requests = await _repository.fetchIncomingRequests();
      if (mounted) {
        setState(() => _incomingRequestCount = requests.length);
      }
    } catch (_) {}
  }

  Future<void> _openWorldNotificationSettings() async {
    bool enabled = true;
    String? mutedUntil;
    bool mutedForever = false;
    bool loading = true;
    bool saving = false;
    String? error;

    try {
      final settings = await _repository.fetchNotificationSettings();
      enabled = settings['enabled'] != false;
      mutedUntil = settings['mutedUntil']?.toString();
      mutedForever = settings['mutedForever'] == true;
      loading = false;
    } catch (e) {
      loading = false;
      error = e.toString().replaceFirst('Exception: ', '');
    }

    if (!mounted) return;
    setState(() {
      _worldNotificationsEnabled = enabled;
      _worldNotificationsMutedUntil = mutedUntil;
      _worldNotificationsMutedForever = mutedForever;
    });

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          Future<void> save({bool? nextEnabled, String? duration}) async {
            setSheetState(() {
              saving = true;
              error = null;
            });
            try {
              final result = await _repository.updateNotificationSettings(
                enabled: nextEnabled,
                muteDuration: duration,
              );
              setSheetState(() {
                enabled = result['enabled'] != false;
                mutedUntil = result['mutedUntil']?.toString();
                mutedForever = result['mutedForever'] == true;
                saving = false;
              });
              if (mounted) {
                setState(() {
                  _worldNotificationsEnabled = enabled;
                  _worldNotificationsMutedUntil = mutedUntil;
                  _worldNotificationsMutedForever = mutedForever;
                });
              }
            } catch (e) {
              setSheetState(() {
                saving = false;
                error = e.toString().replaceFirst('Exception: ', '');
              });
            }
          }

          String muteStatus() {
            if (mutedForever) return 'Muted forever';
            if (mutedUntil != null) {
              final date = DateTime.tryParse(mutedUntil!)?.toLocal();
              if (date != null && date.isAfter(DateTime.now())) {
                return 'Muted until ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
              }
            }
            return 'Notifications are not muted';
          }

          bool notificationsActive() {
            if (!enabled || mutedForever) return false;
            if (mutedUntil == null) return true;
            final date = DateTime.tryParse(mutedUntil!);
            return date == null || !date.isAfter(DateTime.now());
          }

          return SafeArea(
            child: Material(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: loading
                    ? const SizedBox(
                        height: 150,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.notifications_active_rounded,
                                color: _orange,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'World Notifications',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Spacer(),
                              if (saving)
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Manage World alerts without leaving or disconnecting the chat.',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            activeTrackColor: _orange,
                            title: const Text(
                              'World notifications',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              notificationsActive() ? 'Enabled' : 'Disabled',
                            ),
                            value: notificationsActive(),
                            onChanged: saving
                                ? null
                                : (value) => save(
                                    nextEnabled: value,
                                    duration: value ? 'none' : null,
                                  ),
                          ),
                          const Divider(),
                          Text(
                            muteStatus(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final option in [
                                ('5 minutes', '5m'),
                                ('10 minutes', '10m'),
                                ('1 hour', '1h'),
                                ('Forever', 'forever'),
                              ])
                                OutlinedButton(
                                  onPressed: saving || !notificationsActive()
                                      ? null
                                      : () => save(duration: option.$2),
                                  child: Text(option.$1),
                                ),
                              OutlinedButton(
                                onPressed: saving
                                    ? null
                                    : () => save(
                                        nextEnabled: true,
                                        duration: 'none',
                                      ),
                                child: const Text('Unmute'),
                              ),
                            ],
                          ),
                          if (!notificationsActive())
                            const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text(
                                'Turn notifications on to use timed mute.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          if (error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                error!,
                                style: const TextStyle(color: Colors.red),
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

  Future<void> _openSharedProfiles() async {
    try {
      final shared = await _repository.fetchSharedProfiles();
      if (!mounted) return;

      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.68,
            child: Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.people_alt_rounded,
                        color: _orange,
                        size: 25,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Shared profiles',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Text(
                    'These are people who have mutually agreed to share their profiles with you.',
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.grey.shade600,
                      fontSize: 12,
                    ),
                  ),
                ),
                Expanded(
                  child: shared.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFFF0E8),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.people_outline_rounded,
                                    color: _orange,
                                    size: 34,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No shared profiles yet',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  'When someone accepts your profile request, their shared profile will appear here.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.plusJakartaSans(
                                    color: Colors.grey.shade600,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
                          itemCount: shared.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = shared[index];
                            final profile = item['profile'] is Map
                                ? Map<String, dynamic>.from(
                                    item['profile'] as Map,
                                  )
                                : <String, dynamic>{};
                            final anonymousId =
                                item['anonymousId']?.toString() ?? '';
                            final displayName =
                                profile['displayName']?.toString() ??
                                profile['name']?.toString() ??
                                'World member';

                            return Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF7F2),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _orange.withValues(alpha: 0.13),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const CircleAvatar(
                                    backgroundColor: Color(0xFFFFE9DE),
                                    child: Icon(
                                      Icons.person_rounded,
                                      color: _orange,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          anonymousId,
                                          style: GoogleFonts.plusJakartaSans(
                                            color: _orange,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          displayName,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: anonymousId.isEmpty
                                        ? null
                                        : () {
                                            Navigator.pop(sheetContext);
                                            _openConsentedProfile(anonymousId);
                                          },
                                    child: const Text('View profile'),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _openRequests() async {
    try {
      final results = await Future.wait([
        _repository.fetchIncomingRequests(),
        _repository.fetchOutgoingRequests(),
      ]);

      if (!mounted) return;

      final incoming = results[0];
      final outgoing = results[1];

      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (sheetContext) {
          int selectedTab = 0;

          return StatefulBuilder(
            builder: (context, setSheetState) {
              Widget emptyState(String title, String subtitle) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.person_search_rounded,
                          size: 42,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          title,
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              Widget incomingList() {
                if (incoming.isEmpty) {
                  return emptyState(
                    'No incoming requests',
                    'Profile requests from other World members will appear here.',
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: incoming.length,
                  itemBuilder: (context, index) {
                    final request = incoming[index];
                    final rawProfile = request['profile'];
                    final profile = rawProfile is Map
                        ? Map<String, dynamic>.from(rawProfile)
                        : <String, dynamic>{};

                    final requestId = request['requestId']?.toString() ?? '';
                    final anonymousId =
                        request['anonymousId']?.toString() ?? '';
                    final name =
                        profile['displayName']?.toString().trim().isNotEmpty ==
                            true
                        ? profile['displayName'].toString()
                        : 'World member';
                    final age = profile['age']?.toString() ?? '';
                    final city = profile['city']?.toString() ?? '';
                    final gender = profile['gender']?.toString() ?? '';

                    final rawPhotos = profile['photos'];
                    final firstPhoto = rawPhotos is List && rawPhotos.isNotEmpty
                        ? rawPhotos.first
                        : null;
                    final photoUrl = firstPhoto is Map
                        ? firstPhoto['url']?.toString()
                        : firstPhoto?.toString();

                    final details = <String>[
                      if (age.isNotEmpty) age,
                      if (gender.isNotEmpty) gender,
                      if (city.isNotEmpty) city,
                    ].join(' ');

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7F2),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFFFE5D8)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 27,
                                backgroundColor: const Color(0xFFFFE5D8),
                                backgroundImage:
                                    photoUrl != null && photoUrl.isNotEmpty
                                    ? NetworkImage(photoUrl)
                                    : null,
                                child: photoUrl == null || photoUrl.isEmpty
                                    ? const Icon(
                                        Icons.person_rounded,
                                        color: _orange,
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    if (details.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 3),
                                        child: Text(
                                          details,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.plusJakartaSans(
                                            color: Colors.grey.shade600,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    Text(
                                      'Sent you a profile request',
                                      style: GoogleFonts.plusJakartaSans(
                                        color: _orange,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: profile.isEmpty
                                  ? null
                                  : () async {
                                      Navigator.pop(sheetContext);
                                      await UserProfileDetailScreen.show(
                                        this.context,
                                        UserProfile.fromJson(profile),
                                      );
                                    },
                              icon: const Icon(
                                Icons.visibility_outlined,
                                size: 17,
                              ),
                              label: const Text('View profile'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _orange,
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: requestId.isEmpty
                                      ? null
                                      : () async {
                                          Navigator.pop(sheetContext);
                                          await _handleProfileRequest(
                                            requestId,
                                            anonymousId,
                                            'reject',
                                          );
                                        },
                                  child: const Text('Reject'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: requestId.isEmpty
                                      ? null
                                      : () async {
                                          Navigator.pop(sheetContext);
                                          await _handleProfileRequest(
                                            requestId,
                                            anonymousId,
                                            'accept',
                                          );
                                        },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _orange,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Accept'),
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

              Widget outgoingList() {
                if (outgoing.isEmpty) {
                  return emptyState(
                    'No sent requests',
                    'Profile requests you send will appear here.',
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: outgoing.length,
                  itemBuilder: (context, index) {
                    final request = outgoing[index];
                    final requestId = request['requestId']?.toString() ?? '';
                    final rawProfile = request['profile'];
                    final profile = rawProfile is Map
                        ? Map<String, dynamic>.from(rawProfile)
                        : <String, dynamic>{};
                    final displayName =
                        profile['displayName']?.toString().trim().isNotEmpty ==
                            true
                        ? profile['displayName'].toString().trim()
                        : request['displayName']?.toString() ?? 'World member';
                    final rawPhotos = profile['photos'];
                    final firstPhoto = rawPhotos is List && rawPhotos.isNotEmpty
                        ? rawPhotos.first
                        : null;
                    final photoUrl = firstPhoto is Map
                        ? firstPhoto['url']?.toString()
                        : firstPhoto?.toString();

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7F2),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 25,
                            backgroundColor: const Color(0xFFFFE5D8),
                            backgroundImage:
                                photoUrl != null && photoUrl.isNotEmpty
                                ? NetworkImage(photoUrl)
                                : null,
                            child: photoUrl == null || photoUrl.isEmpty
                                ? const Icon(
                                    Icons.person_outline_rounded,
                                    color: _orange,
                                  )
                                : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayName,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Request pending',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: Colors.grey.shade600,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: requestId.isEmpty
                                ? null
                                : () async {
                                    try {
                                      await _repository.cancelOutgoingRequest(
                                        requestId,
                                      );
                                      outgoing.removeAt(index);
                                      setSheetState(() {});
                                      if (mounted) {
                                        _showMessage('Request cancelled.');
                                      }
                                    } catch (e) {
                                      if (mounted) {
                                        _showMessage(
                                          e.toString().replaceFirst(
                                            'Exception: ',
                                            '',
                                          ),
                                        );
                                      }
                                    }
                                  },
                            child: const Text(
                              'Cancel',
                              style: TextStyle(color: _orange),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              }

              return SafeArea(
                child: SizedBox(
                  height: MediaQuery.sizeOf(sheetContext).height * 0.78,
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.person_search_rounded,
                              color: _orange,
                              size: 25,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Profile Requests',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            Expanded(
                              child: _requestTabButton(
                                label: 'Incoming (${incoming.length})',
                                selected: selectedTab == 0,
                                onTap: () =>
                                    setSheetState(() => selectedTab = 0),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _requestTabButton(
                                label: 'Outgoing (${outgoing.length})',
                                selected: selectedTab == 1,
                                onTap: () =>
                                    setSheetState(() => selectedTab = 1),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: selectedTab == 0
                            ? incomingList()
                            : outgoingList(),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Widget _requestTabButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? _orange : const Color(0xFFF5F5F5),
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            color: selected ? Colors.white : Colors.black87,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Future<void> _handleProfileRequest(
    String requestId,
    String anonymousId,
    String action,
  ) async {
    try {
      await _repository.respondToRequest(requestId, action);
      if (!mounted) return;

      if (action == 'reject') {
        _showMessage('Profile request rejected.');
        await _refreshIncomingRequestCount();
        await _refreshOutgoingBlindDateInvitations();
        return;
      }

      await _refreshIncomingRequestCount();
      await _refreshOutgoingBlindDateInvitations();
      if (anonymousId.isNotEmpty) {
        await _openConsentedProfile(anonymousId);
      } else {
        _showMessage('Profile request accepted.');
      }
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _showProfileRequestSentDialog() async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 64,
                width: 64,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF0E9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.mark_email_read_rounded,
                  color: Color(0xFFFF6A2A),
                  size: 30,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Request sent!',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF242424),
                ),
              ),
              const SizedBox(height: 9),
              Text(
                'Your profile request has been sent. Your identity stays private until the other person accepts.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  height: 1.5,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _orange,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Got it',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF292929),
      ),
    );
  }

  String _timeLabel(DateTime time) {
    final local = time.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${local.hour >= 12 ? 'PM' : 'AM'}';
  }

  @override
  void dispose() {
    _socket.disconnect();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBF8),
      appBar: widget.isEmbedded
          ? null
          : AppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              surfaceTintColor: Colors.white,
              actionsPadding: const EdgeInsets.only(right: 8),
              leading: IconButton(
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: Colors.black87,
                ),
                onPressed: () => Navigator.pop(context),
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Lovy World',
                    style: GoogleFonts.plusJakartaSans(
                      color: const Color(0xFF222222),
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _connected ? Colors.green : Colors.orange,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _connected
                            ? "Connected ($_onlineCount online)"
                            : "Connecting...",
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.grey.shade600,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                PopupMenuButton<String>(
                  tooltip: 'World menu',
                  position: PopupMenuPosition.under,
                  offset: const Offset(0, 8),
                  constraints: const BoxConstraints(minWidth: 255),
                  color: Colors.white,
                  elevation: 12,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  icon: const Icon(
                    Icons.menu_rounded,
                    color: Color(0xFF252525),
                  ),
                  onSelected: (value) {
                    if (value == 'notifications') {
                      _openWorldNotificationSettings();
                    } else if (value == 'requests') {
                      _openRequests();
                    } else if (value == 'shared') {
                      _openSharedProfiles();
                    } else if (value == 'blind_date') {
                      Navigator.pushNamed(context, AppRouteNames.blindDate);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem<String>(
                      value: 'notifications',
                      height: 72,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.notifications_active_rounded,
                          color: _orange,
                        ),
                        title: const Text('Notifications'),
                        subtitle: Text(
                          _worldNotificationsEffectivelyEnabled
                              ? 'Currently on'
                              : 'Currently off',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                        ),
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'requests',
                      height: 72,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.person_search_rounded,
                          color: _orange,
                        ),
                        title: const Text('Profile Requests'),
                        subtitle: Text(
                          _incomingRequestCount > 0
                              ? '$_incomingRequestCount pending'
                              : 'Manage requests',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                        ),
                      ),
                    ),
                    const PopupMenuItem<String>(
                      value: 'blind_date',
                      height: 72,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.call_rounded, color: _orange),
                        title: Text('Blind Date'),
                        subtitle: Text(
                          'Meet people through voice calls',
                          style: TextStyle(fontSize: 11),
                        ),
                        trailing: Icon(Icons.chevron_right_rounded, size: 20),
                      ),
                    ),
                    const PopupMenuItem<String>(
                      value: 'shared',
                      height: 68,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.people_alt_rounded, color: _orange),
                        title: Text('Shared Profiles'),
                        subtitle: Text(
                          'Mutually shared profiles',
                          style: TextStyle(fontSize: 11),
                        ),
                        trailing: Icon(Icons.chevron_right_rounded, size: 20),
                      ),
                    ),
                  ],
                ),
                if (!_connected)
                  IconButton(
                    tooltip: 'Reconnect',
                    onPressed: _initialize,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
              ],
            ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0E8),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFFFFE1D2)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.visibility_off_rounded,
                  color: _orange,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Your name and photo appear with profile requests. Your full profile stays private until accepted.',
                    style: GoogleFonts.plusJakartaSans(
                      color: const Color(0xFF75412B),
                      fontSize: 11.5,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading && _messages.isEmpty
                ? const Center(child: CircularProgressIndicator(color: _orange))
                : _error != null && _messages.isEmpty
                ? _buildError()
                : _messages.isEmpty
                ? _buildEmpty()
                : Opacity(
                    opacity: _loading ? 0 : 1,
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) =>
                          _buildMessage(_messages[index]),
                    ),
                  ),
          ),
          _buildComposer(),
        ],
      ),
    );
  }

  Future<void> _showMessageActions(WorldMessage message) async {
    if (message.isUnsent) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'React to message',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 18,
                children: ['❤️', '😂', '😍', '😮', '👏'].map((emoji) {
                  return InkWell(
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _reactToMessage(message, emoji);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: Text(emoji, style: const TextStyle(fontSize: 27)),
                    ),
                  );
                }).toList(),
              ),
              const Divider(height: 24),
              if (!message.isMine &&
                  !message.isConsented &&
                  message.requestStatus != 'pending' &&
                  message.requestStatus != 'sent' &&
                  message.requestStatus != 'received' &&
                  !_requestedProfileIds.contains(message.anonymousId))
                ListTile(
                  leading: const Icon(Icons.person_add_alt_1_rounded),
                  title: const Text('Request profile'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _requestProfile(message.anonymousId);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.reply_rounded),
                title: const Text('Reply'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() => _replyingTo = message);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Delete for me'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _deleteMessageForMe(message);
                },
              ),
              if (message.isMine)
                ListTile(
                  leading: const Icon(Icons.remove_circle_outline_rounded),
                  title: const Text('Unsend for everyone'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _confirmUnsend(message);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _reactToMessage(WorldMessage message, String emoji) async {
    if (!_connected) {
      _showMessage('World is disconnected. Please reconnect.');
      return;
    }
    try {
      _socket.reactToMessage(message.id, emoji);
    } catch (_) {
      _showMessage('Reaction could not be sent. Please try again.');
    }
  }

  Future<void> _deleteMessageForMe(WorldMessage message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete message for me?'),
        content: const Text(
          'This message will disappear from your World chat only.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _repository.deleteMessageForMe(message.id);
      if (!mounted) return;
      setState(() {
        _messages.removeWhere((item) => item.id == message.id);
        if (_replyingTo?.id == message.id) _replyingTo = null;
      });
      _showMessage('Message deleted for you.');
    } catch (e) {
      if (mounted) {
        _showMessage(e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> _confirmUnsend(WorldMessage message) async {
    if (!message.isMine || message.id.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Unsend message?'),
        content: const Text('This message will be removed for everyone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Unsend'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    if (!_connected) {
      _showMessage('World is disconnected. Please reconnect and try again.');
      return;
    }

    try {
      _socket.unsendMessage(message.id);
    } catch (_) {
      _showMessage('Message could not be unsent. Please try again.');
    }
  }

  Widget _buildMessage(WorldMessage message) {
    final hints = <String>[
      if (message.ageRange.isNotEmpty) message.ageRange,
      if (message.gender != null && message.gender!.isNotEmpty) message.gender!,
      if (message.countryCode != null && message.countryCode!.isNotEmpty)
        message.countryCode!,
    ];

    final profile = message.isSystem
        ? null
        : (message.isConsented ? message.profile : null);
    final shortId = message.publicId.trim().isNotEmpty
        ? message.publicId.trim()
        : message.anonymousId;
    final displayName = message.isSystem
        ? 'LovyDate'
        : message.isMine
        ? 'You'
        : (message.displayName.trim().isNotEmpty
              ? message.displayName.trim()
              : (profile?['displayName']?.toString() ?? shortId));

    final photos = profile?['photos'];
    final firstPhoto = photos is List && photos.isNotEmpty
        ? photos.first
        : null;
    final photoUrl = message.isSystem
        ? null
        : message.profilePhotoUrl?.trim().isNotEmpty == true
        ? message.profilePhotoUrl!.trim()
        : (firstPhoto is Map
              ? firstPhoto['url']?.toString()
              : firstPhoto?.toString());

    final replyContent = message.replyTo?['content']?.toString() ?? '';

    Widget avatar() => Container(
      width: 34,
      height: 34,
      decoration: const BoxDecoration(
        color: Color(0xFFFFE9DE),
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: photoUrl != null && photoUrl.isNotEmpty
          ? Image.network(
              photoUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Icon(
                Icons.person_outline_rounded,
                color: _orange,
                size: 20,
              ),
            )
          : const Icon(Icons.person_outline_rounded, color: _orange, size: 20),
    );

    return GestureDetector(
      onLongPress: message.isUnsent || message.isSystem
          ? null
          : () => _showMessageActions(message),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          mainAxisAlignment: message.isMine
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!message.isMine && !message.isSystem) ...[
              GestureDetector(
                onTap: message.isUnsent
                    ? null
                    : () => _openMessageProfile(message),
                child: avatar(),
              ),
              const SizedBox(width: 9),
            ],
            Flexible(
              child: Column(
                crossAxisAlignment: message.isMine
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap:
                            message.isSystem ||
                                message.isUnsent ||
                                message.isMine
                            ? null
                            : () => _openMessageProfile(message),
                        child: Text(
                          displayName,
                          style: GoogleFonts.plusJakartaSans(
                            color: _orange,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        _timeLabel(message.createdAt),
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.grey.shade400,
                          fontSize: 10,
                        ),
                      ),
                      if (!message.isMine && !message.isSystem)
                        PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          iconSize: 17,
                          icon: Icon(
                            Icons.more_horiz,
                            color: Colors.grey.shade500,
                          ),
                          onSelected: (value) {
                            if (value == 'profile' &&
                                !message.isConsented &&
                                !_requestedProfileIds.contains(
                                  message.anonymousId,
                                ) &&
                                message.requestStatus != 'pending' &&
                                message.requestStatus != 'sent' &&
                                message.requestStatus != 'received') {
                              _requestProfile(message.anonymousId);
                            } else if (value == 'invite') {
                              _inviteToBlindDate(message);
                            } else if (value == 'cancel_invite') {
                              final invitationId =
                                  _outgoingBlindDateInvitationIds[message
                                      .senderId
                                      .trim()];
                              if (invitationId != null) {
                                _cancelBlindDateInvitation(
                                  message,
                                  invitationId,
                                );
                              }
                            } else if (value == 'report') {
                              _reportMember(message.anonymousId);
                            }
                          },
                          itemBuilder: (_) {
                            final alreadyRequested =
                                message.requestStatus == 'pending' ||
                                message.requestStatus == 'sent' ||
                                _requestedProfileIds.contains(
                                  message.anonymousId,
                                );
                            final requestReceived =
                                message.requestStatus == 'received';

                            return [
                              PopupMenuItem<String>(
                                value: 'profile',
                                enabled:
                                    !message.isConsented &&
                                    !alreadyRequested &&
                                    !requestReceived,
                                child: Text(
                                  message.isConsented
                                      ? 'Profile shared'
                                      : requestReceived
                                      ? 'Request received'
                                      : alreadyRequested
                                      ? 'Request sent'
                                      : 'Request profile',
                                ),
                              ),
                              PopupMenuItem<String>(
                                value:
                                    _outgoingBlindDateInvitationIds.containsKey(
                                      message.senderId.trim(),
                                    )
                                    ? 'cancel_invite'
                                    : 'invite',
                                enabled: message.senderId.trim().isNotEmpty,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _outgoingBlindDateInvitationIds
                                              .containsKey(
                                                message.senderId.trim(),
                                              )
                                          ? Icons.cancel_outlined
                                          : Icons.call_rounded,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      _outgoingBlindDateInvitationIds
                                              .containsKey(
                                                message.senderId.trim(),
                                              )
                                          ? 'Cancel invitation'
                                          : 'Invite to Blind Date',
                                    ),
                                  ],
                                ),
                              ),
                              const PopupMenuItem<String>(
                                value: 'report',
                                child: Text('Report member'),
                              ),
                            ];
                          },
                        ),
                    ],
                  ),
                  if (hints.isNotEmpty &&
                      !message.isUnsent &&
                      !message.isSystem)
                    Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: 4),
                      child: Text(
                        hints.join(' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.grey.shade500,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  if (replyContent.isNotEmpty &&
                      !message.isUnsent &&
                      !message.isSystem)
                    Container(
                      constraints: const BoxConstraints(maxWidth: 260),
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFE9DE),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        replyContent,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.black54,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  Container(
                    constraints: const BoxConstraints(maxWidth: 280),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: message.isSystem
                          ? const Color(0xFFFFF4D6)
                          : message.isUnsent
                          ? const Color(0xFFF5F1EE)
                          : message.isMine
                          ? const Color(0xFFFFE9DE)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(15).copyWith(
                        topRight: Radius.circular(message.isMine ? 4 : 15),
                        topLeft: Radius.circular(message.isMine ? 15 : 4),
                      ),
                      border: Border.all(
                        color: message.isSystem
                            ? const Color(0xFFE8C66A)
                            : const Color(0xFFF1EAE5),
                      ),
                    ),
                    child: Text(
                      message.isUnsent ? 'Message unsent' : message.content,
                      style: GoogleFonts.plusJakartaSans(
                        color: message.isUnsent
                            ? Colors.grey.shade500
                            : const Color(0xFF292929),
                        fontSize: 13,
                        height: 1.45,
                        fontStyle: message.isUnsent
                            ? FontStyle.italic
                            : FontStyle.normal,
                      ),
                    ),
                  ),
                  if (!message.isSystem && message.reactions.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: message.reactions.map((reaction) {
                          final emoji = reaction['emoji']?.toString() ?? '';
                          final count = reaction['count'] ?? 0;
                          if (emoji.isEmpty) return const SizedBox.shrink();
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF1E9),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFFFD5C2),
                              ),
                            ),
                            child: Text(
                              '$emoji $count',
                              style: const TextStyle(fontSize: 11),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            ),
            if (message.isMine) ...[const SizedBox(width: 9), avatar()],
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.public_rounded, color: _orange, size: 48),
            const SizedBox(height: 12),
            Text(
              'The world is waiting',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Start a conversation with everyone in the room.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                color: Colors.grey.shade600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.info_outline_rounded, color: _orange, size: 42),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(fontSize: 13),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: _initialize,
              style: ElevatedButton.styleFrom(
                backgroundColor: _orange,
                foregroundColor: Colors.white,
              ),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer() {
    return Container(
      padding: EdgeInsets.fromLTRB(
        12,
        10,
        12,
        10 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_replyingTo != null)
            Container(
              margin: const EdgeInsets.only(bottom: 9),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1E9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.reply_rounded, color: _orange, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Replying to ${_replyingTo!.isMine ? 'yourself' : _replyingTo!.anonymousId}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        color: _orange,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: () => setState(() => _replyingTo = null),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 500,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _sendMessage(),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Message the world...',
                    hintStyle: GoogleFonts.plusJakartaSans(
                      color: Colors.grey.shade500,
                      fontSize: 13,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFFFF7F2),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Material(
                color: _orange,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _sending ? null : _sendMessage,
                  child: SizedBox(
                    width: 46,
                    height: 46,
                    child: _sending
                        ? const Padding(
                            padding: EdgeInsets.all(13),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.send_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
