import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task.dart';
import '../providers/task_provider.dart';
import '../providers/focus_provider.dart';
import '../services/app_blocker_service.dart';
import '../services/camera_service.dart';
import '../services/notification_service.dart';
import '../services/photo_store.dart';
import '../theme/app_theme.dart';
import '../widgets/dashed_slot.dart';
import '../widgets/proof_preview.dart';

class ProofScreen extends StatefulWidget {
  final Task task;
  final CameraService? camera;
  const ProofScreen({super.key, required this.task, this.camera});

  @override
  State<ProofScreen> createState() => _ProofScreenState();
}

class _ProofScreenState extends State<ProofScreen> {
  late final CameraService camera;
  File? localPhoto;
  bool saving = false;
  bool taking = false;

  @override
  void initState() {
    super.initState();
    camera = widget.camera ?? CameraService();
    // Lost camera results have no task identity. Require a fresh capture after
    // process death rather than attaching another task's abandoned photo.
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> take() async {
    if (taking || saving) return;
    setState(() => taking = true);
    try {
      final file = await camera.takePhoto();
      if (mounted && file != null) setState(() => localPhoto = file);
    } catch (_) {
      _message('Camera unavailable. Check camera access and try again.');
    } finally {
      if (mounted) setState(() => taking = false);
    }
  }

  Future<void> complete() async {
    if (saving || taking) return;
    if (widget.task.verificationType == 'Photo' && localPhoto == null) {
      _message('Take a proof photo first.');
      return;
    }
    final tasks = context.read<TaskProvider>();
    final photos = context.read<PhotoStore>();
    final focus = context.read<FocusProvider>();
    setState(() => saving = true);
    File? saved;
    try {
      if (localPhoto != null) {
        saved =
            await photos.saveProof(taskId: widget.task.id, source: localPhoto!);
      }
      await tasks.completeTask(widget.task.id, proofImagePath: saved?.path);
    } catch (_) {
      if (saved != null) {
        try {
          await photos.deleteProof(saved.path);
        } catch (_) {
          // Keep the original task-storage error and permit retry.
        }
      }
      _message(
          'Could not save completion on this phone. Your task is not complete. Try again.');
      if (mounted) setState(() => saving = false);
      return;
    }
    // Completion has been saved. Never remove its photo if native cleanup fails.
    try {
      await AppBlockerService().stopBlocking();
      await NotificationService().cancelFocusTimer();
      focus.stop();
      if (mounted) Navigator.popUntil(context, (route) => route.isFirst);
    } catch (_) {
      _message(
          'Task saved. Could not release the existing focus service; reopen the app.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Scaffold(
          appBar: AppBar(
              automaticallyImplyLeading: false,
              title: const Text('Complete Task')),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Icon(Icons.fact_check_outlined,
                  size: 52, color: AppColors.signal),
              const SizedBox(height: 16),
              Text(widget.task.title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 12),
              const Text(
                'Self-confirmed completion, not AI verification. Photos stay on this phone and are never uploaded.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              if (widget.task.verificationType == 'Photo') ...[
                const Text('Take a photo showing your completed task.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 16),
                if (localPhoto != null)
                  ProofPreview(file: localPhoto!)
                else
                  const DashedSlot(
                      icon: Icons.photo_camera_outlined, label: 'No photo yet'),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: saving || taking ? null : take,
                  icon: const Icon(Icons.camera_alt),
                  label:
                      Text(localPhoto == null ? 'Take Photo' : 'Retake Photo'),
                ),
              ] else
                const Text('Confirm that you completed this task.',
                    textAlign: TextAlign.center),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: saving || taking ? null : complete,
                icon: saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check_circle),
                label: Padding(
                  padding: const EdgeInsets.all(13),
                  child: Text(
                      saving ? 'Saving on device...' : 'Confirm Completion'),
                ),
              ),
            ],
          ),
        ),
      );
}
