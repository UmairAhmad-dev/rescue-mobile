
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../providers/awareness_provider.dart';
import 'awareness_detail_screen.dart';

class AwarenessScreen extends StatelessWidget {
  const AwarenessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AwarenessProvider()..fetchArticles(),
      child: const _AwarenessView(),
    );
  }
}

class _AwarenessView extends StatelessWidget {
  const _AwarenessView();

  static const Map<String, String> categories = {
    'FIRST_AID': 'First Aid',
    'EMERGENCY_GUIDE': 'Emergency Guide',
    'APP_GUIDE': 'App Guide',
    'SAFETY_TIPS': 'Safety Tips',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Awareness & First Aid'),
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
      ),
      body: Consumer<AwarenessProvider>(
        builder: (context, provider, _) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    const Text(
                      'Language:',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.navy,
                      ),
                    ),
                    const SizedBox(width: 12),
                    ChoiceChip(
                      label: const Text('English'),
                      selected: provider.selectedLanguage == 'en',
                      onSelected: (_) {
                        provider.changeLanguage('en');
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('اردو'),
                      selected: provider.selectedLanguage == 'ur',
                      onSelected: (_) {
                        provider.changeLanguage('ur');
                      },
                    ),
                  ],
                ),
              ),

              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: categories.entries.map((entry) {
                    final selected =
                        provider.selectedCategory == entry.key;

                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                      ),
                      child: ChoiceChip(
                        label: Text(entry.value),
                        selected: selected,
                        onSelected: (_) {
                          provider.changeCategory(entry.key);
                        },
                        selectedColor: AppTheme.navy,
                        labelStyle: TextStyle(
                          color: selected
                              ? Colors.white
                              : AppTheme.navy,
                          fontWeight: FontWeight.w600,
                        ),
                        backgroundColor: Colors.white,
                        side: const BorderSide(
                          color: AppTheme.border,
                        ),
                        showCheckmark: false,
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 8),

              Expanded(
                child: _articleList(context, provider),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _articleList(
      BuildContext context,
      AwarenessProvider provider,
      ) {
    if (provider.isLoading && provider.articles.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (provider.errorMessage != null &&
        provider.articles.isEmpty) {
      return _MessageView(
        icon: Icons.cloud_off_rounded,
        message: provider.errorMessage ?? 'Unable to load awareness articles. Please try again.',
        onRetry: () {
          provider.refresh();
        },
      );
    }

    if (provider.articles.isEmpty) {
      return RefreshIndicator(
        onRefresh: provider.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 110),
            Icon(
              Icons.menu_book_rounded,
              size: 65,
              color: AppTheme.textMuted,
            ),
            SizedBox(height: 16),
            Center(
              child: Text(
                'No articles available',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.navy,
                  fontSize: 17,
                ),
              ),
            ),
            SizedBox(height: 8),
            Center(
              child: Text(
                'Approved articles will appear here.',
                style: TextStyle(
                  color: AppTheme.textMuted,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: provider.refresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: provider.articles.length +
            (provider.currentPage < provider.totalPages ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= provider.articles.length) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: provider.isLoadingMore
                    ? const CircularProgressIndicator()
                    : OutlinedButton.icon(
                  onPressed: () {
                    provider.loadMore();
                  },
                  icon: const Icon(Icons.expand_more_rounded),
                  label: const Text('Load more articles'),
                ),
              ),
            );
          }

          final article = provider.articles[index];

          final title =
              article['title']?.toString() ?? 'Untitled article';

          final summary =
              article['summary']?.toString() ?? '';

          final category =
              article['category']?.toString() ?? 'AWARENESS';

          final id = article['id']?.toString();

          return Card(
            color: AppTheme.surface,
            margin: const EdgeInsets.only(bottom: 12),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(
                color: AppTheme.border,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: id == null || id.isEmpty
                  ? null
                  : () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AwarenessDetailScreen(
                      articleId: id,
                      fallbackArticle: article,
                    ),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 48,
                      width: 48,
                      decoration: BoxDecoration(
                        color: AppTheme.blue.withValues(
                          alpha: 0.10,
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.menu_book_rounded,
                        color: AppTheme.blue,
                      ),
                    ),

                    const SizedBox(width: 13),

                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          Text(
                            category.replaceAll('_', ' '),
                            style: const TextStyle(
                              color: AppTheme.blue,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),

                          const SizedBox(height: 5),

                          Text(
                            title,
                            style: const TextStyle(
                              color: AppTheme.navy,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              height: 1.35,
                            ),
                          ),

                          if (summary.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              summary,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppTheme.textMuted,
                                height: 1.5,
                                fontSize: 12,
                              ),
                            ),
                          ],

                          const SizedBox(height: 9),

                          const Text(
                            'Read article  →',
                            style: TextStyle(
                              color: AppTheme.blue,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MessageView extends StatelessWidget {
  final IconData icon;
  final String message;
  final VoidCallback onRetry;

  const _MessageView({
    required this.icon,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 55,
              color: AppTheme.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onRetry,
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
