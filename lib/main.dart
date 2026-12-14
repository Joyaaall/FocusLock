import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'providers/blocked_apps_provider.dart';
import 'providers/focus_provider.dart';
import 'providers/task_provider.dart';
import 'services/local_task_repository.dart';
import 'services/photo_store.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LocalFocusLock());
}

class LocalFocusLock extends StatefulWidget {
  final Future<Directory> Function()? directoryResolver;
  const LocalFocusLock({super.key, this.directoryResolver});

  @override
  State<LocalFocusLock> createState() => _LocalFocusLockState();
}

class _LocalFocusLockState extends State<LocalFocusLock> {
  late Future<Directory> _directory;

  @override
  void initState() {
    super.initState();
    _directory = (widget.directoryResolver ?? getApplicationDocumentsDirectory)();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Directory>(
        future: _directory,
        builder: (context, snapshot) {
          final root = snapshot.data;
          if (root != null) {
            return MultiProvider(
              providers: [
                Provider<PhotoStore>(create: (_) => PhotoStore(root)),
                ChangeNotifierProvider(
                  create: (context) => TaskProvider(
                    LocalTaskRepository(root),
                    photos: context.read<PhotoStore>(),
                  )..loadTasks(),
                ),
                ChangeNotifierProvider(create: (_) => FocusProvider()),
                ChangeNotifierProvider(create: (_) => BlockedAppsProvider()),
              ],
              child: const FocusLockApp(),
            );
          }
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: Scaffold(
              body: Center(
                child: snapshot.hasError
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                                'Could not open private device storage.'),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () => setState(() {
                                _directory = (widget.directoryResolver ?? getApplicationDocumentsDirectory)();
                              }),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : const CircularProgressIndicator(),
              ),
            ),
          );
        },
      );
}
