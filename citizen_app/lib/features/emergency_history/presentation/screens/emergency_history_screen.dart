
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../providers/emergency_history_provider.dart';

class EmergencyHistoryScreen extends StatelessWidget {
  const EmergencyHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => EmergencyHistoryProvider()..fetchHistory(),
      child: const _EmergencyHistoryView(),
    );
  }
}

class _EmergencyHistoryView extends StatelessWidget {
  const _EmergencyHistoryView();

  Color _statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'COMPLETED':
      case 'RESOLVED':
        return AppTheme.green;
      case 'CANCELLED':
      case 'REJECTED':
        return AppTheme.red;
      case 'DISPATCHED':
      case 'IN_PROGRESS':
      case 'UNDER_REVIEW':
        return AppTheme.blue;
      default:
        return Colors.orange;
    }
  }

  IconData _typeIcon(String type) {
    switch (type.toUpperCase()) {
      case 'MEDICAL':
        return Icons.medical_services_rounded;
      case 'ROAD_ACCIDENT':
        return Icons.car_crash_rounded;
      case 'FIRE':
        return Icons.local_fire_department_rounded;
      case 'RESCUE':
        return Icons.health_and_safety_rounded;
      default:
        return Icons.warning_amber_rounded;
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Date unavailable';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return 'Date unavailable';

    final local = date.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';

    return '${local.day}/${local.month}/${local.year}  '
        '$hour:$minute $period';
  }

  String _formatLabel(String value) {
    if (value.trim().isEmpty) return 'Unknown';

    return value
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .map(
          (word) => word.isEmpty
          ? word
          : '${word[0].toUpperCase()}${word.substring(1)}',
    )
        .join(' ');
  }

  Widget _offlineInfo(Map<String, dynamic> emergency) {
    final callStatus =
        emergency['offlineCallStatus']?.toString() ?? 'UNKNOWN';

    String message;
    Color color;
    IconData icon;

    switch (callStatus.toUpperCase()) {
      case 'REPORTED':
        message = 'You reported calling 1122';
        color = AppTheme.green;
        icon = Icons.phone_in_talk_rounded;
        break;
      case 'NOT_REPORTED':
        message = '1122 call was not reported';
        color = Colors.orange;
        icon = Icons.phone_missed_rounded;
        break;
      default:
        message = '1122 call status requires verification';
        color = Colors.orange;
        icon = Icons.help_outline_rounded;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emergencyCard(Map<String, dynamic> emergency) {
    final type = emergency['type']?.toString() ?? 'OTHER';
    final status = emergency['status']?.toString() ?? 'SUBMITTED';
    final reference =
        emergency['referenceNumber']?.toString() ?? 'N/A';
    final description = emergency['description']?.toString() ?? '';

    final submissionSource =
        emergency['submissionSource']?.toString() ?? 'ONLINE';

    final isOffline = submissionSource == 'OFFLINE_SYNC';
    final statusColor = _statusColor(status);

    final date = _formatDate(
      emergency['occurredAt'] ?? emergency['createdAt'],
    );

    return Card(
      color: AppTheme.surface,
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppTheme.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                  AppTheme.blue.withValues(alpha: 0.10),
                  child: Icon(
                    _typeIcon(type),
                    color: AppTheme.blue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _formatLabel(type),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppTheme.textDark,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _formatLabel(status),
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Reference: $reference',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppTheme.navy,
              ),
            ),
            if (isOffline) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.blue.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.cloud_sync_rounded,
                      size: 15,
                      color: AppTheme.blue,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Offline Synced',
                      style: TextStyle(
                        color: AppTheme.blue,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _offlineInfo(emergency),
            ],
            if (description.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 15,
                  color: AppTheme.textMuted,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    date,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text(
          'Emergency History',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Consumer<EmergencyHistoryProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && provider.emergencies.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (provider.errorMessage != null &&
              provider.emergencies.isEmpty) {
            return _ErrorView(
              message: provider.errorMessage!,
              onRetry: provider.refresh,
            );
          }

          if (provider.emergencies.isEmpty) {
            return RefreshIndicator(
              onRefresh: provider.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 140),
                  Icon(
                    Icons.history_rounded,
                    size: 70,
                    color: AppTheme.textMuted,
                  ),
                  SizedBox(height: 16),
                  Center(
                    child: Text(
                      'No emergency requests yet',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textDark,
                      ),
                    ),
                  ),
                  SizedBox(height: 8),
                  Center(
                    child: Text(
                      'Your submitted requests will appear here.',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          final hasMore =
              provider.currentPage < provider.totalPages;

          return RefreshIndicator(
            onRefresh: provider.refresh,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: provider.emergencies.length +
                  (hasMore || provider.errorMessage != null ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= provider.emergencies.length) {
                  if (provider.errorMessage != null &&
                      !provider.isLoadingMore) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Column(
                        children: [
                          const Text(
                            'Could not load more records.',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: () =>
                                provider.fetchHistory(loadMore: true),
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    );
                  }

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: provider.isLoadingMore
                          ? const CircularProgressIndicator()
                          : OutlinedButton(
                        onPressed: () =>
                            provider.fetchHistory(loadMore: true),
                        child: const Text('Load more'),
                      ),
                    ),
                  );
                }

                return _emergencyCard(provider.emergencies[index]);
              },
            ),
          );
        },
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({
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
            const Icon(
              Icons.cloud_off_rounded,
              size: 55,
              color: AppTheme.textMuted,
            ),
            const SizedBox(height: 12),
            const Text(
              'Could not load emergency history',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 8),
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

