import '../../../core/network/api_client.dart';
import '../models/notification_item.dart';

class NotificationRepository {
  final ApiClient _apiClient;

  NotificationRepository({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  Future<List<NotificationItem>> fetchNotifications() async {
    try {
      final response = await _apiClient.get('/notifications');
      if (response.isSuccess && response.data != null) {
        List<dynamic> items = [];
        if (response.data is List) {
          items = response.data as List<dynamic>;
        } else if (response.data is Map<String, dynamic> && response.data['items'] is List) {
          items = response.data['items'] as List<dynamic>;
        }

        return items
            .map((item) => NotificationItem.fromJson(item as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<int> fetchUnreadCount() async {
    try {
      final response = await _apiClient.get('/notifications/unread-count');
      if (response.isSuccess && response.data is Map<String, dynamic>) {
        return (response.data['count'] as int?) ?? 0;
      }
    } catch (_) {}
    return 0;
  }

  Future<bool> markAsRead(String notificationId) async {
    try {
      final response = await _apiClient.patch('/notifications/$notificationId/read');
      return response.isSuccess;
    } catch (_) {
      return false;
    }
  }

  Future<bool> markAllAsRead() async {
    try {
      final response = await _apiClient.patch('/notifications/mark-all-read');
      return response.isSuccess;
    } catch (_) {
      return false;
    }
  }
}
