import 'dart:convert';
import 'dart:io';

import '../models/task.dart';
import 'task_repository.dart';

/// Version 1 stores explicit IDs alongside the model's ISO-8601 fields.
/// Corrupt/unsupported primaries are never replaced, even by a valid backup.
/// Transactions are serialized within this isolate, not across processes.
class LocalTaskRepository implements TaskRepository {
  final Directory root;
  LocalTaskRepository(this.root);

  static final Map<String, Future<void>> _queues = {};
  File get _file => File('${root.path}/tasks.json');
  File get _temp => File('${_file.path}.tmp');
  File get _backup => File('${_file.path}.bak');

  Future<T> _serialized<T>(Future<T> Function() action) {
    final key = root.absolute.uri.normalizePath().toString().toLowerCase();
    final previous = _queues[key] ?? Future<void>.value();
    final result = previous.then((_) => action());
    final tail =
        result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    _queues[key] = tail;
    tail.then((_) {
      if (identical(_queues[key], tail)) _queues.remove(key);
    });
    return result;
  }

  FormatException _invalid(String detail) => FormatException(
        'Cannot read ${_file.path}: $detail. Existing data was preserved.',
      );

  List<Task> _decode(String text) {
    dynamic document;
    try {
      document = jsonDecode(text);
    } on FormatException {
      throw _invalid('invalid JSON');
    }
    if (document is! Map ||
        document['version'] != 1 ||
        document['version'] is! int) {
      throw _invalid('unsupported or missing schema version (expected 1)');
    }
    final entries = document['tasks'];
    if (entries is! List) throw _invalid('tasks must be a list');
    final ids = <String>{};
    return entries.map<Task>((entry) {
      if (entry is! Map<String, dynamic>) {
        throw _invalid('task must be an object');
      }
      final id = entry['id'];
      if (id is! String || id.trim().isEmpty || !ids.add(id)) {
        throw _invalid('task IDs must be nonempty and unique');
      }
      if (entry['title'] is! String) {
        throw _invalid('task $id has invalid title');
      }
      for (final key in [
        'description',
        'priority',
        'verificationType',
        'proofImagePath'
      ]) {
        if (entry[key] != null && entry[key] is! String) {
          throw _invalid('task $id has invalid $key');
        }
      }
      if (entry['completed'] != null && entry['completed'] is! bool) {
        throw _invalid('task $id has invalid completed flag');
      }
      final minutes = entry['durationMinutes'];
      if (minutes != null && (minutes is! int || minutes < 0)) {
        throw _invalid('task $id has invalid durationMinutes');
      }
      for (final key in ['createdAt', 'startDate', 'deadline', 'completedAt']) {
        final value = entry[key];
        if (value != null &&
            (value is! String || DateTime.tryParse(value) == null)) {
          throw _invalid('task $id has invalid $key');
        }
      }
      try {
        return Task.fromMap(id, entry);
      } catch (_) {
        throw _invalid('task $id has invalid fields');
      }
    }).toList();
  }

  Future<List<Task>> _load() async {
    if (await _file.exists()) return _decode(await _file.readAsString());
    // A backup is committed state; a temp file is only a staged write.
    for (final candidate in [_backup, _temp]) {
      if (await candidate.exists()) {
        final bytes = await candidate.readAsBytes();
        late final List<Task> tasks;
        try {
          tasks = _decode(utf8.decode(bytes));
        } on FormatException {
          if (candidate.path != _temp.path) rethrow;
          // Only uncommitted first-write staging may be quarantined. Keep its
          // bytes for diagnosis without blocking a fresh store indefinitely.
          var suffix = 0;
          String quarantine;
          do {
            quarantine = '${_temp.path}.quarantine.${suffix++}';
          } while (await FileSystemEntity.type(quarantine) !=
              FileSystemEntityType.notFound);
          await candidate.rename(quarantine);
          return [];
        }
        // Promote only a validated candidate. Rename on the same filesystem
        // avoids creating a half-written primary if recovery is interrupted.
        await candidate.rename(_file.path);
        return tasks;
      }
    }
    if (await FileSystemEntity.type(_file.path) !=
        FileSystemEntityType.notFound) {
      throw FileSystemException('Task store is not a regular file', _file.path);
    }
    return [];
  }

  @override
  Future<List<Task>> loadTasks() => _serialized(_load);

  @override
  Future<void> saveTasks(List<Task> tasks) {
    final text = jsonEncode({
      'version': 1,
      'tasks': tasks.map((task) => {'id': task.id, ...task.toMap()}).toList(),
    });
    return _serialized(() async {
      _decode(text);
      await root.create(recursive: true);
      await _load(); // Never clobber corrupt/unknown existing data.
      var backedUp = false;
      try {
        await _temp.writeAsString(text, flush: true);
        if (await _file.exists()) {
          if (await _backup.exists()) await _backup.delete();
          await _file.rename(_backup.path);
          backedUp = true;
        }
        await _temp.rename(_file.path);
      } catch (_) {
        try {
          if (backedUp && !await _file.exists()) {
            await _backup.rename(_file.path);
          }
        } catch (_) {
          // Preserve the original failure; the committed backup remains.
        }
        try {
          if (await _temp.exists()) await _temp.delete();
        } catch (_) {
          // Best-effort staging cleanup must not mask the original error.
        }
        rethrow;
      }
      // Retain the backup for recovery. No fallible cleanup after commit:
      // a committed save must never be reported as a storage failure.
    });
  }
}
