import 'package:flutter/material.dart';
import '../constants/app_assets.dart';

class LovyLogo extends StatelessWidget {
  final double height;
  final double? width;
  final BoxFit fit;

  const LovyLogo({
    super.key,
    this.height = 40.0,
    this.width,
    this.fit = BoxFit.contain,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      AppAssets.textmark,
      height: height,
      width: width,
      fit: fit,
    );
  }
}

class LovyMonogram extends StatelessWidget {
  final double size;

  const LovyMonogram({super.key, this.size = 52.0});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      AppAssets.wordmark,
      height: size,
      width: size,
      fit: BoxFit.contain,
    );
  }
}
