import 'package:arclauncher/flauncher_channel.dart';
import 'package:arclauncher/widgets/settings/focusable_settings_tile.dart';
import 'package:arclauncher/widgets/settings/settings_theme.dart';
import 'package:flutter/material.dart';

class BackupRestorePage extends StatefulWidget {
  static const String routeName = "backup_restore_panel";

  const BackupRestorePage({super.key});

  @override
  State<BackupRestorePage> createState() => _BackupRestorePageState();
}

class _BackupRestorePageState extends State<BackupRestorePage> {
  final FLauncherChannel _channel = FLauncherChannel();
  bool _busy = false;
  String? _statusMessage;
  bool _statusIsError = false;

  Future<void> _exportBackup() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = 'Exporting settings, categories, and wallpaper...';
      _statusIsError = false;
    });

    final res = await _channel.exportSettingsBackup();
    if (!mounted) return;
    final ok = res['ok'] == true;
    setState(() {
      _busy = false;
      _statusIsError = !ok;
      _statusMessage = ok
          ? 'Exported to:\n${res['path']}'
          : 'Export failed: ${res['error'] ?? 'Unknown error'}';
    });
  }

  Future<void> _importBackup() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = 'Restoring backup...';
      _statusIsError = false;
    });

    final res = await _channel.importSettingsBackup();
    if (!mounted) return;
    final ok = res['ok'] == true;
    setState(() {
      _busy = false;
      _statusIsError = !ok;
      _statusMessage = ok
          ? 'Restored from:\n${res['path']}\nRestart Arc Launcher to apply all changes.'
          : 'Import failed: ${res['error'] ?? 'Unknown error'}';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SettingsPageHeader(title: 'Backup & Restore'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              FocusableSettingsTile(
                autofocus: true,
                leading: const Icon(Icons.upload_file_outlined),
                title: Text(
                  'Export Settings Backup',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                onPressed: _exportBackup,
              ),
              FocusableSettingsTile(
                leading: const Icon(Icons.download_for_offline_outlined),
                title: Text(
                  'Import Settings Backup',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                onPressed: _importBackup,
              ),
              FocusableSettingsTile(
                leading: const Icon(Icons.restart_alt),
                title: Text(
                  'Restart Arc Launcher',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                onPressed: () => _channel.restartLauncher(),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Backs up preferences, app categories, and custom wallpaper to arc_launcher_backup.json in Downloads (or app storage).',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white70),
                ),
              ),
              if (_statusMessage != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _statusIsError
                        ? Colors.red.withValues(alpha: 0.2)
                        : Colors.green.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _statusIsError ? Colors.redAccent : Colors.greenAccent,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    _statusMessage!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
