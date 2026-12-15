import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'app/app.dart';
import 'features/students/data/models/student_model.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Hive offline cache setup ──
  await Hive.initFlutter();
  Hive.registerAdapter(StudentModelAdapter());
  await Hive.openBox<StudentModel>('students_cache');

  runApp(
    const ProviderScope(child: CampusConnectApp()),
  );
}
