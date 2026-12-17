
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';

class AwarenessProvider extends ChangeNotifier {
  List<Map<String, dynamic>> articles = [];

  bool isLoading = false;
  bool isLoadingMore = false;

  String? errorMessage;

  String selectedCategory = 'FIRST_AID';
  String selectedLanguage = 'en';

  int currentPage = 1;
  int totalPages = 1;

  Future<void> fetchArticles({
    bool loadMore = false,
    String? category,
    String? language,
  }) async {
    if (isLoading || isLoadingMore) return;

    if (category != null) {
      selectedCategory = category;
    }

    if (language != null) {
      selectedLanguage = language;
    }

    if (loadMore && currentPage >= totalPages) return;

    if (loadMore) {
      isLoadingMore = true;
    } else {
      isLoading = true;
      currentPage = 1;
      totalPages = 1;
      errorMessage = null;
    }

    notifyListeners();

    final requestedPage = loadMore ? currentPage + 1 : 1;

    try {
      final response = await ApiClient.instance.get(
        '/awareness',
        queryParameters: {
          'category': selectedCategory,
          'language': selectedLanguage,
          'page': requestedPage,
          'limit': 10,
        },
      );

      if (response is! Map || response['data'] is! Map) {
        throw Exception('Invalid awareness response from server.');
      }

      final data = Map<String, dynamic>.from(
        response['data'] as Map,
      );

      final rawArticles = data['articles'];

      if (rawArticles != null && rawArticles is! List) {
        throw Exception('Invalid article list received from server.');
      }

      final items = (rawArticles as List? ?? [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      final rawPagination = data['pagination'];

      final pagination = rawPagination is Map
          ? Map<String, dynamic>.from(rawPagination)
          : <String, dynamic>{};

      if (loadMore) {
        final existingIds = articles
            .map((item) => item['id']?.toString())
            .whereType<String>()
            .toSet();

        for (final item in items) {
          final id = item['id']?.toString();

          if (id == null || !existingIds.contains(id)) {
            articles.add(item);

            if (id != null) {
              existingIds.add(id);
            }
          }
        }
      } else {
        articles = items;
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
      debugPrint('AWARENESS API ERROR: ${error.message}');
    } catch (error, stackTrace) {
      errorMessage = error.toString();

      debugPrint('AWARENESS API ERROR: $error');
      debugPrint('AWARENESS STACK TRACE: $stackTrace');
    } finally {
      isLoading = false;
      isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> changeCategory(String category) async {
    if (selectedCategory == category) return;
    await fetchArticles(category: category);
  }

  Future<void> changeLanguage(String language) async {
    if (selectedLanguage == language) return;
    await fetchArticles(language: language);
  }

  Future<void> refresh() async {
    await fetchArticles();
  }

  Future<void> loadMore() async {
    if (currentPage < totalPages) {
      await fetchArticles(loadMore: true);
    }
  }
}
