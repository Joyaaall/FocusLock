import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/distraction_app.dart';
import '../providers/blocked_apps_provider.dart';
import '../services/app_blocker_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  final _blocker = AppBlockerService();
  bool _accessibilityEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermission();
  }

  Future<void> _checkPermission() async {
    final enabled = await _blocker.isAccessibilityServiceEnabled();
    if (mounted) setState(() => _accessibilityEnabled = enabled);
  }

  @override
  Widget build(BuildContext context) {
    final blocked = context.watch<BlockedAppsProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          const ListTile(
            leading: Icon(Icons.phone_android),
            title: Text('On-device only'),
            subtitle: Text(
              'No account, cloud sync, or photo uploads. Tasks and proof photos '
              'stay in this app on this phone. Uninstalling or clearing app '
              'storage removes them. No export is included yet.',
            ),
          ),
          const ListTile(
            leading: Icon(Icons.fact_check_outlined),
            title: Text('Self-confirmed completion'),
            subtitle:
                Text('Photos are personal evidence, not AI-reviewed proof.'),
          ),
          const Divider(height: 32),
          const ListTile(
            title: Text('Distraction apps'),
            subtitle: Text(
              'Existing app-blocking feature. Keep Accessibility off while '
              'testing this offline-storage phase; session safety improvements '
              'are planned separately.',
            ),
          ),
          ListTile(
            leading: Icon(
              _accessibilityEnabled
                  ? Icons.check_circle_outline
                  : Icons.info_outline,
              color: AppColors.signal,
            ),
            title: Text(_accessibilityEnabled
                ? 'Accessibility access enabled'
                : 'Accessibility access not enabled'),
            subtitle:
                const Text('Optional system permission for app blocking.'),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => _blocker.openAccessibilitySettings(),
          ),
          ...kDistractionApps.map((app) => CheckboxListTile(
                secondary: Icon(app.icon, color: AppColors.ash),
                title: Text(app.label),
                value: blocked.isSelected(app),
                onChanged: blocked.isLoaded ? (_) => blocked.toggle(app) : null,
              )),
        ],
      ),
    );
  }
}
