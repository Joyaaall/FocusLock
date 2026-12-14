import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/task_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/progress_card.dart';
import '../widgets/task_card.dart';
import 'add_task_screen.dart';
import 'focus_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _delete(BuildContext context, String id, String title) async {
    final provider = context.read<TaskProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete task?'),
        content:
            Text('Delete "$title" and its saved proof? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await provider.deleteTask(id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('Could not delete task. Your saved task was kept.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<TaskProvider>();
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('FocusLock', style: theme.headlineSmall),
        actions: [
          IconButton(
            tooltip: 'History',
            icon: const Icon(Icons.history_outlined),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const HistoryScreen())),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: tasks.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
              children: [
                const Row(children: [
                  Icon(Icons.phone_android, size: 16, color: AppColors.signal),
                  SizedBox(width: 8),
                  Text('On-device only'),
                ]),
                const SizedBox(height: 12),
                if (tasks.error != null) ...[
                  Text(tasks.error!,
                      style: const TextStyle(color: AppColors.alert)),
                  TextButton(
                      onPressed: () => tasks.loadTasks(),
                      child: const Text('Retry local storage')),
                  const SizedBox(height: 12),
                ],
                ProgressCard(
                    completed: tasks.completedToday, total: tasks.tasks.length),
                const SizedBox(height: 28),
                Row(children: [
                  Text('My tasks', style: theme.titleLarge),
                  const Spacer(),
                  Text('${tasks.pendingTasks.length} remaining',
                      style: theme.bodyMedium),
                ]),
                const SizedBox(height: 12),
                if (tasks.pendingTasks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Column(children: [
                      const Icon(Icons.task_alt,
                          size: 40, color: AppColors.ash),
                      const SizedBox(height: 14),
                      Text('Nothing queued up. Add a task to lock in.',
                          style: theme.bodyMedium, textAlign: TextAlign.center),
                    ]),
                  ),
                ...tasks.pendingTasks.map((task) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TaskCard(
                        task: task,
                        onTap: tasks.error != null
                            ? () {}
                            : () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => FocusScreen(task: task))),
                        onDelete: () => _delete(context, task.id, task.title),
                      ),
                    )),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: tasks.isLoading || tasks.error != null
            ? null
            : () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const AddTaskScreen())),
        icon: const Icon(Icons.add),
        label: const Text('Add task'),
      ),
    );
  }
}
