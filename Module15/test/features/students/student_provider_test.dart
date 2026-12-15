import 'package:campus_connect/core/errors/app_exception.dart';
import 'package:campus_connect/features/students/domain/entities/student.dart';
import 'package:campus_connect/features/students/domain/repositories/student_repository.dart';
import 'package:campus_connect/features/students/presentation/providers/student_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeStudentRepository implements StudentRepository {
  bool failNextDelete = false;
  final List<Student> page1;
  final List<Student> page2;

  _FakeStudentRepository({required this.page1, this.page2 = const []});

  @override
  Future<({List<Student> students, int total, int lastPage})> getStudents({
    int page = 1,
    String? search,
  }) async {
    final all = [...page1, ...page2];
    if (search != null && search.isNotEmpty) {
      final filtered = all
          .where((s) => s.name.toLowerCase().contains(search.toLowerCase()))
          .toList();
      return (students: filtered, total: filtered.length, lastPage: 1);
    }
    if (page == 2) {
      return (students: page2, total: all.length, lastPage: 2);
    }
    return (
      students: page1,
      total: all.length,
      lastPage: page2.isEmpty ? 1 : 2,
    );
  }

  @override
  Future<Student> getStudent(int id) async =>
      [...page1, ...page2].firstWhere((s) => s.id == id);

  @override
  Future<Student> createStudent(Map<String, dynamic> data) async => Student(
        id: 99,
        name: data['name'] as String,
        email: data['email'] as String,
        course: data['course'] as String,
        yearLevel: data['year_level'] as int,
        studentNumber: data['student_number'] as String?,
        createdAt: DateTime(2026, 1, 1),
      );

  @override
  Future<Student> updateStudent(int id, Map<String, dynamic> data) async =>
      Student(
        id: id,
        name: data['name'] as String,
        email: data['email'] as String,
        course: data['course'] as String,
        yearLevel: data['year_level'] as int,
        studentNumber: data['student_number'] as String?,
        createdAt: DateTime(2026, 1, 1),
      );

  @override
  Future<void> deleteStudent(int id) async {
    if (failNextDelete) {
      failNextDelete = false;
      throw const NetworkException('Offline');
    }
  }
}

void main() {
  final s1 = Student(
    id: 1,
    name: 'Juan dela Cruz',
    email: 'juan@nemsu.edu.ph',
    course: 'BSCS',
    yearLevel: 2,
    createdAt: DateTime(2025, 1, 10),
  );
  final s2 = Student(
    id: 2,
    name: 'Maria Santos',
    email: 'maria@nemsu.edu.ph',
    course: 'BSIT',
    yearLevel: 3,
    createdAt: DateTime(2025, 1, 11),
  );

  ProviderContainer makeContainer(_FakeStudentRepository repo) {
    final container = ProviderContainer(
      overrides: [studentRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('loads page 1, appends page 2, and filters by search', () async {
    final repo = _FakeStudentRepository(page1: [s1], page2: [s2]);
    final container = makeContainer(repo);

    final sub = container.listen(studentListProvider, (_, __) {});
    addTearDown(sub.close);

    await container.read(studentListProvider.notifier).fetchStudents();
    expect(container.read(studentListProvider).students.length, 1);
    expect(container.read(studentListProvider).hasMore, true);

    await container.read(studentListProvider.notifier).loadMore();
    expect(container.read(studentListProvider).students.length, 2);
    expect(container.read(studentListProvider).hasMore, false);

    await container
        .read(studentListProvider.notifier)
        .fetchStudents(search: 'maria');
    expect(container.read(studentListProvider).students.single.id, 2);
  });

  test('create prepends, update replaces, delete rolls back on error',
      () async {
    final repo = _FakeStudentRepository(page1: [s1], page2: [s2]);
    final container = makeContainer(repo);

    final sub = container.listen(studentListProvider, (_, __) {});
    addTearDown(sub.close);

    await container.read(studentListProvider.notifier).fetchStudents();
    expect(container.read(studentListProvider).total, 2);

    await container.read(studentListProvider.notifier).createStudent({
      'name': 'Ana Lim',
      'email': 'ana@nemsu.edu.ph',
      'course': 'BSIS',
      'year_level': 1,
      'student_number': null,
    });
    expect(container.read(studentListProvider).students.first.id, 99);
    expect(container.read(studentListProvider).total, 3);

    await container.read(studentListProvider.notifier).updateStudent(1, {
      'name': 'Juan Updated',
      'email': 'juan@nemsu.edu.ph',
      'course': 'BSCS',
      'year_level': 3,
      'student_number': null,
    });
    expect(
      container
          .read(studentListProvider)
          .students
          .firstWhere((s) => s.id == 1)
          .name,
      'Juan Updated',
    );

    // Failed delete restores both students and exact total count.
    repo.failNextDelete = true;
    await expectLater(
      container.read(studentListProvider.notifier).deleteStudent(1),
      throwsA(isA<NetworkException>()),
    );
    expect(container.read(studentListProvider).students.any((s) => s.id == 1),
        true);
    expect(container.read(studentListProvider).total, 3);
  });
}
