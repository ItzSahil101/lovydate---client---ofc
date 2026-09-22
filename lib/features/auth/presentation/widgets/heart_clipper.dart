import 'package:flutter/material.dart';

class HeartClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    return createHeartPath(size);
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;

  static Path createHeartPath(Size size) {
    final double w = size.width;
    final double h = size.height;
    final path = Path();

    path.moveTo(w * 0.5, h * 0.25);

    path.cubicTo(w * 0.18, -h * 0.05, -w * 0.05, h * 0.42, w * 0.18, h * 0.68);

    path.cubicTo(w * 0.32, h * 0.85, w * 0.45, h * 0.98, w * 0.5, h);

    path.cubicTo(w * 0.55, h * 0.98, w * 0.68, h * 0.85, w * 0.82, h * 0.68);

    path.cubicTo(w * 1.05, h * 0.42, w * 0.82, -h * 0.05, w * 0.5, h * 0.25);

    path.close();
    return path;
  }
}

class TopHeartClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final double w = size.width;
    final double h = size.height;
    final path = Path();

    path.moveTo(0, h * 0.28);

    path.cubicTo(w * 0.06, 0, w * 0.36, 0, w * 0.5, h * 0.22);

    path.cubicTo(w * 0.64, 0, w * 0.94, 0, w, h * 0.28);

    path.lineTo(w, h);
    path.lineTo(0, h);
    path.close();

    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class HeartBorderPainter extends CustomPainter {
  final Color strokeColor;
  final double strokeWidth;

  HeartBorderPainter({required this.strokeColor, this.strokeWidth = 2.0});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..isAntiAlias = true;

    final path = HeartClipper.createHeartPath(size);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant HeartBorderPainter oldDelegate) {
    return oldDelegate.strokeColor != strokeColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
