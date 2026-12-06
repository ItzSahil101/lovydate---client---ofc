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
  late List<String> _urls;
  int _activeIndex = 0;
  int? _loadedIndex;
  final Set<int> _handledFrames = {};
  final Set<int> _handledErrors = {};

  @override
  void initState() {
    super.initState();
    _buildUrls();
  }

  @override
  void didUpdateWidget(covariant ProgressiveDiscoverImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo.url != widget.photo.url ||
        oldWidget.photo.previewUrl != widget.photo.previewUrl ||
        oldWidget.photo.lqipUrl != widget.photo.lqipUrl) {
      _activeIndex = 0;
      _loadedIndex = null;
      _handledFrames.clear();
      _handledErrors.clear();
      _buildUrls();
    }
  }

  void _buildUrls() {
    _urls = [
      widget.photo.lqipUrl,
      widget.photo.previewUrl,
      widget.photo.url,
    ].where((url) => url.isNotEmpty).toSet().toList();
  }

  void _onFrame(int index) {
    if (!_handledFrames.add(index)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || index != _activeIndex) return;
      setState(() {
        _loadedIndex = index;
        _activeIndex = index + 1;
      });
    });
  }

  void _onError(int index) {
    if (!_handledErrors.add(index)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || index != _activeIndex) return;
      setState(() => _activeIndex = index + 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = _activeIndex;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (_loadedIndex != null)
          Image.network(
            _urls[_loadedIndex!],
            fit: widget.fit,
            cacheWidth: widget.cacheWidth,
          ),
        if (currentIndex < _urls.length)
          Image.network(
            _urls[currentIndex],
            fit: widget.fit,
            cacheWidth: widget.cacheWidth,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (frame != null || wasSynchronouslyLoaded) {
                _onFrame(currentIndex);
              }
              return frame != null || wasSynchronouslyLoaded
                  ? child
                  : const SizedBox.expand();
            },
            errorBuilder: (context, error, stackTrace) {
              _onError(currentIndex);
              return const SizedBox.expand();
            },
          ),
        if (_loadedIndex == null) widget.placeholder,
      ],
    );
  }
}
