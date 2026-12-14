import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lock/models/task.dart';
import 'package:focus_lock/providers/task_provider.dart';
import 'package:focus_lock/screens/history_screen.dart';
import 'package:focus_lock/services/local_task_repository.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late TaskProvider tasks;
  final image = File('assets/focuslock_icon_1024.png').absolute;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('focus_lock/notifications'), (_) async => null);
    root = await Directory(Platform.environment['TMPDIR'] ?? Directory.systemTemp.path)
        .createTemp('history-widget-test-');
    final repository = LocalTaskRepository(root);
    await repository.saveTasks([
      Task(id: 'photo', title: 'Desk cleaned', completed: true, proofImagePath: image.path),
      Task(id: 'manual', title: 'Books sorted', verificationType: 'Manual', completed: true),
    ]);
    tasks = TaskProvider(repository);
    await tasks.loadTasks();
  });
  tearDown(() async {
    tasks.dispose();
    await root.delete(recursive: true);
  });

  testWidgets('reopened history uses a local file and opens the full proof', (tester) async {
    await tester.pumpWidget(ChangeNotifierProvider<TaskProvider>.value(
      value: tasks,
      child: const MaterialApp(home: HistoryScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Desk cleaned'), findsOneWidget);
    expect(find.text('Photo saved · self-confirmed'), findsOneWidget);
    expect(find.text('Manually confirmed'), findsOneWidget);
    expect(tester.widget<Image>(find.byType(Image).first).image, isA<FileImage>());
    await tester.tap(find.text('Desk cleaned'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    final fullImage = tester.widget<Image>(find.descendant(of: find.byType(AlertDialog), matching: find.byType(Image)));
    expect((fullImage.image as FileImage).file.path, image.path);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
