import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/world/data/world_repository.dart';
import '../../features/world/models/world_message.dart';

class WorldUnreadService {
  WorldUnreadService._();

  static final WorldUnreadService instance = WorldUnreadService._();

  static const String _lastSeenKey = 'world_last_seen_message_id';

  final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);
  final WorldRepository _repository = WorldRepository();

  Timer? _timer;
  bool _initialized = false;
  bool _fetching = false;
  int _readVersion = 0;

  Future<void> initialize() async {
    if (_initialized) return;

    final prefs = await SharedPreferences.getInstance();
    var lastSeenId = prefs.getString(_lastSeenKey);

    if (lastSeenId == null) {
      try {
        final messages = await _repository.fetchMessages();
        if (messages.isNotEmpty) {
          lastSeenId = messages.last.id;
          await prefs.setString(_lastSeenKey, lastSeenId);
        }
      } catch (_) {
        // Retry on the next refresh.
      }
    }

    _initialized = true;
    _timer ??= Timer.periodic(const Duration(seconds: 12), (_) => refresh());
    unawaited(refresh());
  }

  Future<void> refresh() async {
    if (_fetching) return;
    _fetching = true;
    final readVersion = _readVersion;

    try {
      final prefs = await SharedPreferences.getInstance();
      final lastSeenId = prefs.getString(_lastSeenKey);
      final messages = await _repository.fetchMessages();

      if (messages.isEmpty) {
        if (readVersion == _readVersion) unreadCount.value = 0;
        return;
      }

      if (lastSeenId == null) {
        await markSeenMessages(messages);
        return;
      }

      final markerIndex = messages.indexWhere(
        (message) => message.id == lastSeenId,
      );

      final unseenMessages = markerIndex >= 0
          ? messages.skip(markerIndex + 1)
          : messages;

      final incomingCount = unseenMessages
          .where((message) => !message.isMine)
          .length;

      if (readVersion == _readVersion) {
        unreadCount.value = incomingCount.clamp(0, 9);
      }
    } catch (_) {
      // Keep the last known unread count if refresh fails.
    } finally {
      _fetching = false;
    }
  }

  Future<void> markSeenMessages(List<WorldMessage> messages) async {
    if (messages.isEmpty) return;
    await markSeenMessage(messages.last);
  }

  Future<void> markSeenMessage(WorldMessage message) async {
    if (message.id.isEmpty) return;
    _readVersion++;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastSeenKey, message.id);
    unreadCount.value = 0;
  }
}

class WorldUnreadBadge extends StatelessWidget {
  final bool compact;

  const WorldUnreadBadge({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: WorldUnreadService.instance.unreadCount,
      builder: (context, count, _) {
        if (count <= 0) return const SizedBox.shrink();

        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 5 : 8,
            vertical: compact ? 2 : 4,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFE53935),
            borderRadius: BorderRadius.circular(20),
            border: compact
                ? Border.all(color: Colors.white, width: 1.5)
                : null,
          ),
          child: Text(
            '+${count.clamp(0, 9)}',
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 9 : 10,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
        );
      },
    );
  }
}
