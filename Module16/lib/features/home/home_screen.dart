import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/widgets/role_badge.dart';
import '../announcements/presentation/providers/announcement_provider.dart';
import '../auth/auth_provider.dart';
import '../events/presentation/providers/event_provider.dart';
import '../students/presentation/providers/student_provider.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _confirmLogout(BuildContext ctx, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Log Out'),
        content: const Text('Sign out of CampusConnect?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(authStateProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final announcementsState = ref.watch(announcementListProvider);
    final eventsState = ref.watch(eventListProvider);
    final studentsState = ref.watch(studentListProvider);
    final colors = Theme.of(context).colorScheme;

    final canManageAnnouncements = user?.canManageAnnouncements ?? false;
    final canManageEvents = user?.canManageEvents ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('CampusConnect'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Center(child: RoleBadge(user: user)),
          ),
          IconButton(
            tooltip: 'Log Out',
            icon: const Icon(Icons.logout),
            onPressed: () => _confirmLogout(context, ref),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            ref.read(announcementListProvider.notifier).fetchAnnouncements(),
            ref.read(eventListProvider.notifier).fetchEvents(),
            ref.read(studentListProvider.notifier).fetchStudents(),
          ]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            // Role-aware Welcome Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [colors.primary, colors.primaryContainer],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome back,',
                    style: TextStyle(
                      color: colors.onPrimary.withValues(alpha: 0.9),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user?.name ?? 'CampusConnect User',
                    style: TextStyle(
                      color: colors.onPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    [
                      if (user != null) '${user.roleLabel} Account',
                      if (user?.email != null && user!.email.isNotEmpty)
                        user.email,
                      if (user?.studentId != null &&
                          user!.studentId!.isNotEmpty)
                        'ID: ${user.studentId}',
                    ].join(' · '),
                    style: TextStyle(
                      color: colors.onPrimary.withValues(alpha: 0.9),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Live Stats Row
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.campaign_outlined,
                    label: 'Notices',
                    value: '${announcementsState.items.length}',
                    onTap: () => context.go('/announcements'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    icon: Icons.event_outlined,
                    label: 'Events',
                    value: '${eventsState.items.length}',
                    onTap: () => context.go('/events'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    icon: Icons.school_outlined,
                    label: 'Students',
                    value: '${studentsState.total}',
                    onTap: () => context.go('/students'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Role-Gated Quick Actions
            Text(
              'Quick Actions',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (canManageAnnouncements)
                  FilledButton.icon(
                    onPressed: () => context.push('/announcements/create'),
                    icon: const Icon(Icons.campaign_outlined, size: 18),
                    label: const Text('New Announcement'),
                  ),
                if (canManageEvents)
                  FilledButton.icon(
                    onPressed: () => context.push('/events/create'),
                    icon: const Icon(Icons.event_available, size: 18),
                    label: const Text('New Event'),
                  ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/events'),
                  icon: const Icon(Icons.how_to_reg_outlined, size: 18),
                  label: const Text('Browse Events & RSVP'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/announcements'),
                  icon: const Icon(Icons.newspaper_outlined, size: 18),
                  label: const Text('Read Announcements'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/assistant'),
                  icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                  label: const Text('Ask Campus AI'),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // Latest Announcements Preview
            _SectionHeader(
              title: 'Latest Announcements',
              onSeeAll: () => context.go('/announcements'),
            ),
            const SizedBox(height: 8),
            if (announcementsState.isLoading)
              const LinearProgressIndicator()
            else if (announcementsState.items.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('No active announcements right now.'),
                ),
              )
            else
              ...announcementsState.items.take(2).map(
                    (a) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Icon(
                          a.isPinned
                              ? Icons.push_pin
                              : Icons.campaign_outlined,
                          color: colors.primary,
                        ),
                        title: Text(
                          a.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${a.category} · ${a.body}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => context.go('/announcements'),
                      ),
                    ),
                  ),
            const SizedBox(height: 16),

            // Upcoming Events Preview
            _SectionHeader(
              title: 'Upcoming Events',
              onSeeAll: () => context.go('/events'),
            ),
            const SizedBox(height: 8),
            if (eventsState.isLoading)
              const LinearProgressIndicator()
            else if (eventsState.items.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('No upcoming events scheduled right now.'),
                ),
              )
            else
              ...eventsState.items.take(2).map(
                    (e) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Icon(
                          Icons.event_outlined,
                          color: colors.primary,
                        ),
                        title: Text(
                          e.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${e.date} · ${e.location} · ${e.seatsAvailable} seats left',
                        ),
                        trailing: e.hasRsvped
                            ? const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                              )
                            : const Icon(Icons.chevron_right),
                        onTap: () => context.go('/events'),
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          child: Column(
            children: [
              Icon(icon, color: colors.primary),
              const SizedBox(height: 6),
              Text(
                value,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback onSeeAll;

  const _SectionHeader({required this.title, required this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const Spacer(),
        TextButton(onPressed: onSeeAll, child: const Text('See all')),
      ],
    );
  }
}
