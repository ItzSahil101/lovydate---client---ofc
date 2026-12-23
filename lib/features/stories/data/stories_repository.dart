import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_client.dart';
import '../models/story.dart';
import '../models/music_track.dart';
import '../models/story_reply.dart';

class StoriesRepository {
  final ApiClient _apiClient;
  String? lastErrorMessage;

  StoriesRepository({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  List<dynamic> _extractList(dynamic data) {
    if (data is List) return data;

    if (data is Map) {
      for (final key in ['stories', 'items', 'replies', 'tracks', 'music']) {
        if (data[key] is List) return data[key] as List;
      }
    }

    return [];
  }

  Future<List<MusicTrack>> fetchMusicCatalog() async {
    lastErrorMessage = null;

    try {
      final response = await _apiClient.get('/music/catalog');

      if (!response.isSuccess || response.data == null) {
        lastErrorMessage = response.errorMessage ?? 'Unable to load music.';
        return [];
      }

      return _extractList(response.data)
          .whereType<Map>()
          .map((item) => MusicTrack.fromJson(Map<String, dynamic>.from(item)))
          .where((track) => track.id.isNotEmpty && track.audioUrl.isNotEmpty)
          .toList();
    } catch (e) {
      lastErrorMessage = 'Unable to load music: $e';
      return [];
    }
  }

  Future<List<StoryUser>> fetchStories() async {
    lastErrorMessage = null;

    try {
      final response = await _apiClient.get('/stories');

      if (!response.isSuccess || response.data == null) {
        lastErrorMessage = response.errorMessage ?? 'Unable to load stories.';
        return [];
      }

      final stories = _extractList(response.data)
          .whereType<Map>()
          .map((item) => Story.fromJson(Map<String, dynamic>.from(item)))
          .where((story) => story.id.isNotEmpty && story.userId.isNotEmpty)
          .toList();

      final grouped = <String, List<Story>>{};

      for (final story in stories) {
        grouped.putIfAbsent(story.userId, () => []).add(story);
      }

      return grouped.entries.map((entry) {
        final userStories = entry.value;
        return StoryUser(
          userId: entry.key,
          displayName: userStories.first.displayName,
          avatarUrl: userStories.first.avatarUrl,
          stories: userStories,
        );
      }).toList();
    } catch (e, stackTrace) {
      lastErrorMessage = e.toString();
      debugPrint('STORIES FETCH ERROR: $e');
      debugPrintStack(stackTrace: stackTrace);
      return [];
    }
  }

  Future<Uint8List?> fetchStoryMedia(String storyId) async {
    lastErrorMessage = null;
    try {
      final response = await _apiClient.getBytes('/stories/$storyId/media');
      if (!response.isSuccess || response.data == null) {
        lastErrorMessage =
            response.errorMessage ?? 'Unable to load story media.';
        return null;
      }
      return response.data;
    } catch (e) {
      lastErrorMessage = e.toString();
      return null;
    }
  }

  Future<Story?> uploadStory({
    required XFile file,
    Duration? duration,
    String caption = '',
    String? musicTrackId,
    int musicStartMs = 0,
    int? musicDurationMs,
    int musicVolume = 100,
    bool originalAudioEnabled = true,
    int originalAudioVolume = 100,
    String visibility = 'everyone',
    List<String> allowedViewerIds = const [],
  }) async {
    lastErrorMessage = null;

    final response = await _apiClient.uploadStoryMedia(
      file,
      duration: duration,
      caption: caption,
      musicTrackId: musicTrackId,
      musicStartMs: musicStartMs,
      musicDurationMs: musicDurationMs,
      musicVolume: musicVolume,
      originalAudioEnabled: originalAudioEnabled,
      originalAudioVolume: originalAudioVolume,
      visibility: visibility,
      allowedViewerIds: allowedViewerIds,
    );

    if (!response.isSuccess || response.data == null) {
      lastErrorMessage = response.errorMessage ?? 'Story upload failed.';
      return null;
    }

    try {
      dynamic data = response.data;

      if (data is Map && data['story'] is Map) {
        data = data['story'];
      }

      if (data is Map) {
        return Story.fromJson(Map<String, dynamic>.from(data));
      }
    } catch (e) {
      lastErrorMessage = 'Could not read uploaded story: $e';
    }

    return null;
  }

  Future<bool> markViewed(String storyId) async {
    return _post('/stories/$storyId/view');
  }

  Future<bool> deleteStory(String storyId) async {
    try {
      final response = await _apiClient.delete('/stories/$storyId');
      return response.isSuccess;
    } catch (e) {
      lastErrorMessage = e.toString();
      return false;
    }
  }

  Future<bool> addReaction(String storyId, String reaction) async {
    return _post('/stories/$storyId/reaction', body: {'reaction': reaction});
  }

  Future<bool> removeReaction(String storyId) async {
    try {
      final response = await _apiClient.delete('/stories/$storyId/reaction');
      return response.isSuccess;
    } catch (e) {
      lastErrorMessage = e.toString();
      return false;
    }
  }

  Future<List<StoryReply>> fetchReplies(String storyId) async {
    try {
      final response = await _apiClient.get('/stories/$storyId/replies');

      if (!response.isSuccess || response.data == null) return [];

      return _extractList(response.data)
          .whereType<Map>()
          .map((item) => StoryReply.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (e) {
      lastErrorMessage = e.toString();
      return [];
    }
  }

  Future<StoryReply?> addReply(String storyId, String message) async {
    try {
      final response = await _apiClient.post(
        '/stories/$storyId/replies',
        body: {'message': message},
      );

      if (!response.isSuccess || response.data == null) {
        lastErrorMessage = response.errorMessage;
        return null;
      }

      dynamic data = response.data;
      if (data is Map && data['reply'] is Map) {
        data = data['reply'];
      }

      if (data is Map) {
        return StoryReply.fromJson(Map<String, dynamic>.from(data));
      }
    } catch (e) {
      lastErrorMessage = e.toString();
    }

    return null;
  }

  Future<bool> _post(String path, {dynamic body}) async {
    try {
      final response = await _apiClient.post(path, body: body);
      if (!response.isSuccess) {
        lastErrorMessage = response.errorMessage;
      }
      return response.isSuccess;
    } catch (e) {
      lastErrorMessage = e.toString();
      return false;
    }
  }
}

