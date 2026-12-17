import 'package:campus_connect/features/announcements/data/datasources/announcement_remote_ds.dart';
import 'package:campus_connect/features/announcements/domain/entities/announcement.dart';
import 'package:campus_connect/features/announcements/presentation/providers/announcement_provider.dart';
import 'package:campus_connect/features/auth/auth_user.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAnnouncementDs extends AnnouncementRemoteDataSource {
  final List<CampusAnnouncement> store = [
    CampusAnnouncement(
      id: 1,
      title: 'Enrollment Open',
      body: 'Register before Friday.',
      category: 'Academic',
      priority: 'high',
      isPinned: true,
      createdAt: DateTime(2026, 12, 1),
    ),
  ];

  @override
  Future<List<CampusAnnouncement>> getAnnouncements({String? category}) async =>
      category == null
          ? List.of(store)
          : store.where((a) => a.category == category).toList();

  @override
  Future<CampusAnnouncement> createAnnouncement(
    Map<String, dynamic> data,
  ) async =>
      CampusAnnouncement(
        id: 2,
        title: data['title'] as String,
        body: data['body'] as String,
        category: data['category'] as String,
        priority: (data['priority'] ?? 'medium') as String,
        isPinned: data['is_pinned'] == true,
        createdAt: DateTime(2026, 12, 17),
      );

  @override
  Future<CampusAnnouncement> updateAnnouncement(
    int id,
    Map<String, dynamic> data,
  ) async =>
      CampusAnnouncement(
        id: id,
        title: data['title'] as String,
        body: data['body'] as String,
        category: data['category'] as String,
        priority: (data['priority'] ?? 'medium') as String,
        isPinned: data['is_pinned'] == true,
        createdAt: DateTime(2026, 12, 1),
      );

  @override
  Future<void> deleteAnnouncement(int id) async {
    store.removeWhere((a) => a.id == id);
  }
}

void main() {
  test('only Admin has canManageAnnouncements permission', () {
    const admin = AuthUser(
      id: 1,
      name: 'Admin',
      email: 'admin@university.edu',
      role: 'admin',
    );
    const faculty = AuthUser(
      id: 2,
      name: 'Prof',
      email: 'prof@university.edu',
      role: 'faculty',
    );
    const student = AuthUser(
      id: 3,
      name: 'Juan',
      email: 'student@university.edu',
      role: 'student',
    );

    expect(admin.canManageAnnouncements, true);
    expect(faculty.canManageAnnouncements, false);
    expect(student.canManageAnnouncements, false);
  });

  test('AnnouncementListNotifier supports fetch, create, update, and delete',
      () async {
    final container = ProviderContainer(
      overrides: [
        announcementRemoteDsProvider.overrideWithValue(_FakeAnnouncementDs()),
      ],
    );
    addTearDown(container.dispose);

    final sub = container.listen(announcementListProvider, (_, __) {});
    addTearDown(sub.close);

    await container.read(announcementListProvider.notifier).fetchAnnouncements();
    expect(container.read(announcementListProvider).items.length, 1);

    await container.read(announcementListProvider.notifier).createAnnouncement({
      'title': 'WiFi Upgrade',
      'body': 'Faster campus WiFi.',
      'category': 'IT Services',
      'priority': 'medium',
      'is_pinned': false,
    });
    expect(container.read(announcementListProvider).items.length, 2);

    await container
        .read(announcementListProvider.notifier)
        .updateAnnouncement(2, {
      'title': 'WiFi Upgrade Complete',
      'body': 'Live now.',
      'category': 'IT Services',
      'priority': 'low',
      'is_pinned': false,
    });
    expect(
      container
          .read(announcementListProvider)
          .items
          .firstWhere((a) => a.id == 2)
          .title,
      'WiFi Upgrade Complete',
    );

    await container
        .read(announcementListProvider.notifier)
        .deleteAnnouncement(2);
    expect(container.read(announcementListProvider).items.length, 1);
  });
}
