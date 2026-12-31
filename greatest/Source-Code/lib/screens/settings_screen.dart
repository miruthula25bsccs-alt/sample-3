import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.projectController,
    required this.onOpenAccount,
    required this.onLogout,
    required this.onOpenCalculator,
    required this.onOpenHistory,
    required this.onOpenGuide,
    this.username,
  });

  final ProjectController projectController;
  final VoidCallback onOpenAccount;
  final VoidCallback onLogout;
  final VoidCallback onOpenCalculator;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenGuide;
  final String? username;

  String _formatSavedAt(DateTime? timestamp) {
    if (timestamp == null) return 'Not saved yet';
    final local = timestamp.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${ProjectController.formatDate(local)} $hour:$minute';
  }

  void _showExportDialog(BuildContext context) {
    final jsonText = projectController.exportBackupJson();
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Workspace JSON Backup'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: SelectableText(
              jsonText,
              key: const ValueKey('settings_export_json_text'),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _showImportDialog(BuildContext context) async {
    final inputController = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore JSON Backup'),
        content: SizedBox(
          width: 420,
          child: TextField(
            key: const ValueKey('settings_import_json_field'),
            controller: inputController,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: 'Paste a RainWater workspace v1 JSON backup here',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('settings_import_confirm_button'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );

    final raw = inputController.text;
    inputController.dispose();

    if (confirmed != true) return;
    final result = await projectController.importBackupJson(raw);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          result.isSuccess
              ? 'Workspace backup restored successfully.'
              : (result.errorMessage ?? 'Unable to restore backup.'),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (syncLabel, syncBg, syncFg) = switch (projectController.syncState) {
      DataSyncState.loading => (
          'Loading...',
          colors.surfaceContainerHighest,
          colors.onSurfaceVariant,
        ),
      DataSyncState.saving => (
          'Saving...',
          colors.primaryContainer,
          colors.onPrimaryContainer,
        ),
      DataSyncState.error => (
          'Storage issue',
          colors.errorContainer,
          colors.onErrorContainer,
        ),
      DataSyncState.ready => (
          'Offline-first',
          const Color(0xFF15803D).withValues(alpha: 0.14),
          const Color(0xFF15803D),
        ),
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Appearance',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    label: Text('System'),
                    icon: Icon(Icons.brightness_auto_outlined),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    label: Text('Light'),
                    icon: Icon(Icons.light_mode_outlined),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text('Dark'),
                    icon: Icon(Icons.dark_mode_outlined),
                  ),
                ],
                selected: {projectController.themeMode},
                onSelectionChanged: (selection) {
                  projectController.setThemeMode(selection.first);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Budget & Currency',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<AppCurrency>(
                key: ValueKey('settings_currency_${projectController.currency.code}'),
                initialValue: projectController.currency,
                decoration: const InputDecoration(
                  labelText: 'Display currency',
                  prefixIcon: Icon(Icons.currency_exchange_rounded),
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final currency in AppCurrency.values)
                    DropdownMenuItem(
                      value: currency,
                      child: Text(currency.label),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    projectController.setCurrency(value);
                  }
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Budget threshold alerts'),
                subtitle: const Text('Highlight when expenses exceed 70%'),
                value: projectController.budgetAlertsEnabled,
                onChanged: projectController.setBudgetAlertsEnabled,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Data & Offline Storage',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  StatusPill(
                    label: syncLabel,
                    backgroundColor: syncBg,
                    foregroundColor: syncFg,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Schema v${ProjectWorkspaceSnapshot.currentSchemaVersion}  •  '
                '${projectController.projects.length} projects, '
                '${projectController.rooms.length} rooms, '
                '${projectController.jobs.length} jobs',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Last saved: ${_formatSavedAt(projectController.lastSavedAt)}  •  '
                'Local changes tracked: ${projectController.pendingChangesCount}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              if (projectController.storageError != null) ...[
                const SizedBox(height: 10),
                Text(
                  projectController.storageError!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: projectController.retrySave,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Retry save'),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('settings_export_backup_button'),
                      onPressed: () => _showExportDialog(context),
                      icon: const Icon(Icons.file_download_outlined, size: 18),
                      label: const Text('Export JSON'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('settings_import_backup_button'),
                      onPressed: () => _showImportDialog(context),
                      icon: const Icon(Icons.file_upload_outlined, size: 18),
                      label: const Text('Import JSON'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SectionCard(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: const Text('Account & Session'),
                subtitle: Text(
                  username != null ? 'Signed in as $username' : 'Manage session',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: onOpenAccount,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.calculate_outlined),
                title: const Text('Rainwater Calculator'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: onOpenCalculator,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.history_outlined),
                title: const Text('Calculation History'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: onOpenHistory,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('Harvesting Guide'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: onOpenGuide,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: onLogout,
            style: FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            ),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Sign out'),
          ),
        ),
      ],
    );
  }
}
