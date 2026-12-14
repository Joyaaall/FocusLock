import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lock/models/task.dart';
import 'package:focus_lock/providers/task_provider.dart';
import 'package:focus_lock/screens/add_task_screen.dart';
import 'package:provider/provider.dart';

class SavingTasks extends ChangeNotifier implements TaskProvider {
  final pending = Completer<void>();
  final added = <Task>[];
  @override
  Future<void> addTask(Task task) {
    added.add(task);
    return pending.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('failed local save stays on form and offers retry',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final tasks = SavingTasks();
    await tester.pumpWidget(ChangeNotifierProvider<TaskProvider>.value(
      value: tasks,
      child: const MaterialApp(home: AddTaskScreen()),
    ));
    await tester.enterText(find.byType(TextFormField).first, 'Clear desk');
    final create = find.widgetWithText(FilledButton, 'Create task');
    await tester.tap(create);
    await tester.pump();
    tasks.pending.completeError(StateError('disk full'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
        find.text(
            'Could not save task on this phone. Free some space and try again.'),
        findsOneWidget);
    expect(find.text('Clear desk'), findsOneWidget);
    expect(
        tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
        isNotNull);
    tasks.dispose();
  });

  testWidgets('disables create while the local save is pending',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final tasks = SavingTasks();
    await tester.pumpWidget(ChangeNotifierProvider<TaskProvider>.value(
      value: tasks,
      child: const MaterialApp(home: AddTaskScreen()),
    ));
    await tester.enterText(find.byType(TextFormField).first, 'Clear desk');
    final create = find.widgetWithText(FilledButton, 'Create task');
    await tester.scrollUntilVisible(create, 300,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(create);
    await tester.pump();
    expect(tasks.added, hasLength(1));
    expect(
        tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
        isNull);
    tasks.pending.complete();
    await tester.pumpAndSettle();
    tasks.dispose();
  });
}
