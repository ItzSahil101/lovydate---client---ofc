import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:lovydate/features/profile/data/profile_repository.dart';
import '../../../profile/presentation/screens/user_profile_detail_screen.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/network/api_client.dart';
import '../../data/stories_repository.dart';
import '../../models/story.dart';
import '../../models/music_track.dart';

class StoryViewerScreen extends StatefulWidget {
  final List<StoryUser> storyUsers;
  final int initialUserIndex;
  final String currentUserId;
  final StoriesRepository? repository;

  const StoryViewerScreen({
    super.key,
    required this.storyUsers,
    required this.initialUserIndex,
    required this.currentUserId,
    this.repository,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen>
    with SingleTickerProviderStateMixin {
  late final StoriesRepository _repo;
  late final AnimationController _progress;
  late int _userIndex;
  int _storyIndex = 0;
  bool _imageProgressStarted = false;
  VideoPlayerController? _video;
  bool _loading = true;
  bool _isPaused = false;

  final AudioPlayer _musicPlayer = AudioPlayer();
  StreamSubscription<Duration>? _musicPositionSubscription;
  int _musicGeneration = 0;
  int? _musicStopAtMs;

  StoryUser get _user => widget.storyUsers[_userIndex];
  Story get _story => _user.stories[_storyIndex];
  bool get _isOwnStory => _story.userId == widget.currentUserId;

  String get _storyAgeLabel {
    final createdAt = _story.createdAt;
    if (createdAt == null) return '';

    final age = DateTime.now().difference(createdAt.toLocal());
    if (age.isNegative || age.inMinutes < 1) return 'Just now';
    if (age.inHours < 1) return '${age.inMinutes}m ago';
    if (age.inDays < 1) return '${age.inHours}h ago';
    return '${age.inDays}d ago';
  }

  Future<void> _openStoryUserProfile() async {
    final userId = _user.userId.trim();
    if (userId.isEmpty || userId == widget.currentUserId) return;

    final wasPaused = _isPaused;
    if (!wasPaused) _togglePause();

    try {
      final profile = await ProfileRepository().fetchUserProfile(userId);
      if (!mounted || profile == null) return;

      await UserProfileDetailScreen.show(context, profile);
    } finally {
      if (mounted && !wasPaused) {
        _togglePause();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? StoriesRepository();
    _userIndex = widget.initialUserIndex.clamp(0, widget.storyUsers.length - 1);

    _musicPositionSubscription = _musicPlayer.onPositionChanged.listen((
      position,
    ) {
      final stopAt = _musicStopAtMs;
      if (stopAt != null && position.inMilliseconds >= stopAt) {
        _musicStopAtMs = null;
        _musicPlayer.stop();
      }
    });

    _progress =
        AnimationController(vsync: this, duration: const Duration(seconds: 5))
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed && mounted) {
              _nextStory();
            }
          });

    _loadStory();
  }

  Future<void> _stopStoryMusic() async {
    _musicGeneration++;
    _musicStopAtMs = null;
    await _musicPlayer.stop();
  }

  Future<void> _startStoryMusic(Story story) async {
    final trackId = story.musicTrackId;
    if (trackId == null || trackId.isEmpty) {
      return;
    }

    final generation = _musicGeneration;

    try {
      final tracks = await _repo.fetchMusicCatalog();

      if (!mounted || generation != _musicGeneration) return;

      MusicTrack? selectedTrack;
      for (final track in tracks) {
        if (track.id == trackId) {
          selectedTrack = track;
          break;
        }
      }

      if (selectedTrack == null) {
        return;
      }

      await _musicPlayer.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            audioFocus: AndroidAudioFocus.none,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: {AVAudioSessionOptions.mixWithOthers},
          ),
        ),
      );

      await _musicPlayer.setVolume(story.musicVolume.clamp(0, 100) / 100);

      if (!mounted || generation != _musicGeneration) return;

      final startMs = story.musicStartMs.clamp(0, 120000);
      final durationMs = (story.musicDurationMs ?? 40000).clamp(1, 40000);
      _musicStopAtMs = startMs + durationMs;

      if (!_isPaused) {
        await _musicPlayer.play(
          UrlSource(selectedTrack.audioUrl),
          position: Duration(milliseconds: startMs),
        );
        await _musicPlayer.setVolume(story.musicVolume.clamp(0, 100) / 100);
      }
    } catch (error) {
    }
  }

  Future<void> _loadStory() async {
    if (!mounted) return;


    await _stopStoryMusic();
    _progress.stop();
    _progress.reset();
    _progress.duration = Duration(
      milliseconds:
          _story.musicTrackId != null && _story.musicDurationMs != null
          ? _story.musicDurationMs!
          : 5000,
    );
    await _video?.dispose();
    _video = null;

    setState(() {
      _loading = true;
      _imageProgressStarted = false;
      _isPaused = false;
    });

    _repo.markViewed(_story.id);

    if (_story.isVideo) {
      final token = ApiClient().accessToken;
      if (token == null || token.isEmpty) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      final controller = VideoPlayerController.networkUrl(
        Uri.parse(_story.mediaUrl),
        httpHeaders: {'Authorization': 'Bearer $token'},
      );
      _video = controller;

      try {
        await controller.initialize();
        if (!mounted || _video != controller) return;
        controller.addListener(_onVideoUpdate);

        await controller.setVolume(
          _story.originalAudioEnabled
              ? _story.originalAudioVolume.clamp(0, 100) / 100
              : 0,
        );
        await controller.play();
        await controller.setVolume(
          _story.originalAudioEnabled
              ? _story.originalAudioVolume.clamp(0, 100) / 100
              : 0,
        );
        if (_story.musicTrackId != null) {
          await _startStoryMusic(_story);
        }
        setState(() => _loading = false);
      } catch (error, stackTrace) {
        debugPrintStack(stackTrace: stackTrace);
        if (mounted) setState(() => _loading = false);
      }
    } else {
      if (_story.musicTrackId != null) {
        await _startStoryMusic(_story);
      }
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _onVideoUpdate() {
    final controller = _video;
    if (!mounted || controller == null || !controller.value.isInitialized) {
      return;
    }

    if (controller.value.position >= controller.value.duration &&
        controller.value.duration > Duration.zero) {
      controller.removeListener(_onVideoUpdate);
      _nextStory();
    }

    setState(() {});
  }

  void _nextStory() {
    if (!mounted) return;

    if (_storyIndex + 1 < _user.stories.length) {
      setState(() => _storyIndex++);
    } else if (_userIndex + 1 < widget.storyUsers.length) {
      setState(() {
        _userIndex++;
        _storyIndex = 0;
      });
    } else {
      setState(() {
        _userIndex = 0;
        _storyIndex = 0;
      });
    }

    _loadStory();
  }

  void _previousStory() {
    if (!mounted || widget.storyUsers.isEmpty) return;

    if (_storyIndex > 0) {
      setState(() => _storyIndex--);
    } else if (_userIndex > 0) {
      setState(() {
        _userIndex--;
        _storyIndex = widget.storyUsers[_userIndex].stories.length - 1;
      });
    } else {
      setState(() {
        _userIndex = widget.storyUsers.length - 1;
        _storyIndex = widget.storyUsers[_userIndex].stories.length - 1;
      });
    }

    _loadStory();
  }

  void _changeUser(int direction) {
    final nextIndex = _userIndex + direction;
    if (nextIndex < 0 || nextIndex >= widget.storyUsers.length) return;

    setState(() {
      _userIndex = nextIndex;
      _storyIndex = 0;
    });
    _loadStory();
  }

  void _togglePause() {
    final controller = _video;
    setState(() => _isPaused = !_isPaused);

    if (controller != null && controller.value.isInitialized) {
      _isPaused ? controller.pause() : controller.play();
    } else {
      _isPaused ? _progress.stop() : _progress.forward();
    }

    if (_story.musicTrackId != null) {
      if (_isPaused) {
        _musicPlayer.pause();
      } else {
        _musicPlayer.resume();
      }
    }
  }

  Future<void> _deleteStory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete story?'),
        content: const Text('This story will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final deleted = await _repo.deleteStory(_story.id);
    if (!mounted) return;

    if (deleted) {
      if (_user.stories.length > 1) {
        setState(() => _user.stories.removeAt(_storyIndex));

        if (_storyIndex >= _user.stories.length) {
          _storyIndex = _user.stories.length - 1;
        }

        _loadStory();
      } else {
        Navigator.pop(context);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_repo.lastErrorMessage ?? 'Delete failed')),
      );
    }
  }

  @override
  void dispose() {
    _musicPositionSubscription?.cancel();
    _musicPlayer.dispose();
    _progress.dispose();
    _video?.removeListener(_onVideoUpdate);
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.storyUsers.isEmpty) {
      return const Scaffold(body: Center(child: Text('No stories')));
    }

    final videoValue = _video?.value;
    final videoProgress =
        videoValue != null &&
            videoValue.isInitialized &&
            videoValue.duration.inMilliseconds > 0
        ? (videoValue.position.inMilliseconds /
                  videoValue.duration.inMilliseconds)
              .clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: GestureDetector(
          onTapUp: (details) {
            final width = MediaQuery.of(context).size.width;

            if (details.localPosition.dx < width * 0.35) {
              _previousStory();
            } else if (details.localPosition.dx > width * 0.65) {
              _nextStory();
            } else {
              _togglePause();
            }
          },
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) > 400) {
              Navigator.pop(context);
            }
          },
          onHorizontalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;

            if (velocity < -250) {
              _changeUser(1);
            } else if (velocity > 250) {
              _changeUser(-1);
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : _story.isVideo
                    ? (_video?.value.isInitialized == true
                          ? AspectRatio(
                              aspectRatio: _video!.value.aspectRatio,
                              child: VideoPlayer(_video!),
                            )
                          : const Text(
                              'Unable to load video',
                              style: TextStyle(color: Colors.white),
                            ))
                    : _ProgressiveStoryImage(
                        key: ValueKey(_story.id),
                        story: _story,
                        headers: {
                          'Authorization':
                              'Bearer ${ApiClient().accessToken ?? ''}',
                        },
                        onFirstFrame: () {
                          if (!_imageProgressStarted) {
                            _imageProgressStarted = true;
                            if (mounted && !_progress.isAnimating) {
                              _progress.forward();
                            }
                          }
                        },
                      ),
              ),
              Positioned(
                top: 10,
                left: 10,
                right: 10,
                child: Column(
                  children: [
                    Row(
                      children: List.generate(_user.stories.length, (index) {
                        final value = index < _storyIndex
                            ? 1.0
                            : index > _storyIndex
                            ? 0.0
                            : (_story.isVideo
                                  ? videoProgress
                                  : _progress.value);

                        return Expanded(
                          child: Container(
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            child: LinearProgressIndicator(
                              value: value,
                              backgroundColor: Colors.white38,
                              valueColor: const AlwaysStoppedAnimation(
                                Colors.white,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _openStoryUserProfile,
                            borderRadius: BorderRadius.circular(24),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundImage: _user.avatarUrl.isNotEmpty
                                      ? CachedNetworkImageProvider(
                                          _user.avatarUrl,
                                        )
                                      : null,
                                  child: _user.avatarUrl.isEmpty
                                      ? const Icon(Icons.person)
                                      : null,
                                ),
                                const SizedBox(width: 9),
                                Flexible(
                                  child: Text(
                                    _user.displayName,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _storyAgeLabel,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_isOwnStory)
                          IconButton(
                            onPressed: _deleteStory,
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.white,
                            ),
                          ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close, color: Colors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 8,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Material(
                    color: Colors.black38,
                    shape: const CircleBorder(),
                    child: IconButton(
                      onPressed: _previousStory,
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 8,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Material(
                    color: Colors.black38,
                    shape: const CircleBorder(),
                    child: IconButton(
                      onPressed: _nextStory,
                      icon: const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                  ),
                ),
              ),
              if (_story.caption.isNotEmpty)
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 90,
                  child: Text(
                    _story.caption,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      shadows: [Shadow(blurRadius: 5, color: Colors.black)],
                    ),
                  ),
                ),
              if (_isPaused)
                const Center(
                  child: Icon(Icons.play_arrow, color: Colors.white, size: 60),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressiveStoryImage extends StatefulWidget {
  final Story story;
  final Map<String, String> headers;
  final VoidCallback onFirstFrame;

  const _ProgressiveStoryImage({
    super.key,
    required this.story,
    required this.headers,
    required this.onFirstFrame,
  });

  @override
  State<_ProgressiveStoryImage> createState() => _ProgressiveStoryImageState();
}

class _ProgressiveStoryImageState extends State<_ProgressiveStoryImage> {
  late final List<String> _urls;

  int _activeIndex = 0;
  int? _loadedIndex;

  final Set<int> _handledFrames = {};
  final Set<int> _handledErrors = {};

  @override
  void initState() {
    super.initState();

    _urls = [
      widget.story.mediaLqipUrl,
      widget.story.mediaPreviewUrl,
      widget.story.mediaUrl,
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

      widget.onFirstFrame();
    });
  }

  void _onError(int index) {
    if (!_handledErrors.add(index)) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || index != _activeIndex) return;

      setState(() {
        _activeIndex = index + 1;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = _activeIndex;

    return Stack(
      alignment: Alignment.center,
      children: [
        if (_loadedIndex != null)
          Image.network(
            _urls[_loadedIndex!],
            headers: widget.headers,
            fit: BoxFit.contain,
          ),
        if (currentIndex < _urls.length)
          Image.network(
            _urls[currentIndex],
            headers: widget.headers,
            fit: BoxFit.contain,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (frame != null || wasSynchronouslyLoaded) {
                _onFrame(currentIndex);
              }
              return child;
            },
            errorBuilder: (context, error, stackTrace) {
              _onError(currentIndex);
              return const SizedBox.shrink();
            },
          ),
        if (_loadedIndex == null && currentIndex < _urls.length)
          const CircularProgressIndicator(color: Colors.white),
        if (_loadedIndex == null && currentIndex >= _urls.length)
          const Text(
            'Unable to load image',
            style: TextStyle(color: Colors.white),
          ),
      ],
    );
  }
}
