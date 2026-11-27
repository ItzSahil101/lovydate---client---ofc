import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../network/api_client.dart';

class AppUpdateInfo {
  final String currentVersion;
  final String latestVersion;
  final String minimumVersion;
  final bool isMandatory;

  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.minimumVersion,
    required this.isMandatory,
  });

  bool get isUpdateAvailable =>
      AppUpdateService.compareVersions(currentVersion, latestVersion) < 0;
}

class AppUpdateService {
  AppUpdateService._();

  static final AppUpdateService instance = AppUpdateService._();

  static const String _reminderKeyPrefix = 'lovydate_update_reminder_';
  static const String _playStoreUrl =
      'https://play.google.com/store/apps/details?id=lovydate.app';

  Future<AppUpdateInfo?> checkForUpdate() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final response = await ApiClient().get(
        '/config/public',
        retryOn401: false,
      );

      if (!response.isSuccess || response.data is! Map) return null;

      final config = response.data as Map;

      final latest = _readString(config['latest_app_version']);
      final minimum = _readString(config['min_supported_app_version']);
      final forceUpdate = config['force_update'] == true;

      if (latest == null || minimum == null) return null;

      final current = packageInfo.version;
      final belowMinimum = compareVersions(current, minimum) < 0;
      final newerAvailable = compareVersions(current, latest) < 0;

      return AppUpdateInfo(
        currentVersion: current,
        latestVersion: latest,
        minimumVersion: minimum,
        isMandatory: belowMinimum || (forceUpdate && newerAvailable),
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> shouldShowUpdate(AppUpdateInfo info) async {
    if (!info.isUpdateAvailable) return false;
    if (info.isMandatory) return true;

    final prefs = await SharedPreferences.getInstance();
    final reminderUntil = prefs.getInt(_reminderKey(info.latestVersion));

    if (reminderUntil == null) return true;

    if (DateTime.now().millisecondsSinceEpoch >= reminderUntil) {
      await prefs.remove(_reminderKey(info.latestVersion));
      return true;
    }

    return false;
  }

  Future<void> remindLater(String version, int hours) async {
    final prefs = await SharedPreferences.getInstance();
    final reminderUntil = DateTime.now()
        .add(Duration(hours: hours))
        .millisecondsSinceEpoch;

    await prefs.setInt(_reminderKey(version), reminderUntil);
  }

  Future<bool> openPlayStore() async {
    final uri = Uri.parse(_playStoreUrl);

    try {
      return await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }

  String _reminderKey(String version) => '$_reminderKeyPrefix$version';

  static String? _readString(dynamic value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }

  static int compareVersions(String first, String second) {
    List<int> parse(String version) {
      final clean = version.trim().split('+').first.split('-').first;
      return clean
          .split('.')
          .map((part) => int.tryParse(part) ?? 0)
          .toList();
    }

    final a = parse(first);
    final b = parse(second);
    final length = a.length > b.length ? a.length : b.length;

    for (var i = 0; i < length; i++) {
      final left = i < a.length ? a[i] : 0;
      final right = i < b.length ? b[i] : 0;

      if (left < right) return -1;
      if (left > right) return 1;
    }

    return 0;
  }
}
