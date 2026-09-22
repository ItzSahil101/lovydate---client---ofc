import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_client.dart';
import '../models/user_profile.dart';

class ProfileRepository {
  static const String _legacyCachedMyProfileKey = 'cached_my_profile_v1';
  final ApiClient _apiClient;

  ProfileRepository({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  String? get _cacheKey {
    final userId = _apiClient.currentUserId;
    if (userId == null || userId.isEmpty) return null;
    return 'cached_my_profile_v2_$userId';
  }

  Future<UserProfile?> getCachedProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheKey = _cacheKey;
      if (cacheKey == null) return null;
      final raw =
          prefs.getString(cacheKey) ??
          prefs.getString(_legacyCachedMyProfileKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final profile = UserProfile.fromJson(decoded);
          if (profile.userId == _apiClient.currentUserId) {
            await prefs.setString(cacheKey, raw);
            return profile;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveProfileToCache(UserProfile profile) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheKey = _cacheKey;
      if (cacheKey == null || profile.userId != _apiClient.currentUserId) {
        return;
      }
      final jsonString = jsonEncode(profile.toJson());
      await prefs.setString(cacheKey, jsonString);
    } catch (_) {}
  }

  Future<UserProfile?> fetchMyProfile() async {
    try {
      final response = await _apiClient.get('/profiles/me');
      if (response.isSuccess && response.data != null) {
        final Map<String, dynamic> json = response.data is Map<String, dynamic>
            ? response.data as Map<String, dynamic>
            : <String, dynamic>{};
        final profile = UserProfile.fromJson(json);
        await saveProfileToCache(profile);
        return profile;
      }
    } catch (_) {}

    // Fallback to local cached profile if offline or server is down
    return await getCachedProfile();
  }

  Future<UserProfile?> fetchUserProfile(String userId) async {
    try {
      final response = await _apiClient.get('/profiles/$userId');
      if (response.isSuccess && response.data != null) {
        final Map<String, dynamic> json = response.data is Map<String, dynamic>
            ? response.data as Map<String, dynamic>
            : <String, dynamic>{};
        return UserProfile.fromJson(json);
      }
    } catch (_) {}
    return null;
  }

  Future<UserProfile?> getMyProfile() => fetchMyProfile();

  Future<UserProfile?> getProfileById(String userId) =>
      fetchUserProfile(userId);

  Future<bool> updateMyProfile(Map<String, dynamic> patch) async {
    try {
      final response = await _apiClient.patch('/profiles/me', body: patch);
      if (response.isSuccess) {
        final cached = await getCachedProfile();
        if (cached != null) {
          final updated = cached.copyWith(
            displayName: patch['displayName']?.toString() ?? cached.displayName,
            bio: patch['bio']?.toString() ?? cached.bio,
            city: patch['city']?.toString() ?? cached.city,
            occupation: patch['occupation']?.toString() ?? cached.occupation,
            smoking: patch['smoking']?.toString() ?? cached.smoking,
            drinking: patch['drinking']?.toString() ?? cached.drinking,
            pets: patch['pets']?.toString() ?? cached.pets,
            photos: patch['photos'] is List
                ? (patch['photos'] as List).map((e) => e.toString()).toList()
                : cached.photos,
            interests: patch['interests'] is List
                ? (patch['interests'] as List).map((e) => e.toString()).toList()
                : cached.interests,
          );
          await saveProfileToCache(updated);
        }
      }
      return response.isSuccess;
    } catch (_) {
      return false;
    }
  }
}
