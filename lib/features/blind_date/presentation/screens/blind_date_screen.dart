import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/blind_date_repository.dart';
import '../../data/blind_date_socket_service.dart';
import '../../models/blind_date_models.dart';
import 'blind_date_call_screen.dart';

class BlindDateScreen extends StatefulWidget {
  final bool isEmbedded;
  const BlindDateScreen({super.key, this.isEmbedded = false});

  @override
  State<BlindDateScreen> createState() => _BlindDateScreenState();
}

class _BlindDateScreenState extends State<BlindDateScreen> {
  final BlindDateRepository _repository = BlindDateRepository();
  final BlindDateSocketService _socket = BlindDateSocketService();

  StreamSubscription<Map<String, dynamic>>? _subscription;
  Timer? _recoveryTimer;
  Timer? _queueCountTimer;
  List<BlindDateInvitation> _invitations = [];
  BlindDateSession? _session;
  int _queueCount = 0;
  bool _refreshingSession = false;

  bool _loading = true;
  bool _searching = false;
  bool _busy = false;
  bool _callScreenOpen = false;
  String? _error;
  String _status = 'Find someone new to talk to.';

  @override
  void initState() {
    super.initState();
    _subscription = _socket.listen(_handleSocketEvent);
    _load();

    // Recover missed socket events so both devices discover the same session.
    _recoveryTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted || _refreshingSession) return;
      if (_searching || _session?.status == 'ringing') {
        _load();
      }
    });

    _queueCountTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) _refreshQueueCount();
    });
    _refreshQueueCount();
  }

  @override
  void dispose() {
    _recoveryTimer?.cancel();
    _queueCountTimer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _refreshQueueCount() async {
    try {
      final count = await _repository.getQueueCount();
      if (mounted && count != _queueCount) {
        setState(() => _queueCount = count);
      }
    } catch (_) {
      // Queue count is supplementary; it must not interrupt matchmaking.
    }
  }

  Future<void> _load() async {
    if (_refreshingSession) return;
    _refreshingSession = true;

    try {
      final results = await Future.wait([
        _repository.getActiveSession(),
        _repository.getIncomingInvitations(),
      ]);

      if (!mounted) return;

      final session = results[0] as BlindDateSession?;
      final invitations = results[1] as List<BlindDateInvitation>;

      setState(() {
        _session = session;
        _invitations = invitations;
        _searching = session == null && _searching;
        _loading = false;
        _error = null;
        if (session != null) {
          _status = session.status == 'active'
              ? 'Your call is active.'
              : 'Waiting for the other person to accept.';
        }
      });

      if (session?.status == 'active') _openCallScreen(session!);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      _refreshingSession = false;
    }
  }

  void _handleSocketEvent(Map<String, dynamic> event) {
    if (!mounted) return;

    final name = event['event']?.toString() ?? '';

    switch (name) {
      case 'blind-date:accepted':
      case 'blind-date:matched':
      case 'blind-date:invitation-accepted':
      case 'blind-date:partner-accepted':
      case 'blind-date:acceptance-updated':
        _load();
        break;
      case 'blind-date:invitation':
        _load();
        break;
      case 'blind-date:ended':
        setState(() {
          _session = null;
          _searching = false;
          _status = 'The call has ended.';
        });
        break;
      case 'blind-date:invitation-cancelled':
      case 'blind-date:invitation-rejected':
        _load();
        break;
    }
  }

  void _openCallScreen(BlindDateSession session) {
    if (!mounted || _callScreenOpen || session.status != 'active') return;

    _callScreenOpen = true;

    Navigator.of(context)
        .push<void>(
          MaterialPageRoute<void>(
            builder: (_) => BlindDateCallScreen(session: session),
          ),
        )
        .then((_) {
          _callScreenOpen = false;
          if (mounted) _load();
        });
  }

  Future<void> _startMatching() async {
    if (_busy || _searching) return;

    setState(() {
      _busy = true;
      _error = null;
      _status = 'Looking for someone available...';
    });

    try {
      final session = await _repository.joinQueue();
      if (!mounted) return;

      setState(() {
        _session = session;
        _searching = session == null;
        _status = session == null
            ? 'Searching for an available person...'
            : 'Match found. Waiting for both people to accept.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _status = 'Unable to start matchmaking.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stopMatching() async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      await _repository.leaveQueue();
      if (!mounted) return;
      setState(() {
        _searching = false;
        _status = 'Matchmaking stopped.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _respond(BlindDateInvitation invitation, String action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await _repository.respondToInvitation(invitation.invitationId, action);

      // Accepting an invitation creates an already-active shared session.
      // Do not call the separate ringing-session accept endpoint again.
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _acceptSession() async {
    final session = _session;
    if (session == null || _busy) return;

    setState(() => _busy = true);
    try {
      await _repository.acceptSession(session.id);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _endSession() async {
    final session = _session;
    if (session == null || _busy) return;

    setState(() => _busy = true);
    try {
      await _repository.endSession(session.id);
      if (!mounted) return;
      setState(() {
        _session = null;
        _status = 'Call ended.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFFFFFFFF);
    const panel = Color(0xFFFFF7F2);
    const purple = Color(0xFFFF6A2A);
    const pink = Color(0xFFFFA06F);

    return Scaffold(
      backgroundColor: background,
      appBar: widget.isEmbedded
          ? null
          : AppBar(
              backgroundColor: background,
              foregroundColor: Color(0xFF241B17),
              elevation: 0,
              title: const Text(
                'Blind Date',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: purple))
          : RefreshIndicator(
              color: purple,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFFF1E8), Color(0xFFFFF7F2)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(color: purple.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: purple.withValues(alpha: 0.18),
                          ),
                          child: const Icon(
                            Icons.graphic_eq_rounded,
                            color: Color(0xFF241B17),
                            size: 38,
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'A voice can start a connection.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF241B17),
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Text(
                          _status,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF62534C),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$_queueCount people in Random Match',
                          style: const TextStyle(
                            color: Color(0xFF81766F),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 22),
                        if (_session == null)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : (_searching
                                        ? _stopMatching
                                        : _startMatching),
                              icon: Icon(
                                _searching
                                    ? Icons.close_rounded
                                    : Icons.shuffle_rounded,
                              ),
                              label: Text(
                                _searching ? 'Stop searching' : 'Random Match',
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: pink,
                                foregroundColor: Color(0xFF241B17),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          )
                        else ...[
                          if (_session!.status != 'active')
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _busy ? null : _acceptSession,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: purple,
                                  foregroundColor: Color(0xFF241B17),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 15,
                                  ),
                                ),
                                child: const Text('Accept voice call'),
                              ),
                            ),
                          const SizedBox(height: 10),
                          TextButton(
                            onPressed: _busy ? null : _endSession,
                            child: const Text(
                              'End session',
                              style: TextStyle(color: Colors.redAccent),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  ],
                  const SizedBox(height: 26),
                  const Text(
                    'Incoming invitations',
                    style: TextStyle(
                      color: Color(0xFF241B17),
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_invitations.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: panel,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        'No pending invitations.',
                        style: TextStyle(color: Color(0xFF62534C)),
                      ),
                    )
                  else
                    ..._invitations.map(
                      (invitation) => _InvitationTile(
                        invitation: invitation,
                        busy: _busy,
                        onAccept: () => _respond(invitation, 'accept'),
                        onReject: () => _respond(invitation, 'reject'),
                      ),
                    ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: panel,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.shield_outlined, color: purple),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Calls are available only to eligible adults. '
                            'You can end a call whenever you choose. '
                            'Be respectful and report inappropriate behaviour.',
                            style: TextStyle(
                              color: Color(0xFF62534C),
                              height: 1.45,
                            ),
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
}

class _InvitationTile extends StatelessWidget {
  final BlindDateInvitation invitation;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  const _InvitationTile({
    required this.invitation,
    required this.busy,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final name = invitation.sender.displayName;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7F2),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 25,
            backgroundColor: const Color(0xFFFFE4D5),
            backgroundImage: invitation.sender.photoUrl?.isNotEmpty == true
                ? NetworkImage(invitation.sender.photoUrl!)
                : null,
            child: invitation.sender.photoUrl?.isNotEmpty == true
                ? null
                : const Icon(Icons.person, color: Color(0xFF241B17)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF241B17),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            onPressed: busy ? null : onReject,
            icon: const Icon(Icons.close, color: Colors.redAccent),
          ),
          IconButton(
            onPressed: busy ? null : onAccept,
            icon: const Icon(Icons.check_circle, color: Color(0xFFFF6A2A)),
          ),
        ],
      ),
    );
  }
}
