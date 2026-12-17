import 'package:campus_connect/features/auth/auth_user.dart';
import 'package:campus_connect/features/events/data/datasources/event_remote_ds.dart';
import 'package:campus_connect/features/events/domain/entities/campus_event.dart';
import 'package:campus_connect/features/events/presentation/providers/event_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeEventDs extends EventRemoteDataSource {
  final List<CampusEvent> store = [
    const CampusEvent(
      id: 1,
      title: 'IT Summit',
      description: 'AI talks',
      location: 'Auditorium',
      date: '2027-01-16',
      timeStart: '09:00:00',
      timeEnd: '17:00:00',
      category: 'Academic',
      status: 'upcoming',
      capacity: 100,
      rsvpCount: 10,
      seatsAvailable: 90,
      isFull: false,
      isFree: true,
      hasRsvped: false,
    ),
  ];

  @override
  Future<List<CampusEvent>> getEvents() async => List.of(store);

  @override
  Future<CampusEvent> createEvent(Map<String, dynamic> data) async =>
      CampusEvent(
        id: 2,
        title: data['title'] as String,
        description: data['description'] as String,
        location: data['location'] as String,
        date: data['date'] as String,
        timeStart: data['time_start'] as String,
        timeEnd: data['time_end'] as String,
        category: data['category'] as String,
        status: 'upcoming',
        capacity: data['capacity'] as int,
        rsvpCount: 0,
        seatsAvailable: data['capacity'] as int,
        isFull: false,
        isFree: data['is_free'] != false,
        hasRsvped: false,
      );

  @override
  Future<String> rsvpEvent(int id) async => 'RSVP confirmed!';

  @override
  Future<void> deleteEvent(int id) async {
    store.removeWhere((e) => e.id == id);
  }
}

void main() {
  test('Admin and Faculty can manage events; Students cannot', () {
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

    expect(admin.canManageEvents, true);
    expect(faculty.canManageEvents, true);
    expect(student.canManageEvents, false);
  });

  test('EventListNotifier supports fetch, create, RSVP state update, and delete',
      () async {
    final container = ProviderContainer(
      overrides: [
        eventRemoteDsProvider.overrideWithValue(_FakeEventDs()),
      ],
    );
    addTearDown(container.dispose);

    final sub = container.listen(eventListProvider, (_, __) {});
    addTearDown(sub.close);

    await container.read(eventListProvider.notifier).fetchEvents();
    expect(container.read(eventListProvider).items.single.hasRsvped, false);

    final msg = await container.read(eventListProvider.notifier).rsvpEvent(1);
    expect(msg, 'RSVP confirmed!');
    final afterRsvp = container.read(eventListProvider).items.single;
    expect(afterRsvp.hasRsvped, true);
    expect(afterRsvp.rsvpCount, 11);
    expect(afterRsvp.seatsAvailable, 89);

    await container.read(eventListProvider.notifier).createEvent({
      'title': 'Job Fair',
      'description': 'Meet recruiters',
      'location': 'Student Center',
      'date': '2027-02-01',
      'time_start': '09:00:00',
      'time_end': '16:00:00',
      'category': 'Career',
      'capacity': 200,
      'is_free': true,
    });
    expect(container.read(eventListProvider).items.length, 2);

    await container.read(eventListProvider.notifier).deleteEvent(2);
    expect(container.read(eventListProvider).items.length, 1);
  });
}
