import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lock/models/task.dart';
import 'package:focus_lock/providers/task_provider.dart';
import 'package:focus_lock/services/local_task_repository.dart';
import 'package:focus_lock/services/task_repository.dart';
import 'package:focus_lock/services/photo_store.dart';
import 'package:focus_lock/services/notification_service.dart';

class RecordingNotifications extends NotificationService {
  final List<List<Task>> snapshots = [];
  bool fail = false;
  @override
  Future<void> syncDeadlineReminders(List<Task> tasks) async {
    snapshots.add(tasks);
    if (fail) throw StateError('Notification platform unavailable');
  }
}

class FailingCleanupPhotos extends PhotoStore {
  FailingCleanupPhotos(super.root);
  @override
  Future<void> deleteProof(String? path) async =>
      throw FileSystemException('Cannot delete photo', path);
}

// Delay real I/O to exercise initialization/commit races deterministically.
class ObservedRepository implements TaskRepository {
  final LocalTaskRepository delegate;
  Completer<void>? loadGate;
  Completer<void>? saveGate;
  int loads = 0;
  int saves = 0;
  ObservedRepository(Directory root) : delegate = LocalTaskRepository(root);
  @override
  Future<List<Task>> loadTasks() async {
    loads++;
    await loadGate?.future;
    return delegate.loadTasks();
  }

  @override
  Future<void> saveTasks(List<Task> tasks) async {
    saves++;
    await saveGate?.future;
    await delegate.saveTasks(tasks);
  }
}

