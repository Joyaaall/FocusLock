import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/task_provider.dart';
import '../theme/app_theme.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  void _viewPhoto(BuildContext context, String title, String path) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: double.maxFinite,
          child: Image.file(
            File(path),
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) =>
                const Text('This local proof photo is unavailable.'),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Close'))
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final tasks = provider.completedTasks;
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : tasks.isEmpty
              ? const Center(child: Text('No completed tasks yet.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: tasks.length,
                  itemBuilder: (context, index) {
                    final task = tasks[index];
                    final path = task.proofImagePath;
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(12),
                        leading: SizedBox(
                          width: 52,
                          height: 52,
                          child: path == null
                              ? const Icon(Icons.task_alt,
                                  color: AppColors.signal)
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: Image.file(
                                    File(path),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        const Icon(Icons.broken_image_outlined),
                                  ),
                                ),
                        ),
                        title: Text(task.title),
                        subtitle: Text(path == null
                            ? 'Manually confirmed'
                            : 'Photo saved · self-confirmed'),
                        trailing:
                            path == null ? null : const Icon(Icons.zoom_in),
                        onTap: path == null
                            ? null
                            : () => _viewPhoto(context, task.title, path),
                      ),
                    );
                  },
                ),
    );
  }
}
