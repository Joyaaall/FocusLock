import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lock/main.dart';
import 'package:focus_lock/models/task.dart';
import 'package:focus_lock/providers/task_provider.dart';
import 'package:focus_lock/screens/home_screen.dart';
import 'package:focus_lock/services/local_task_repository.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('focus_lock/notifications'), (_) async => null);
    root = await Directory(Platform.environment['TMPDIR'] ?? Directory.systemTemp.path)
        .createTemp('bootstrap-test-');
    await LocalTaskRepository(root).saveTasks([Task(id: 'saved', title: 'Saved offline task')]);
  });
  tearDown(() async => root.delete(recursive: true));

  testWidgets('real bootstrap loads existing local tasks without auth', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(LocalFocusLock(directoryResolver: () => SynchronousFuture(root)));
      final tasks = tester.element(find.byType(HomeScreen)).read<TaskProvider>();
      await tasks.loadTasks();
    });
    await tester.pumpAndSettle();
    expect(find.text('Saved offline task'), findsOneWidget);
    expect(find.text('On-device only'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
