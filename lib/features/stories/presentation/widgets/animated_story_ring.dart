import 'package:flutter/material.dart';

class AnimatedStoryRing extends StatefulWidget {
  final double size;
  final double padding;
  final Widget child;

  const AnimatedStoryRing({
    super.key,
    required this.size,
    required this.padding,
    required this.child,
  });

  @override
  State<AnimatedStoryRing> createState() => _AnimatedStoryRingState();
}

class _AnimatedStoryRingState extends State<AnimatedStoryRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return Transform.rotate(
                angle: _controller.value * 2 * 3.141592653589793,
                child: child,
              );
            },
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(
                  colors: [
                    Color(0xFFFFD54F),
                    Color(0xFFFF6338),
                    Color(0xFFE1306C),
                    Color(0xFF8A3FFC),
                    Color(0xFFFFD54F),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(widget.padding),
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black,
              ),
              padding: const EdgeInsets.all(1),
              child: ClipOval(child: widget.child),
            ),
          ),
        ],
      ),
    );
  }
}
