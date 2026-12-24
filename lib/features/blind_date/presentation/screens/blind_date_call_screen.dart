import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../data/blind_date_repository.dart';
import '../../data/blind_date_socket_service.dart';
import '../../models/blind_date_models.dart';

class BlindDateCallScreen extends StatefulWidget {
  final BlindDateSession session;

  const BlindDateCallScreen({super.key, required this.session});

  @override
  State<BlindDateCallScreen> createState() => _BlindDateCallScreenState();
}

class _BlindDateCallScreenState extends State<BlindDateCallScreen> {
  final _repository = BlindDateRepository();
  final _socket = BlindDateSocketService();
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  StreamSubscription<Map<String, dynamic>>? _subscription;
  RTCPeerConnection? _peer;
  MediaStream? _localStream;

  final List<BlindDateMessage> _messages = [];
  final List<RTCIceCandidate> _pendingCandidates = [];
  final List<dynamic> _pendingSignals = [];
  bool _peerReady = false;

  bool _muted = false;
  bool _connecting = true;
  bool _sending = false;
  bool _ending = false;
  bool _remoteDescriptionSet = false;
  Future<void>? _disposeFuture;

  String _status = 'Connecting your voice call...';
  String? _error;

  @override
  void initState() {
    super.initState();
    _subscription = _socket.listen(_handleSocketEvent);
    _initializeCall();
  }

  Future<void> _initializeCall() async {
    try {
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': false,
      });
      if (!mounted) {
        await stream.dispose();
        return;
      }
      _localStream = stream;

      final peer = await createPeerConnection({
        'iceServers': [
          {'urls': 'stun:stun.l.google.com:19302'},
          {'urls': 'stun:stun1.l.google.com:19302'},
        ],
      });
      if (!mounted) {
        await peer.close();
        await peer.dispose();
        return;
      }
      _peer = peer;

      for (final track in stream.getAudioTracks()) {
        await peer.addTrack(track, stream);
      }

      _peer!.onIceCandidate = (candidate) {
        if (candidate.candidate == null) return;
        _socket.sendSignal(
          sessionId: widget.session.id,
          signal: {
            'type': 'ice-candidate',
            'candidate': candidate.candidate,
            'sdpMid': candidate.sdpMid,
            'sdpMLineIndex': candidate.sdpMLineIndex,
          },
        );
      };

