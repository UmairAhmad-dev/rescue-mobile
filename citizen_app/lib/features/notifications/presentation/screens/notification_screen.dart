
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../providers/notification_provider.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final provider = context.read<NotificationProvider>();
      provider.fetchNotifications();
      provider.fetchUnreadCount();
    });
  }

  IconData _iconForType(String? type) {
    switch (type?.toUpperCase()) {
      case 'EMERGENCY_CONFIRMED':
        return Icons.warning_amber_rounded;
      case 'AMBULANCE_ASSIGNED':
      case 'AMBULANCE_DEPARTED':
      case 'AMBULANCE_ARRIVED':
        return Icons.local_shipping_rounded;
      case 'STATUS_UPDATE':
        return Icons.update_rounded;
      case 'ANNOUNCEMENT':
        return Icons.campaign_outlined;
      default:
        return Icons.notifications_active_outlined;
    }
  }

  Color _colorForType(String? type) {
    switch (type?.toUpperCase()) {
      case 'EMERGENCY_CONFIRMED':
        return AppTheme.red;
      case 'AMBULANCE_ASSIGNED':
      case 'AMBULANCE_DEPARTED':
      case 'AMBULANCE_ARRIVED':
        return AppTheme.green;
      case 'STATUS_UPDATE':
        return AppTheme.blue;
      case 'ANNOUNCEMENT':
        return AppTheme.navy;
      default:
        return AppTheme.navy;
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return '';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return '';

    final local = date.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year}  '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _markAllAsRead(
      NotificationProvider provider,
      ) async {
    final success = await provider.markAllAsRead();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'All notifications marked as read.'
              : provider.errorMessage ?? 'Unable to update notifications.',
        ),
      ),
    );
  }

  Future<void> _markSingleAsRead(
      NotificationProvider provider,
      String id,
      ) async {
    final success = await provider.markAsRead(id);

    if (!mounted || success) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          provider.errorMessage ?? 'Unable to mark notification as read.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationProvider>(
      builder: (context, provider, child) {
        return Scaffold(
          backgroundColor: AppTheme.background,
          appBar: AppBar(
            title: const Text('Notifications'),
            actions: [
              if (provider.unreadCount > 0)
                TextButton(
                  onPressed: provider.isUpdating
                      ? null
                      : () => _markAllAsRead(provider),
                  child: provider.isUpdating
                      ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                      : const Text('Mark all read'),
                ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () async {
              await provider.fetchNotifications();
              await provider.fetchUnreadCount();
            },
            child: _buildBody(provider),
          ),
        );
      },
    );
  }

  Widget _buildBody(NotificationProvider provider) {
    if (provider.isLoading && provider.notifications.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (provider.errorMessage != null &&
        provider.notifications.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        children: [
          const SizedBox(height: 130),
          const Icon(
            Icons.error_outline_rounded,
            size: 55,
            color: AppTheme.red,
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              provider.errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.textMuted),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: ElevatedButton.icon(
              onPressed: () => provider.fetchNotifications(),
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ),
        ],
      );
    }

    if (provider.notifications.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 150),
          Icon(
            Icons.notifications_none_rounded,
            size: 75,
            color: AppTheme.textMuted,
          ),
          SizedBox(height: 15),
          Center(
            child: Text(
              'No notifications yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.navy,
              ),
            ),
          ),
          SizedBox(height: 8),
          Center(
            child: Text(
              'Your emergency updates will appear here.',
              style: TextStyle(color: AppTheme.textMuted),
            ),
          ),
        ],
      );
    }

    final hasMore = provider.currentPage < provider.totalPages;

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: provider.notifications.length + (hasMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (index == provider.notifications.length) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: OutlinedButton(
                onPressed: provider.isLoadingMore
                    ? null
                    : () => provider.fetchNotifications(loadMore: true),
                child: provider.isLoadingMore
                    ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
                    : const Text('Load more'),
              ),
            ),
          );
        }

        final item = provider.notifications[index];
        final isRead = item['isRead'] == true;
        final type = item['type']?.toString();
        final typeColor = _colorForType(type);
        final id = item['id']?.toString();

        return Card(
          elevation: 0,
          color: isRead ? Colors.white : const Color(0xFFEAF2F8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: AppTheme.border),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            leading: CircleAvatar(
              backgroundColor: typeColor.withValues(alpha: 0.12),
              child: Icon(
                _iconForType(type),
                color: typeColor,
              ),
            ),
            title: Text(
              item['title']?.toString() ?? 'Notification',
              style: TextStyle(
                color: AppTheme.navy,
                fontWeight: isRead ? FontWeight.w600 : FontWeight.w800,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['body']?.toString() ?? '',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _formatDate(item['createdAt']),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            trailing: isRead
                ? const Icon(
              Icons.check_circle_outline,
              color: AppTheme.green,
            )
                : const Icon(
              Icons.circle,
              color: AppTheme.blue,
              size: 11,
            ),
            onTap: isRead || id == null
                ? null
                : () => _markSingleAsRead(provider, id),
          ),
        );
      },
    );
  }
}
