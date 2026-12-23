import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../../models/discovery_candidate.dart';

class ProgressiveDiscoverImage extends StatefulWidget {
  final DiscoveryPhoto photo;
  final BoxFit fit;
  final int? cacheWidth;
  final Widget placeholder;

  const ProgressiveDiscoverImage({
    super.key,
    required this.photo,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    required this.placeholder,
  });

  @override
  State<ProgressiveDiscoverImage> createState() =>
      _ProgressiveDiscoverImageState();
}

class _ProgressiveDiscoverImageState extends State<ProgressiveDiscoverImage> {
  List<String> _urls = [];
  int? _visibleIndex;
  int _generation = 0;

  double _blurFor(int index) => index == 0 ? 14 : (index == 1 ? 5 : 0);

  @override
  void initState() {
    super.initState();
    _resetSequence();
  }

  @override
  void didUpdateWidget(covariant ProgressiveDiscoverImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo.url != widget.photo.url ||
        oldWidget.photo.previewUrl != widget.photo.previewUrl ||
        oldWidget.photo.lqipUrl != widget.photo.lqipUrl) {
      _resetSequence();
    }
  }

  void _resetSequence() {
    _generation++;
    _visibleIndex = null;
    _urls = [
      widget.photo.lqipUrl,
      widget.photo.previewUrl,
      widget.photo.url,
    ].where((url) => url.isNotEmpty).toSet().toList();

    final generation = _generation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && generation == _generation) {
        _loadStage(0, generation);
      }
    });
  }

  void _loadStage(int index, int generation) {
    if (!mounted || generation != _generation || index >= _urls.length) {
      return;
    }

    final provider = ResizeImage.resizeIfNeeded(
      widget.cacheWidth,
      null,
      NetworkImage(_urls[index]),
    );
    final stream = provider.resolve(createLocalImageConfiguration(context));
    late final ImageStreamListener listener;

    listener = ImageStreamListener(
      (imageInfo, synchronousCall) {
        stream.removeListener(listener);
        if (!mounted || generation != _generation) return;
        setState(() => _visibleIndex = index);
        _loadStage(index + 1, generation);
      },
      onError: (error, stackTrace) {
        stream.removeListener(listener);
        if (mounted && generation == _generation) {
          _loadStage(index + 1, generation);
        }
      },
    );
    stream.addListener(listener);
  }

  Widget _imageAt(int index) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(
        sigmaX: _blurFor(index),
        sigmaY: _blurFor(index),
      ),
      child: Image(
        key: ValueKey(_urls[index]),
        image: ResizeImage.resizeIfNeeded(
          widget.cacheWidth,
          null,
          NetworkImage(_urls[index]),
        ),
        fit: widget.fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => widget.placeholder,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_urls.isEmpty) return widget.placeholder;

    final index = _visibleIndex;

    // Show the first blurred image immediately; never show a grey skeleton.
    if (index == null) return _imageAt(0);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      switchInCurve: Curves.easeOutCubic,
      child: _imageAt(index),
    );
  }
}