Task plain(String id) =>
    Task(id: id, title: 'Task $id', verificationType: 'None');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('focus_lock/notifications'), (_) async => null);
  });
  late Directory root;
  setUp(() async => root = await Directory(
          Platform.environment['TMPDIR'] ?? Directory.systemTemp.path)
      .createTemp('focus_provider_'));
  tearDown(() async => root.delete(recursive: true));

  test(
      'Photo completion requires saved owned proof and deletion cleans after commit',
      () async {
    final photos = PhotoStore(root);
    final repository = LocalTaskRepository(root);
    final provider = TaskProvider(repository, photos: photos);
    addTearDown(provider.dispose);
    await provider.addTask(Task(id: 'photo', title: 'Photo task'));
    await expectLater(provider.completeTask('photo'), throwsStateError);
    final cache = await File('${root.path}/camera.jpg').writeAsBytes([1, 2, 3]);
    await expectLater(
        provider.completeTask('photo', proofImagePath: cache.path),
        throwsStateError);
    await expectLater(
        provider.completeTask('photo',
            proofImagePath: '${root.path}/proofs/missing.jpg'),
        throwsStateError);
    final saved = await photos.saveProof(taskId: 'photo', source: cache);
    await cache.delete();
    final blocker = await Directory('${root.path}/tasks.json.tmp').create();
    await expectLater(
        provider.completeTask('photo', proofImagePath: saved.path),
        throwsA(isA<FileSystemException>()));
    expect(provider.tasks.single.completed, isFalse);
    expect(await saved.exists(), isTrue);
    await blocker.delete();
    await provider.completeTask('photo', proofImagePath: saved.path);
    expect(provider.tasks.single.proofImagePath, saved.path);
    expect((await repository.loadTasks()).single.proofImagePath, saved.path);
    final blocker2 = await Directory('${root.path}/tasks.json.tmp').create();
    await expectLater(
        provider.deleteTask('photo'), throwsA(isA<FileSystemException>()));
    expect(await saved.exists(), isTrue);
    await blocker2.delete();
    await provider.deleteTask('photo');
    expect(await saved.exists(), isFalse);
  });

  test('Photo completion without a store cannot accept a cache path', () async {
    final provider = TaskProvider(LocalTaskRepository(root));
    addTearDown(provider.dispose);
    await provider.addTask(Task(id: 'photo', title: 'Photo'));
    final cache = await File('${root.path}/camera.jpg').writeAsBytes([1]);
    await expectLater(
        provider.completeTask('photo', proofImagePath: cache.path),
        throwsStateError);
  });

  test('photo cleanup failure never rolls back committed deletion', () async {
    final repository = LocalTaskRepository(root);
    final photos = FailingCleanupPhotos(root);
    final saved = await photos.saveProof(
        taskId: 'photo',
        source: await File('${root.path}/camera.jpg').writeAsBytes([1]));
    final provider = TaskProvider(repository, photos: photos);
    addTearDown(provider.dispose);
    await provider.addTask(Task(id: 'photo', title: 'Photo'));
    await provider.completeTask('photo', proofImagePath: saved.path);
    await provider.deleteTask('photo');
    expect(provider.error, isNull);
    expect(provider.tasks, isEmpty);
    expect(await repository.loadTasks(), isEmpty);
  });

  test(
      'reminders sync committed snapshots; notification failures are not storage errors',
      () async {
    final notifications = RecordingNotifications();
    final repository = LocalTaskRepository(root);
    final provider = TaskProvider(repository, notifications: notifications);
    addTearDown(provider.dispose);
    await provider.loadTasks();
    await provider.addTask(plain('one'));
    expect(notifications.snapshots.map((tasks) => tasks.length), [0, 1]);
    notifications.fail = true;
    await provider.completeTask('one');
    expect(provider.error, isNull);
    expect((await repository.loadTasks()).single.completed, isTrue);
    final count = notifications.snapshots.length;
    final blocker = await Directory('${root.path}/tasks.json.tmp').create();
    await expectLater(
        provider.deleteTask('one'), throwsA(isA<FileSystemException>()));
    expect(notifications.snapshots.length, count);
    await blocker.delete();
    await provider.deleteTask('one');
    expect(notifications.snapshots.last, isEmpty);
    expect(provider.error, isNull);
  });

  test('initialization gates concurrent mutations without losing stored tasks',
      () async {
    final repo = ObservedRepository(root);
    await repo.delegate.saveTasks([plain('existing')]);
    repo.loadGate = Completer<void>();
    final provider = TaskProvider(repo);
    addTearDown(provider.dispose);
    final loading = provider.loadTasks();
    final alsoLoading = provider.loadTasks();
    final addA = provider.addTask(plain('a'));
    final addB = provider.addTask(plain('b'));
    await Future<void>.delayed(Duration.zero);
    final savesBeforeInitialization = repo.saves;
    repo.loadGate!.complete();
    await Future.wait([loading, alsoLoading, addA, addB]);
    expect(savesBeforeInitialization, 0);
    expect(repo.loads, 1);
    expect(provider.tasks.map((t) => t.id), ['existing', 'a', 'b']);
    expect((await repo.delegate.loadTasks()).map((t) => t.id),
        ['existing', 'a', 'b']);
  });

  test('mutations auto-initialize and publish only after a durable commit',
      () async {
    final repo = ObservedRepository(root);
    final provider = TaskProvider(repo);
    addTearDown(provider.dispose);
    repo.saveGate = Completer<void>();
    final input = plain('one');
    final add = provider.addTask(input);
    input.title = 'Changed by caller';
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(provider.tasks, isEmpty);
    repo.saveGate!.complete();
    await add;
    expect(repo.loads, 1);
    expect(provider.tasks.single.title, 'Task one');
    provider.tasks.single.title = 'Changed through getter';
    expect(provider.tasks.single.title, 'Task one');
    expect(() => provider.tasks.add(plain('x')), throwsUnsupportedError);
  });

  test('failed writes preserve prior state and expose retriable errors',
      () async {
    final repo = LocalTaskRepository(root);
    final provider = TaskProvider(repo);
    addTearDown(provider.dispose);
    await provider.addTask(plain('one'));
    final before = await File('${root.path}/tasks.json').readAsBytes();
    final blocker = await Directory('${root.path}/tasks.json.tmp').create();
    await expectLater(
        provider.completeTask('one'), throwsA(isA<FileSystemException>()));
    expect(provider.tasks.single.completed, isFalse);
    expect(provider.tasks.single.completedAt, isNull);
    expect(provider.error, contains('Exception'));
    await expectLater(
        provider.deleteTask('one'), throwsA(isA<FileSystemException>()));
    await expectLater(
        provider.addTask(plain('two')), throwsA(isA<FileSystemException>()));
    expect(provider.tasks.map((t) => t.id), ['one']);
    expect(await File('${root.path}/tasks.json').readAsBytes(), before);
    await blocker.delete();
    await provider.completeTask('one');
    expect(provider.error, isNull);
    expect(provider.tasks.single.completed, isTrue);
  });

  test('loading corruption is readable, blocks mutations, and can be retried',
      () async {
    final file =
        await File('${root.path}/tasks.json').writeAsString('corrupt bytes');
    final provider = TaskProvider(LocalTaskRepository(root));
    addTearDown(provider.dispose);
    await provider
        .loadTasks(); // Startup cascade must not leak an unhandled error.
    expect(provider.error, contains('invalid JSON'));
    expect(provider.isLoading, isFalse);
    await expectLater(provider.addTask(plain('one')), throwsStateError);
    expect(await file.readAsString(), 'corrupt bytes');
    await file.writeAsString('{"version":1,"tasks":[]}');
    await provider.loadTasks();
    expect(provider.error, isNull);
    await provider.addTask(plain('one'));
    expect(provider.tasks.single.id, 'one');
  });

  test('completion is idempotent and unknown or duplicate IDs fail explicitly',
      () async {
    final repo = ObservedRepository(root);
    final provider = TaskProvider(repo);
    addTearDown(provider.dispose);
    await provider.addTask(plain('one'));
    await expectLater(provider.addTask(plain('one')), throwsStateError);
    await expectLater(provider.deleteTask('missing'), throwsStateError);
    await expectLater(provider.completeTask('missing'), throwsStateError);
    await provider.completeTask('one');
    final completedAt = provider.tasks.single.completedAt;
    final writes = repo.saves;
    await provider.completeTask('one');
    expect(provider.tasks.single.completedAt, completedAt);
    expect(repo.saves, writes);
  });

  test('async load and commit never notify after dispose', () async {
    final repo = ObservedRepository(root)..loadGate = Completer<void>();
    final provider = TaskProvider(repo);
    var notifications = 0;
    provider.addListener(() => notifications++);
    final load = provider.loadTasks();
    provider.dispose();
    final before = notifications;
    repo.loadGate!.complete();
    await load;
    expect(notifications, before);
    final second = TaskProvider(repo);
    await second.loadTasks();
    repo.saveGate = Completer<void>();
    final save = second.addTask(plain('one'));
    await Future<void>.delayed(Duration.zero);
    second.dispose();
    repo.saveGate!.complete();
    await save;
    expect((await repo.delegate.loadTasks()).single.id, 'one');
  });

  test(
      'provider initializes and persists add complete delete with real storage',
      () async {
    final repository = LocalTaskRepository(root);
    final provider = TaskProvider(repository);
    addTearDown(provider.dispose);
    await provider.loadTasks();
    expect(provider.isLoading, isFalse);
    expect(provider.error, isNull);
    await provider.addTask(plain('one'));
    expect(provider.pendingTasks.single.id, 'one');
    expect((await repository.loadTasks()).single.id, 'one');
    await provider.completeTask('one');
    expect(provider.completedTasks.single.completedAt, isNotNull);
    expect(provider.completedToday, 1);
    expect((await repository.loadTasks()).single.completed, isTrue);
    await provider.deleteTask('one');
    expect(provider.tasks, isEmpty);
    expect(await repository.loadTasks(), isEmpty);
  });
}
