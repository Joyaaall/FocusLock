import 'package:flutter/foundation.dart';

import '../models/task.dart';
import '../services/task_repository.dart';
import '../services/photo_store.dart';
import '../services/notification_service.dart';

/// Publishes only committed snapshots; callers never own the mutable models
/// used internally by this provider.
class TaskProvider extends ChangeNotifier {
  final TaskRepository _repository;
  final PhotoStore? _photos;
  final NotificationService _notifications;
  List<Task> _tasks = [];
  bool _loading = false;
  bool _initialized = false;
  bool _disposed = false;
  String? _error;
  Future<void> _tail = Future<void>.value();
  Future<void>? _loadFuture;

  TaskProvider(this._repository,
      {PhotoStore? photos, NotificationService? notifications})
      : _photos = photos,
        _notifications = notifications ?? NotificationService();

  Task _copy(Task task) => Task.fromMap(task.id, task.toMap());
  List<Task> get tasks => List.unmodifiable(_tasks.map(_copy));
  List<Task> get pendingTasks =>
      List.unmodifiable(_tasks.where((t) => !t.completed).map(_copy));
  List<Task> get completedTasks =>
      List.unmodifiable(_tasks.where((t) => t.completed).map(_copy));
  bool get isLoading => _loading;
  String? get error => _error;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  /// Startup errors are exposed through [error], not an unhandled future from
  /// `TaskProvider(...)..loadTasks()`. An explicit retry reloads the store.
  Future<void> loadTasks() {
    if (_disposed) return Future.error(StateError('TaskProvider is disposed'));
    if (_loadFuture != null) return _loadFuture!;
    _loading = true;
    final result = _enqueue(() async {
      try {
        final loaded = await _repository.loadTasks();
        _tasks = loaded.map(_copy).toList();
        _initialized = true;
        _error = null;
        await syncDeadlineReminders();
      } catch (e) {
        _initialized = false;
        _error = 'Could not load tasks: $e';
      } finally {
        _loading = false;
        _loadFuture = null;
        _notify();
      }
    });
    _loadFuture = result;
    _notify();
    return result;
  }

  Future<void> _mutate(Future<void> Function() action) {
    if (_disposed) return Future.error(StateError('TaskProvider is disposed'));
    if (!_initialized && _loadFuture == null) loadTasks();
    return _enqueue(() async {
      try {
        if (!_initialized) {
          throw StateError(
              'Tasks are not loaded. Retry loading before making changes. $_error');
        }
        await action();
        _error = null;
        _notify();
      } catch (e) {
        _error = 'Could not save task changes: $e';
        _notify();
        rethrow;
      }
    });
  }

  Future<void> _commit(List<Task> next) async {
    await _repository.saveTasks(next);
    _tasks = next;
    await syncDeadlineReminders();
  }

  /// Reminder platform failures must never turn a committed write into a
  /// reported storage failure. Detached copies protect the committed state.
  Future<void> syncDeadlineReminders() async {
    if (_disposed) return;
    try {
      await _notifications.syncDeadlineReminders(tasks);
    } catch (e) {
      debugPrint('Deadline reminders unavailable: $e');
    }
  }

  Future<void> addTask(Task task) {
    final snapshot = _copy(task);
    return _mutate(() async {
      if (_tasks.any((t) => t.id == snapshot.id)) {
        throw StateError('A task with ID ${snapshot.id} already exists');
      }
      await _commit([..._tasks, snapshot]);
    });
  }

  Future<void> deleteTask(String id) => _mutate(() async {
        final removed = _find(id);
        await _commit(_tasks.where((t) => t.id != id).toList());
        try {
          await _photos?.deleteProof(removed.proofImagePath);
        } catch (e) {
          debugPrint('Could not clean up proof for $id: $e');
        }
      });

  Task _find(String id) => _tasks.firstWhere(
        (task) => task.id == id,
        orElse: () => throw StateError('Task not found: $id'),
      );

  Future<void> completeTask(String id, {String? proofImagePath}) =>
      _mutate(() async {
        final existing = _find(id);
        if (existing.completed) return;
        if (existing.verificationType == 'Photo' &&
            (_photos == null || !await _photos.containsProof(proofImagePath))) {
          throw StateError(
              'Save a proof photo to the local proof store before completing this task');
        }
        final completed = _copy(existing)
          ..completed = true
          ..completedAt = DateTime.now()
          ..proofImagePath = proofImagePath;
        await _commit(_tasks.map((t) => t.id == id ? completed : t).toList());
      });

  int get completedToday {
    final now = DateTime.now();
    return _tasks.where((t) {
      final date = t.completedAt;
      return t.completed &&
          date != null &&
          date.year == now.year &&
          date.month == now.month &&
          date.day == now.day;
    }).length;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
