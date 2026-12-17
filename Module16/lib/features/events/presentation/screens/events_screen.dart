import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/loading_shimmer.dart';
import '../../../../shared/widgets/role_badge.dart';
import '../../../auth/auth_provider.dart';
import '../../domain/entities/campus_event.dart';
import '../providers/event_provider.dart';

class EventsScreen extends ConsumerWidget {
  const EventsScreen({super.key});

  Future<void> _handleRsvp(
    BuildContext context,
    WidgetRef ref,
    CampusEvent event,
  ) async {
    try {
      final msg =
          await ref.read(eventListProvider.notifier).rsvpEvent(event.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    CampusEvent event,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Event'),
        content: Text('Delete "${event.title}"? This cannot be undone.'),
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
        await ref.read(eventListProvider.notifier).deleteEvent(event.id);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('"${event.title}" deleted.')),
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
    final state = ref.watch(eventListProvider);
    final user = ref.watch(currentUserProvider);
    final canManage = user?.canManageEvents ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Campus Events'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: RoleBadge(user: user)),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(eventListProvider.notifier).fetchEvents(),
        child: Builder(
          builder: (context) {
            if (state.isLoading) return const LoadingShimmer();

            if (state.error != null && state.items.isEmpty) {
              return EmptyState(
                icon: Icons.cloud_off,
                title: 'Could not load events',
                subtitle: state.error!,
                action: TextButton(
                  onPressed: () =>
                      ref.read(eventListProvider.notifier).fetchEvents(),
                  child: const Text('Retry'),
                ),
              );
            }

            if (state.items.isEmpty) {
              return EmptyState(
                icon: Icons.event_outlined,
                title: 'No events scheduled yet',
                subtitle: canManage
                    ? 'Tap "New Event" to schedule a campus event.'
                    : 'Upcoming campus events will appear here.',
              );
            }

            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
              itemCount: state.items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (ctx, i) {
                final event = state.items[i];
                final isBusy = state.rsvpingIds.contains(event.id);
                return _EventCard(
                  event: event,
                  canManage: canManage,
                  isRsvping: isBusy,
                  onRsvp: () => _handleRsvp(ctx, ref, event),
                  onEdit: () => context.push('/events/${event.id}/edit'),
                  onDelete: () => _confirmDelete(ctx, ref, event),
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/events/create'),
              icon: const Icon(Icons.event_available),
              label: const Text('New Event'),
            )
          : null,
    );
  }
}

class _EventCard extends StatelessWidget {
  final CampusEvent event;
  final bool canManage;
  final bool isRsvping;
  final VoidCallback onRsvp;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _EventCard({
    required this.event,
    required this.canManage,
    required this.isRsvping,
    required this.onRsvp,
    required this.onEdit,
    required this.onDelete,
  });

  String _shortTime(String t) => t.length >= 5 ? t.substring(0, 5) : t;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final canRsvp = !event.hasRsvped &&
        !event.isFull &&
        !event.isDeadlinePassed &&
        event.status != 'cancelled' &&
        event.status != 'past';

    String rsvpLabel = 'RSVP';
    IconData rsvpIcon = Icons.how_to_reg_outlined;
    if (event.hasRsvped) {
      rsvpLabel = 'RSVPed';
      rsvpIcon = Icons.check_circle_outline;
    } else if (event.isFull) {
      rsvpLabel = 'Full';
      rsvpIcon = Icons.block;
    } else if (event.isDeadlinePassed) {
      rsvpLabel = 'Closed';
      rsvpIcon = Icons.lock_clock_outlined;
    }

    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    event.category,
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
                    color: event.isFree
                        ? Colors.green.shade50
                        : Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    event.isFree ? 'FREE' : 'PAID',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: event.isFree
                          ? Colors.green.shade800
                          : Colors.amber.shade900,
                    ),
                  ),
                ),
                const Spacer(),
                if (canManage) ...[
                  IconButton(
                    tooltip: 'Edit event',
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    visualDensity: VisualDensity.compact,
                    onPressed: onEdit,
                  ),
                  IconButton(
                    tooltip: 'Delete event',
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
              event.title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(event.description),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _meta(
                  Icons.calendar_today_outlined,
                  '${event.date} · ${_shortTime(event.timeStart)}–${_shortTime(event.timeEnd)}',
                ),
                _meta(Icons.location_on_outlined, event.location),
                _meta(
                  Icons.people_outline,
                  '${event.rsvpCount}/${event.capacity} (${event.seatsAvailable} left)',
                ),
                if (event.registrationDeadline != null)
                  _meta(
                    Icons.schedule,
                    'RSVP by ${event.registrationDeadline}',
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (event.organizerName != null)
                  Expanded(
                    child: Text(
                      'Organizer: ${event.organizerName}',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: Colors.grey),
                      overflow: TextOverflow.ellipsis,
                    ),
                  )
                else
                  const Spacer(),
                FilledButton.icon(
                  onPressed: (canRsvp && !isRsvping) ? onRsvp : null,
                  icon: isRsvping
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(rsvpIcon, size: 18),
                  label: Text(rsvpLabel),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _meta(IconData icon, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Colors.grey.shade700),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 12)),
        ],
      );
}
