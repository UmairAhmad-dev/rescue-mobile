
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';

class AwarenessDetailScreen extends StatefulWidget {
  final String articleId;
  final Map<String, dynamic> fallbackArticle;

  const AwarenessDetailScreen({
    super.key,
    required this.articleId,
    required this.fallbackArticle,
  });

  @override
  State<AwarenessDetailScreen> createState() =>
      _AwarenessDetailScreenState();
}

class _AwarenessDetailScreenState
    extends State<AwarenessDetailScreen> {
  Map<String, dynamic>? article;

  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    fetchArticle();
  }

  Future<void> fetchArticle() async {
    if (mounted) {
      setState(() {
        isLoading = true;
        errorMessage = null;
      });
    }

    try {
      final response = await ApiClient.instance.get(
        '/awareness/${Uri.encodeComponent(widget.articleId)}',
      );

      if (response is! Map || response['data'] is! Map) {
        throw Exception('Invalid article response from server.');
      }

      final data = Map<String, dynamic>.from(
        response['data'] as Map,
      );

      final result = data['article'] is Map
          ? Map<String, dynamic>.from(data['article'] as Map)
          : data;

      if (!mounted) return;

      setState(() {
        article = result;
        isLoading = false;
        errorMessage = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        article = widget.fallbackArticle;
        errorMessage = error.toString();
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentArticle = article ?? widget.fallbackArticle;

    final title =
        currentArticle['title']?.toString() ?? 'Awareness Article';

    final summary =
        currentArticle['summary']?.toString() ?? '';

    final content =
        currentArticle['content']?.toString() ?? '';

    final category =
        currentArticle['category']?.toString() ?? 'AWARENESS';

    final source =
        currentArticle['source']?.toString() ?? '';

    final language =
        currentArticle['language']?.toString() ?? 'en';

    final isUrdu = language.toLowerCase().startsWith('ur');

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Article Details'),
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Refresh article',
            onPressed: isLoading ? null : fetchArticle,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: isLoading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : RefreshIndicator(
        onRefresh: fetchArticle,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            if (errorMessage != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF2E2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: Colors.brown,
                    ),
                    SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Full article details could not be loaded. '
                            'Showing the available article information.',
                        style: TextStyle(
                          color: Colors.brown,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2F8),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                category.replaceAll('_', ' '),
                style: const TextStyle(
                  color: AppTheme.blue,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  fontSize: 11,
                ),
              ),
            ),

            const SizedBox(height: 17),

            Text(
              title,
              textDirection:
              isUrdu ? TextDirection.rtl : TextDirection.ltr,
              style: const TextStyle(
                fontSize: 25,
                height: 1.35,
                fontWeight: FontWeight.w900,
                color: AppTheme.navy,
              ),
            ),

            if (summary.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                summary,
                textDirection: isUrdu
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 15,
                  height: 1.7,
                ),
              ),
            ],

            const SizedBox(height: 22),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.border,
                ),
              ),
              child: SelectableText(
                content.isNotEmpty
                    ? content
                    : 'Full article content is not available.',
                textDirection: isUrdu
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.9,
                  color: AppTheme.textDark,
                ),
              ),
            ),

            if (source.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                'Source: $source',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textMuted,
                ),
              ),
            ],

            const SizedBox(height: 24),

            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2F8),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.health_and_safety_rounded,
                    color: AppTheme.navy,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Important: Follow official emergency '
                          'instructions. In an immediate emergency, '
                          'call Rescue 1122 directly.',
                      style: TextStyle(
                        color: AppTheme.navy,
                        height: 1.6,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
