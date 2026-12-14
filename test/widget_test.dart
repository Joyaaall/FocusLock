import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lock/app.dart';
import 'package:focus_lock/models/task.dart';
import 'package:focus_lock/providers/task_provider.dart';
import 'package:provider/provider.dart';

class ScreenTasks extends ChangeNotifier implements TaskProvider {
  @override
  List<Task> get tasks => [];
  @override
  List<Task> get pendingTasks => [];
  @override
  List<Task> get completedTasks => [];
  @override
  bool get isLoading => false;
  @override
  String? get error => null;
  @override
  int get completedToday => 0;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('starts at local tasks without authentication or networking',
      (tester) async {
    await tester.pumpWidget(ChangeNotifierProvider<TaskProvider>(
      create: (_) => ScreenTasks(),
      child: const FocusLockApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('My tasks'), findsOneWidget);
    expect(find.text('On-device only'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
    expect(find.text('Add task'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
