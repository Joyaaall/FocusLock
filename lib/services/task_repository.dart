import '../models/task.dart';

/// Persistence boundary for the device-local task collection.
abstract class TaskRepository {
  Future<List<Task>> loadTasks();
  Future<void> saveTasks(List<Task> tasks);
}
