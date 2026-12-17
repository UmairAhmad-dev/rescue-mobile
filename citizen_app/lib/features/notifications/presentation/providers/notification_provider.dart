
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';

class NotificationProvider extends ChangeNotifier {
  List<Map<String, dynamic>> notifications = [];

  int unreadCount = 0;
  int currentPage = 1;
  int totalPages = 1;

  bool isLoading = false;
  bool isLoadingMore = false;
  bool isUpdating = false;

  String? errorMessage;

  Map<String, dynamic>? _getData(dynamic response) {
    if (response is! Map) return null;

    final data = response['data'];
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    return null;
  }

  String _errorText(Object error) {
    if (error is ApiException) {
      return error.message;
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  Future<void> fetchUnreadCount() async {
    try {
      final response = await ApiClient.instance.get(
        '/notifications/unread-count',
      );

      final data = _getData(response);
      if (data == null) return;

      unreadCount = (data['unreadCount'] as num?)?.toInt() ?? unreadCount;
      notifyListeners();
    } catch (_) {
      // Keep the previous count if the request fails.
    }
  }

  Future<void> fetchNotifications({bool loadMore = false}) async {
    if (isLoading || isLoadingMore) return;

    if (loadMore && currentPage >= totalPages) return;

    if (loadMore) {
      isLoadingMore = true;
    } else {
      isLoading = true;
      currentPage = 1;
      errorMessage = null;
    }

    notifyListeners();

    final requestedPage = loadMore ? currentPage + 1 : 1;

    try {
      final response = await ApiClient.instance.get(
        '/notifications',
        queryParameters: {
          'page': requestedPage,
          'limit': 20,
        },
      );

      final data = _getData(response);

      if (data == null) {
        throw Exception('Invalid notifications response from server.');
      }

      final rawItems = data['notifications'];
      final items = rawItems is List
          ? rawItems
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
          : <Map<String, dynamic>>[];

      final pagination = data['pagination'] is Map
          ? Map<String, dynamic>.from(data['pagination'] as Map)
          : <String, dynamic>{};

      if (loadMore) {
        final existingIds = notifications
            .map((item) => item['id']?.toString())
            .whereType<String>()
            .toSet();

        for (final item in items) {
          final id = item['id']?.toString();

          if (id == null || !existingIds.contains(id)) {
            notifications.add(item);
            if (id != null) existingIds.add(id);
          }
        }
      } else {
        notifications = items;
      }

      currentPage =
          (pagination['page'] as num?)?.toInt() ?? requestedPage;

      totalPages =
          (pagination['totalPages'] as num?)?.toInt() ?? 1;

      if (totalPages < 1) totalPages = 1;
      if (currentPage < 1) currentPage = 1;

      if (data['unreadCount'] is num) {
        unreadCount = (data['unreadCount'] as num).toInt();
      } else {
        unreadCount = notifications
            .where((item) => item['isRead'] != true)
            .length;
      }

      errorMessage = null;
    } catch (error) {
      errorMessage = _errorText(error);
    } finally {
      isLoading = false;
      isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<bool> markAsRead(String id) async {
    try {
      await ApiClient.instance.patch('/notifications/$id/read');

      final index = notifications.indexWhere(
            (item) => item['id']?.toString() == id,
      );

      if (index != -1 && notifications[index]['isRead'] != true) {
        notifications[index]['isRead'] = true;

        if (unreadCount > 0) {
          unreadCount--;
        }
      }

      errorMessage = null;
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = _errorText(error);
      notifyListeners();
      return false;
    }
  }

  Future<bool> markAllAsRead() async {
    if (isUpdating) return false;

    isUpdating = true;
    notifyListeners();

    try {
      await ApiClient.instance.patch('/notifications/read-all');

      for (final notification in notifications) {
        notification['isRead'] = true;
      }

      unreadCount = 0;
      errorMessage = null;

      return true;
    } catch (error) {
      errorMessage = _errorText(error);
      return false;
    } finally {
      isUpdating = false;
      notifyListeners();
    }
  }

  void clear() {
    notifications = [];
    unreadCount = 0;
    currentPage = 1;
    totalPages = 1;
    isLoading = false;
    isLoadingMore = false;
    isUpdating = false;
    errorMessage = null;

    notifyListeners();
  }
}