      _peer!.onConnectionState = (state) {
        if (!mounted) return;
        setState(() {
          if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
            _connecting = false;
            _status = 'Connected';
          } else if (state ==
              RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
            _status = 'Connection failed. Check your network.';
          } else if (state ==
              RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
            _status = 'Reconnecting...';
          }
        });
      };

      _peer!.onTrack = (event) {
        if (!mounted) return;
        setState(() {
          _connecting = false;
          _status = 'Connected';
        });
      };

      _peerReady = true;
      if (mounted) {
        setState(() {
          _status = 'Waiting for voice connection...';
          _connecting = true;
        });
      }
      final queuedSignals = List<dynamic>.from(_pendingSignals);
      _pendingSignals.clear();
      for (final signal in queuedSignals) {
        await _handleSignal(signal);
      }

      if (_shouldInitiateOffer()) {
        final offer = await _peer!.createOffer();
        await _peer!.setLocalDescription(offer);
        _socket.sendSignal(
          sessionId: widget.session.id,
          signal: {'type': 'offer', 'sdp': offer.sdp},
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _error = 'Unable to start voice call. Check microphone permission.';
        _status = 'Call setup failed.';
      });
    }
  }

  // Both users calculate the same result from the shared session ID.
  bool _shouldInitiateOffer() => widget.session.isInitiator;

  Future<void> _handleSocketEvent(Map<String, dynamic> event) async {
    if (!mounted) return;

    final data = event['data'];
    if (data is! Map) return;

    final payload = Map<String, dynamic>.from(data);
    if (payload['sessionId']?.toString() != widget.session.id) return;

    switch (event['event']) {
      case 'blind-date:signal':
        if (!_peerReady) {
          _pendingSignals.add(payload['signal']);
        } else {
          await _handleSignal(payload['signal']);
        }
        break;
      case 'blind-date:message':
        final content = payload['content']?.toString() ?? '';
        if (content.isNotEmpty) {
          setState(() {
            _messages.add(
              BlindDateMessage(
                id:
                    payload['id']?.toString() ??
                    DateTime.now().microsecondsSinceEpoch.toString(),
                content: content,
                isMine: false,
                createdAt: DateTime.tryParse(
                  payload['createdAt']?.toString() ?? '',
                ),
              ),
            );
          });
          _scrollToBottom();
        }
        break;
      case 'blind-date:ended':
        if (mounted && !_ending) {
          Navigator.of(context).pop();
        }
        break;
    }
  }

  Future<void> _handleSignal(dynamic rawSignal) async {
    if (_peer == null || rawSignal is! Map) return;

    final signal = Map<String, dynamic>.from(rawSignal);
    final type = signal['type']?.toString();

    try {
      if (type == 'offer') {
        final description = RTCSessionDescription(
          signal['sdp']?.toString(),
          'offer',
        );
        await _peer!.setRemoteDescription(description);
        _remoteDescriptionSet = true;
        await _flushCandidates();

        final answer = await _peer!.createAnswer();
        await _peer!.setLocalDescription(answer);

        _socket.sendSignal(
          sessionId: widget.session.id,
          signal: {'type': 'answer', 'sdp': answer.sdp},
        );
      } else if (type == 'answer') {
        await _peer!.setRemoteDescription(
          RTCSessionDescription(signal['sdp']?.toString(), 'answer'),
        );
        _remoteDescriptionSet = true;
        await _flushCandidates();
      } else if (type == 'ice-candidate') {
        final candidate = RTCIceCandidate(
          signal['candidate']?.toString(),
          signal['sdpMid']?.toString(),
          signal['sdpMLineIndex'] is num
              ? (signal['sdpMLineIndex'] as num).toInt()
              : null,
        );

        if (_remoteDescriptionSet) {
          await _peer!.addCandidate(candidate);
        } else {
          _pendingCandidates.add(candidate);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Voice connection negotiation failed.');
      }
    }
  }

  Future<void> _flushCandidates() async {
    for (final candidate in _pendingCandidates) {
      await _peer?.addCandidate(candidate);
    }
    _pendingCandidates.clear();
  }

  Future<void> _toggleMute() async {
    _muted = !_muted;
    for (final track
        in _localStream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = !_muted;
    }
    if (mounted) setState(() {});
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();
    if (content.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      await _repository.sendMessage(widget.session.id, content);
      if (!mounted) return;

      setState(() {
        _messages.add(
          BlindDateMessage(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            content: content,
            isMine: true,
            createdAt: DateTime.now(),
          ),
        );
        _messageController.clear();
      });
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Message could not be sent.');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _reportPartner() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Report user'),
        children: [
          for (final reason in [
            'Harassment or bullying',
            'Inappropriate behavior',
            'Spam or scam',
            'Other',
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, reason),
              child: Text(reason),
            ),
        ],
      ),
    );

    if (reason == null || !mounted) return;

    try {
      await _repository.reportPartner(
        widget.session.partner.userId,
        reason,
        null,
      );
      await _closeAfterSafetyAction();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to submit report. Please try again.');
      }
    }
  }

  Future<void> _blockPartner() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Block this user?'),
        content: const Text(
          'You will no longer be able to interact with this user.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Block'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _repository.blockPartner(widget.session.partner.userId);
      await _closeAfterSafetyAction();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to block this user. Please try again.');
      }
    }
  }

  Future<void> _closeAfterSafetyAction() async {
    if (_ending) return;
    setState(() => _ending = true);

    try {
      await _repository.endSession(widget.session.id);
    } catch (_) {
      // Release local call resources even if the session already ended.
    }

    await _disposeCall();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _endCall() async {
    if (_ending) return;
    setState(() => _ending = true);

    try {
      await _repository.endSession(widget.session.id);
    } catch (_) {
      // Local resources must still be released.
    }

    await _disposeCall();

    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _disposeCall() {
    return _disposeFuture ??= _performDispose();
  }

  Future<void> _performDispose() async {
    await _subscription?.cancel();
    _subscription = null;

    _peerReady = false;
    _pendingSignals.clear();
    _pendingCandidates.clear();

    final peer = _peer;
    _peer = null;
    try {
      await peer?.close();
      await peer?.dispose();
    } catch (_) {}

    final stream = _localStream;
    _localStream = null;
    try {
      await stream?.dispose();
    } catch (_) {}
  }

  @override
  void dispose() {
    unawaited(_disposeCall());
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFFFFFFFF);
    const panel = Color(0xFFFFF7F2);
    const purple = Color(0xFFFF6A2A);
    const pink = Color(0xFFFFA06F);

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        foregroundColor: Color(0xFF241B17),
        elevation: 0,
        title: const Text('Blind Date Call'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'report') {
                _reportPartner();
              } else if (value == 'block') {
                _blockPartner();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'report', child: Text('Report user')),
              PopupMenuItem(value: 'block', child: Text('Block user')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              flex: 5,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 62,
                      backgroundColor: purple.withValues(alpha: 0.2),
                      backgroundImage:
                          widget.session.partner.photoUrl?.isNotEmpty == true
                          ? NetworkImage(widget.session.partner.photoUrl!)
                          : null,
                      child: widget.session.partner.photoUrl?.isNotEmpty == true
                          ? null
                          : const Icon(
                              Icons.person,
                              color: Color(0xFF241B17),
                              size: 58,
                            ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      widget.session.partner.displayName,
                      style: const TextStyle(
                        color: Color(0xFF241B17),
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _status,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFF62534C)),
                    ),
                    if (_connecting) ...[
                      const SizedBox(height: 18),
                      const CircularProgressIndicator(color: purple),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _CallButton(
                          icon: _muted ? Icons.mic_off : Icons.mic,
                          label: _muted ? 'Unmute' : 'Mute',
                          color: purple,
                          onTap: _toggleMute,
                        ),
                        const SizedBox(width: 34),
                        _CallButton(
                          icon: Icons.call_end,
                          label: 'End call',
                          color: Colors.redAccent,
                          onTap: _endCall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 4,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                decoration: const BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                  children: [
                    const Text(
                      'Live chat',
                      style: TextStyle(
                        color: Color(0xFF241B17),
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: _messages.isEmpty
                          ? const Center(
                              child: Text(
                                'Say hello while you talk.',
                                style: TextStyle(color: Color(0xFF887970)),
                              ),
                            )
                          : ListView.builder(
                              controller: _scrollController,
                              itemCount: _messages.length,
                              itemBuilder: (context, index) {
                                final message = _messages[index];
                                return Align(
                                  alignment: message.isMine
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    constraints: const BoxConstraints(
                                      maxWidth: 280,
                                    ),
                                    decoration: BoxDecoration(
                                      color: message.isMine
                                          ? purple
                                          : const Color(0xFFFFE8DC),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Text(
                                      message.content,
                                      style: const TextStyle(
                                        color: Color(0xFF241B17),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _messageController,
                            style: const TextStyle(color: Color(0xFF241B17)),
                            minLines: 1,
                            maxLines: 3,
                            decoration: InputDecoration(
                              hintText: 'Type a message...',
                              hintStyle: const TextStyle(
                                color: Color(0xFF887970),
                              ),
                              filled: true,
                              fillColor: background,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            onSubmitted: (_) => _sendMessage(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: _sending ? null : _sendMessage,
                          icon: const Icon(Icons.send_rounded, color: pink),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CallButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _CallButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 62,
              height: 62,
              child: Icon(icon, color: Colors.white, size: 28),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(color: Color(0xFF62534C))),
      ],
    );
  }
}
