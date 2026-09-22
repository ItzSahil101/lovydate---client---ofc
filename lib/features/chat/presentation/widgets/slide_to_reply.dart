import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SlideToReply extends StatefulWidget {
  final Widget child;
  final VoidCallback? onReply;

  const SlideToReply({super.key, required this.child, this.onReply});

  @override
  State<SlideToReply> createState() => _SlideToReplyState();
}

class _SlideToReplyState extends State<SlideToReply> {
  double _offset = 0;
  bool _dragging = false;

  void _reset() => setState(() {
    _offset = 0;
    _dragging = false;
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: widget.onReply == null
          ? null
          : (_) => setState(() => _dragging = true),
      onHorizontalDragUpdate: widget.onReply == null
          ? null
          : (details) => setState(() {
              _offset = (_offset + details.delta.dx).clamp(0.0, 88.0);
            }),
      onHorizontalDragCancel: widget.onReply == null ? null : _reset,
      onHorizontalDragEnd: widget.onReply == null
          ? null
          : (_) {
              if (_offset >= 56) {
                HapticFeedback.selectionClick();
                widget.onReply!();
              }
              _reset();
            },
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          if (_offset > 0)
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Opacity(
                opacity: (_offset / 56).clamp(0.0, 1.0),
                child: const Icon(
                  Icons.reply_rounded,
                  color: Color(0xFFFF6A2A),
                ),
              ),
            ),
          AnimatedContainer(
            duration: _dragging
                ? Duration.zero
                : const Duration(milliseconds: 160),
            transform: Matrix4.translationValues(_offset, 0, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
