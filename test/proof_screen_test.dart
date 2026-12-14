import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lock/models/task.dart';
import 'package:focus_lock/providers/focus_provider.dart';
import 'package:focus_lock/providers/task_provider.dart';
import 'package:focus_lock/screens/proof_screen.dart';
import 'package:focus_lock/services/camera_service.dart';
import 'package:focus_lock/services/local_task_repository.dart';
import 'package:focus_lock/services/photo_store.dart';
import 'package:provider/provider.dart';

class TestCamera extends CameraService {
  File? result;
  Object? failure;
  int captures = 0;
  @override
  Future<File?> takePhoto() async {
    captures++;
    if (failure != null) throw failure!;
    return result;
  }
}

class AbandonedCamera extends TestCamera {
  final File abandonedPhoto;
  int recoveries = 0;
  AbandonedCamera(this.abandonedPhoto);

  // Deliberately retained on this fixture as a tripwire: opening another task
  // must never consume an unassociated result from a previous camera session.
  Future<File?> recoverPhoto() async {
    recoveries++;
    return abandonedPhoto;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late LocalTaskRepository repository;
  late TaskProvider tasks;
  late PhotoStore photos;
  late TestCamera camera;
  late Task task;
  late FocusProvider focus;

  setUp(() async {
    for (final name in ['focus_lock/notifications', 'focus_lock/app_blocker']) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(name), (_) async => true);
    }
    root = await Directory(
            Platform.environment['TMPDIR'] ?? Directory.systemTemp.path)
        .createTemp('offline-proof-test-');
    repository = LocalTaskRepository(root);
    photos = PhotoStore(root);
    tasks = TaskProvider(repository, photos: photos);
    await tasks.loadTasks();
    task = Task(id: 'desk', title: 'Clear desk');
    await tasks.addTask(task);
    camera = TestCamera();
    focus = FocusProvider();
  });

  tearDown(() async {
    tasks.dispose();
    focus.dispose();
    await root.delete(recursive: true);
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<TaskProvider>.value(value: tasks),
        ChangeNotifierProvider<FocusProvider>.value(value: focus),
        Provider<PhotoStore>.value(value: photos),
      ],
      child: MaterialApp(home: ProofScreen(task: task, camera: camera)),
    ));
    await tester.pumpAndSettle();
  }

  for (final verification in ['Photo', 'Manual']) {
    testWidgets(
        'opening a different $verification task ignores abandoned photo',
        (tester) async {
      final abandoned = File('assets/focuslock_icon_1024.png');
      final lostCamera = AbandonedCamera(abandoned);
      camera = lostCamera;
      task = Task(
          id: 'other', title: 'Different task', verificationType: verification);
      await tester.runAsync(() => tasks.addTask(task));
      await open(tester);
      expect(lostCamera.recoveries, 0);
      expect(camera.captures, 0);
      if (verification == 'Photo') {
        expect(find.text('No photo yet'), findsOneWidget);
        await tester.tap(find.text('Confirm Completion'));
        await tester.pumpAndSettle();
        expect(find.text('Take a proof photo first.'), findsOneWidget);
        expect(tasks.completedTasks, isEmpty);
        camera.result = File('assets/focuslock_icon_1024.png');
        await tester.tap(find.text('Take Photo'));
        await tester.pumpAndSettle();
        expect(camera.captures, 1);
        expect(find.text('Retake Photo'), findsOneWidget);
      }
      await tester.runAsync(() async {
        await tester.tap(find.text('Confirm Completion'));
        final deadline = Stopwatch()..start();
        while (tasks.completedTasks.isEmpty &&
            deadline.elapsed < const Duration(seconds: 5)) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
      expect(tasks.completedTasks.single.id, 'other');
      expect(tasks.pendingTasks.single.id, 'desk');
      expect(lostCamera.recoveries, 0);
      expect(camera.captures, verification == 'Photo' ? 1 : 0);
      final completed = tasks.completedTasks.single;
      if (verification == 'Manual') {
        expect(completed.proofImagePath, isNull);
      } else {
        expect(completed.proofImagePath, isNot(abandoned.path));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('camera cancellation keeps the task pending', (tester) async {
    await open(tester);
    await tester.tap(find.text('Take Photo'));
    await tester.pumpAndSettle();
    expect(find.text('No photo yet'), findsOneWidget);
    expect(tasks.completedTasks, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('camera failure is recoverable without completing the task',
      (tester) async {
    camera.failure = StateError('camera denied');
    await open(tester);
    await tester.tap(find.text('Take Photo'));
    await tester.pumpAndSettle();
    expect(find.text('Camera unavailable. Check camera access and try again.'),
        findsOneWidget);
    expect(tasks.completedTasks, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('photo completion persists a private copy and can be reopened',
      (tester) async {
    // The real camera is covered on-device; this is an explicitly injected fixture.
    camera.result = File('assets/focuslock_icon_1024.png');
    await open(tester);
    await tester.tap(find.text('Take Photo'));
    await tester.pumpAndSettle();
    expect(find.text('Retake Photo'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Confirm Completion'));
      final deadline = Stopwatch()..start();
      while (tasks.completedTasks.isEmpty &&
          deadline.elapsed < const Duration(seconds: 5)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(tasks.completedTasks, hasLength(1));
    final path = tasks.completedTasks.single.proofImagePath!;
    expect(path, isNot(camera.result!.path));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    await tester.runAsync(() async {
      await FileImage(camera.result!).evict();
      final reopened = await LocalTaskRepository(root).loadTasks();
      expect(reopened.single.completed, isTrue);
      expect(reopened.single.proofImagePath, path);
      expect(await File(path).exists(), isTrue);
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('requires photo and labels completion as self-confirmed, not AI',
      (tester) async {
    await open(tester);
    expect(find.textContaining('not AI'), findsOneWidget);
    await tester.ensureVisible(find.text('Confirm Completion'));
    await tester.tap(find.text('Confirm Completion'));
    await tester.pumpAndSettle();
    expect(find.text('Take a proof photo first.'), findsOneWidget);
    expect(tasks.completedTasks, isEmpty);
    final savedTasks = await tester.runAsync(repository.loadTasks);
    expect(savedTasks!.single.completed, isFalse);
  });
}
