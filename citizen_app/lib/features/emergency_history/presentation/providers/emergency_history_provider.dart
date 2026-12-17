import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';

class EmergencyHistoryProvider extends ChangeNotifier {
  List<Map<String, dynamic>> emergencies = [];

  bool isLoading = false;
  bool isLoadingMore = false;

  String? errorMessage;

  int currentPage = 1;
  int totalPages = 1;

  Future<void> fetchHistory({bool loadMore = false}) async {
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
        '/emergencies',
        queryParameters: {
          'page': requestedPage,
          'limit': 10,
        },
      );

      if (response is! Map || response['data'] is! Map) {
        throw Exception('Invalid emergency history response.');
      }

      final data = Map<String, dynamic>.from(response['data'] as Map);

      final rawItems = data['emergencies'];

      if (rawItems != null && rawItems is! List) {
        throw Exception('Invalid emergency records received from server.');
      }

      final items = (rawItems as List? ?? [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      final rawPagination = data['pagination'];

      final pagination = rawPagination is Map
          ? Map<String, dynamic>.from(rawPagination)
          : <String, dynamic>{};

      if (loadMore) {
        emergencies.addAll(items);
      } else {
        emergencies = items;
      }

      currentPage =
          (pagination['page'] as num?)?.toInt() ?? requestedPage;

      totalPages =
          (pagination['totalPages'] as num?)?.toInt() ?? 1;

      if (totalPages < 1) {
        totalPages = 1;
      }

      errorMessage = null;
    } on ApiException catch (error) {
      errorMessage = error.message;
    } catch (error) {
      errorMessage = 'Unable to load emergency history. Please try again.';
      debugPrint('Emergency history error: $error');
    } finally {
      isLoading = false;
      isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    await fetchHistory();
  }

  void clear() {
    emergencies = [];
    currentPage = 1;
    totalPages = 1;
    isLoading = false;
    isLoadingMore = false;
    errorMessage = null;

    notifyListeners();
  }
}