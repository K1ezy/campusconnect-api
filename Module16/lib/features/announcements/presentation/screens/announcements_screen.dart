import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/loading_shimmer.dart';
import '../../../../shared/widgets/role_badge.dart';
import '../../../auth/auth_provider.dart';
import '../../domain/entities/announcement.dart';
import '../providers/announcement_provider.dart';

class AnnouncementsScreen extends ConsumerWidget {
  const AnnouncementsScreen({super.key});

  static const _categories = [
    'All',
    'Academic',
    'Events',
    'IT Services',
    'Financial Aid',
    'General',
  ];

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    CampusAnnouncement item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Announcement'),
        content: Text('Delete "${item.title}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      try {
        await ref
            .read(announcementListProvider.notifier)
            .deleteAnnouncement(item.id);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('"${item.title}" deleted.')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(announcementListProvider);
    final user = ref.watch(currentUserProvider);
    final canManage = user?.canManageAnnouncements ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Announcements'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: RoleBadge(user: user)),
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              children: _categories.map((cat) {
                final isAll = cat == 'All';
                final selected = isAll
                    ? state.selectedCategory == null
                    : state.selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(cat),
                    selected: selected,
                    onSelected: (_) {
                      ref
                          .read(announcementListProvider.notifier)
                          .fetchAnnouncements(
                            category: isAll ? null : cat,
                            clearFilter: isAll,
                          );
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref
                  .read(announcementListProvider.notifier)
                  .fetchAnnouncements(),
              child: Builder(
                builder: (context) {
                  if (state.isLoading) return const LoadingShimmer();

                  if (state.error != null && state.items.isEmpty) {
                    return EmptyState(
                      icon: Icons.cloud_off,
                      title: 'Could not load announcements',
                      subtitle: state.error!,
                      action: TextButton(
                        onPressed: () => ref
                            .read(announcementListProvider.notifier)
                            .fetchAnnouncements(),
                        child: const Text('Retry'),
                      ),
                    );
                  }

                  if (state.items.isEmpty) {
                    return EmptyState(
                      icon: Icons.campaign_outlined,
                      title: 'No announcements yet',
                      subtitle: canManage
                          ? 'Tap "New Announcement" to publish the first notice.'
                          : 'Official campus notices will appear here.',
                    );
                  }

                  return ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                    itemCount: state.items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (ctx, i) {
                      final item = state.items[i];
                      return _AnnouncementCard(
                        item: item,
                        canManage: canManage,
                        onEdit: () =>
                            context.push('/announcements/${item.id}/edit'),
                        onDelete: () => _confirmDelete(ctx, ref, item),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/announcements/create'),
              icon: const Icon(Icons.campaign_outlined),
              label: const Text('New Announcement'),
            )
          : null,
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  final CampusAnnouncement item;
  final bool canManage;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _AnnouncementCard({
    required this.item,
    required this.canManage,
    required this.onEdit,
    required this.onDelete,
  });

  Color _priorityColor(String priority) => switch (priority) {
        'high' => Colors.red.shade700,
        'low' => Colors.green.shade700,
        _ => Colors.orange.shade800,
      };

  @override
  Widget build(BuildContext context) {
    final pColor = _priorityColor(item.priority);
    final colors = Theme.of(context).colorScheme;

    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (item.isPinned) ...[
                  Icon(Icons.push_pin, size: 16, color: colors.primary),
                  const SizedBox(width: 6),
                ],
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    item.category,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: pColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    item.priority.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: pColor,
                    ),
                  ),
                ),
                const Spacer(),
                if (canManage) ...[
                  IconButton(
                    tooltip: 'Edit announcement',
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    visualDensity: VisualDensity.compact,
                    onPressed: onEdit,
                  ),
                  IconButton(
                    tooltip: 'Delete announcement',
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 20,
                      color: Colors.red,
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: onDelete,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              item.title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              item.body,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            Text(
              [
                if (item.authorName != null) 'Posted by ${item.authorName}',
                '${item.createdAt.year}-${item.createdAt.month.toString().padLeft(2, '0')}-${item.createdAt.day.toString().padLeft(2, '0')}',
              ].join(' · '),
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
