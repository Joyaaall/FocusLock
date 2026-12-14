import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lock/models/task.dart';
import 'package:focus_lock/services/local_task_repository.dart';

void main() {
  late Directory root;
  setUp(() async => root = await Directory(
          Platform.environment['TMPDIR'] ?? Directory.systemTemp.path)
      .createTemp('focus_tasks_'));
  tearDown(() async => root.delete(recursive: true));

  test('corrupt and unknown stores are reported without overwriting bytes',
      () async {
    final file = File('${root.path}/tasks.json');
    for (final text in [
      'not json',
      '{"version":2,"tasks":[]}',
      '{"version":1,"tasks":{}}'
    ]) {
      await file.writeAsString(text);
      final repo = LocalTaskRepository(root);
      await expectLater(repo.loadTasks(), throwsA(isA<FormatException>()));
      await expectLater(repo.saveTasks([]), throwsA(isA<FormatException>()));
      expect(await file.readAsString(), text);
    }
  });

  test('invalid tasks and duplicate IDs cannot replace valid data', () async {
    final repo = LocalTaskRepository(root);
    await repo.saveTasks([Task(id: 'valid', title: 'Keep')]);
    final file = File('${root.path}/tasks.json');
    final before = await file.readAsBytes();
    await expectLater(
        repo.saveTasks([Task(id: 'x', title: 'A'), Task(id: 'x', title: 'B')]),
        throwsA(isA<FormatException>()));
    await expectLater(repo.saveTasks([Task(id: '', title: 'A')]),
        throwsA(isA<FormatException>()));
    expect(await file.readAsBytes(), before);
    for (final task in [
      {'id': 'x', 'title': 42},
      {'id': 'x', 'title': 'A', 'createdAt': 'yesterday'},
      {'id': 'x', 'title': 'A', 'completed': 'yes'},
      {'id': 'x', 'title': 'A', 'durationMinutes': -1},
    ]) {
      final text = jsonEncode({
        'version': 1,
        'tasks': [task]
      });
      await file.writeAsString(text);
      await expectLater(repo.loadTasks(), throwsA(isA<FormatException>()));
      expect(await file.readAsString(), text);
    }
  });

  test('interrupted replacement restores backup instead of uncommitted temp',
      () async {
    final repo = LocalTaskRepository(root);
    await repo.saveTasks([Task(id: 'old', title: 'Committed')]);
    final file = File('${root.path}/tasks.json');
    await file.rename('${file.path}.bak');
    await File('${file.path}.tmp').writeAsString('{"version":1,"tasks":[]}');
    expect((await LocalTaskRepository(root).loadTasks()).single.id, 'old');
    expect(await file.exists(), isTrue);
    expect((await LocalTaskRepository(root).loadTasks()).single.id, 'old');
  });

  test('invalid first staging write is quarantined and permits a fresh save',
      () async {
    final temp = File('${root.path}/tasks.json.tmp');
    final bytes = utf8.encode('{"version":1,"tasks":[');
    await temp.writeAsBytes(bytes);
    final repo = LocalTaskRepository(root);
    expect(await repo.loadTasks(), isEmpty);
    expect(await temp.exists(), isFalse);
    final quarantined =
        await root.list().where((entry) => entry is File).toList();
    expect(quarantined, hasLength(1));
    expect(await File(quarantined.single.path).readAsBytes(), bytes);
    await repo.saveTasks([Task(id: 'new', title: 'Fresh save')]);
    expect((await LocalTaskRepository(root).loadTasks()).single.id, 'new');
    expect(await File(quarantined.single.path).readAsBytes(), bytes);
  });

  test('malformed UTF8 first staging write is quarantined and permits saving',
      () async {
    final temp = File('${root.path}/tasks.json.tmp');
    final bytes = [0x7b, 0x22, 0xf0, 0x9f];
    await temp.writeAsBytes(bytes);
    final repo = LocalTaskRepository(root);
    expect(await repo.loadTasks(), isEmpty);
    expect(await temp.exists(), isFalse);
    final quarantined =
        await root.list().where((entry) => entry is File).toList();
    expect(quarantined, hasLength(1));
    expect(await File(quarantined.single.path).readAsBytes(), bytes);
    await repo.saveTasks([Task(id: 'fresh', title: 'Retry after partial UTF8')]);
    expect((await LocalTaskRepository(root).loadTasks()).single.id, 'fresh');
    expect(await File(quarantined.single.path).readAsBytes(), bytes);
  });

  test('first interrupted write recovers a valid temp', () async {
    final temp = File('${root.path}/tasks.json.tmp');
    await temp.writeAsString('{"version":1,"tasks":[]}');
    expect(await LocalTaskRepository(root).loadTasks(), isEmpty);
    expect(await File('${root.path}/tasks.json').exists(), isTrue);
    expect(await temp.exists(), isFalse);
  });

  test('corrupt committed backup is protected even with a valid staging file',
      () async {
    final backup = File('${root.path}/tasks.json.bak');
    final temp = File('${root.path}/tasks.json.tmp');
    await backup.writeAsString('committed but corrupt');
    await temp.writeAsString('{"version":1,"tasks":[]}');
    final repo = LocalTaskRepository(root);
    await expectLater(repo.loadTasks(), throwsA(isA<FormatException>()));
    await expectLater(repo.saveTasks([]), throwsA(isA<FormatException>()));
    expect(await backup.readAsString(), 'committed but corrupt');
    expect(await temp.readAsString(), '{"version":1,"tasks":[]}');
  });

  test('write failure preserves committed file and queue remains usable',
      () async {
    final repo = LocalTaskRepository(root);
    await repo.saveTasks([Task(id: 'old', title: 'Keep')]);
    final before = await File('${root.path}/tasks.json').readAsBytes();
    final blocker = await Directory('${root.path}/tasks.json.tmp').create();
    await expectLater(repo.saveTasks([]), throwsA(isA<FileSystemException>()));
    expect(await File('${root.path}/tasks.json').readAsBytes(), before);
    await blocker.delete();
    await repo.saveTasks([]);
    expect(await repo.loadTasks(), isEmpty);
  });

  test(
      'failed replacement cleans only staging and preserves the original error',
      () async {
    final repo = LocalTaskRepository(root);
    await repo.saveTasks([Task(id: 'old', title: 'Keep')]);
    final before = await File('${root.path}/tasks.json').readAsBytes();
    final backupBlocker =
        await Directory('${root.path}/tasks.json.bak').create();
    await expectLater(
        repo.saveTasks([]),
        throwsA(isA<FileSystemException>().having(
            (error) => error.path, 'failing path', endsWith('tasks.json'))));
    expect(await File('${root.path}/tasks.json.tmp').exists(), isFalse);
    expect(await File('${root.path}/tasks.json').readAsBytes(), before);
    expect(await backupBlocker.exists(), isTrue);
    await backupBlocker.delete();
    await repo.saveTasks([]);
    expect(await repo.loadTasks(), isEmpty);
  });

  test('concurrent writes and reads are serialized across instances', () async {
    final a = LocalTaskRepository(root);
    final b = LocalTaskRepository(root);
    final first = a.saveTasks([Task(id: '1', title: 'First')]);
    final second = b.saveTasks([Task(id: '2', title: 'Second')]);
    final read = a.loadTasks();
    await Future.wait([first, second]);
    expect((await read).single.id, '2');
  });

  test('new store is empty and full task roundtrip retains explicit ID',
      () async {
    final repository = LocalTaskRepository(root);
    expect(await repository.loadTasks(), isEmpty);
    final task = Task(
      id: 'my-id',
      title: 'Unicode 📚',
      description: 'Read',
      priority: 'High',
      durationMinutes: 42,
      startDate: DateTime.utc(2026, 1, 1),
      deadline: DateTime.utc(2026, 1, 2),
      verificationType: 'None',
      completed: true,
      proofImagePath: '${root.path}/proofs/photo.jpg',
      completedAt: DateTime.utc(2026, 1, 2),
      createdAt: DateTime.utc(2025, 12, 1),
    );
    await repository.saveTasks([task]);
    final loaded = await LocalTaskRepository(root).loadTasks();
    expect(loaded.single.id, task.id);
    expect(loaded.single.toMap(), task.toMap());
    final json =
        jsonDecode(await File('${root.path}/tasks.json').readAsString());
    expect(json['version'], 1);
    expect(json['tasks'][0]['id'], 'my-id');
    await repository.saveTasks([]);
    expect(await LocalTaskRepository(root).loadTasks(), isEmpty);
  });
}
