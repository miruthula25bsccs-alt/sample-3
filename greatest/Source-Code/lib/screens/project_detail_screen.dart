import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';
import 'project_form_screen.dart';

/// Displays complete details for a single managed project with Edit & Delete.
class ProjectDetailScreen extends StatelessWidget {
  const ProjectDetailScreen({
    super.key,
    required this.projectController,
    required this.projectId,
  });

  final ProjectController projectController;
  final String projectId;

  Future<void> _editProject(BuildContext context, ProjectItem project) async {
    final updated = await Navigator.of(context).push<ProjectItem>(
      MaterialPageRoute<ProjectItem>(
        builder: (_) => ProjectFormScreen(
          projectController: projectController,
          existingProject: project,
        ),
      ),
    );
    if (updated != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Updated "${updated.name}".'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDelete(BuildContext context, ProjectItem project) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete project?'),
        content: Text(
          'Are you sure you want to delete "${project.name}"? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('project_confirm_delete_button'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    await projectController.deleteProject(project.id);
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Deleted "${project.name}".'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: projectController,
      builder: (context, _) {
        final project = projectController.getProjectById(projectId);
        if (project == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Project Details')),
            body: const Center(
              child: Text('This project is no longer available.'),
            ),
          );
        }

        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final isActive = projectController.activeProjectId == project.id;
        final (statusBg, statusFg) = _statusColors(colors, project.status);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Project Details'),
            actions: [
              IconButton(
                key: const ValueKey('project_detail_edit_button'),
                tooltip: 'Edit project',
                onPressed: () => _editProject(context, project),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                key: const ValueKey('project_detail_delete_button'),
                tooltip: 'Delete project',
                onPressed: () => _confirmDelete(context, project),
                icon: Icon(Icons.delete_outline_rounded, color: colors.error),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            children: [
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        StatusPill(
                          label: project.status.label,
                          icon: project.status.icon,
                          backgroundColor: statusBg,
                          foregroundColor: statusFg,
                        ),
                        if (isActive)
                          StatusPill(
                            label: 'Active',
                            icon: Icons.star_rounded,
                            backgroundColor: colors.primaryContainer,
                            foregroundColor: colors.onPrimaryContainer,
                          ),
                        if (project.isOverdue)
                          StatusPill(
                            label: 'Overdue',
                            icon: Icons.warning_amber_rounded,
                            backgroundColor: colors.errorContainer,
                            foregroundColor: colors.onErrorContainer,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      project.name,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            project.location,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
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
                      'Description',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      project.description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: KpiTile(
                      label: 'Project budget',
                      value: projectController.formatMoney(project.budget),
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: KpiTile(
                      label: 'Duration',
                      value: '${project.durationDays} days',
                      icon: Icons.timelapse_rounded,
                      accentColor: colors.tertiary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Schedule & Metadata',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _InfoRow(
                      label: 'Start date',
                      value: ProjectController.formatDate(project.startDate),
                    ),
                    _InfoRow(
                      label: 'End date',
                      value: ProjectController.formatDate(project.endDate),
                    ),
                    _InfoRow(
                      label: 'Status',
                      value: project.status.label,
                    ),
                    const Divider(height: 22),
                    _InfoRow(
                      label: 'Created',
                      value: ProjectController.formatDate(project.createdAt),
                    ),
                    _InfoRow(
                      label: 'Last updated',
                      value: ProjectController.formatDate(project.updatedAt),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (!isActive) ...[
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await projectController.setActiveProject(project.id);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '"${project.name}" is now the active dashboard project.',
                          ),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    icon: const Icon(Icons.star_outline_rounded),
                    label: const Text('Set as active project'),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: () => _editProject(context, project),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit project'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () => _confirmDelete(context, project),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.error,
                    side: BorderSide(color: colors.error.withValues(alpha: 0.5)),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Delete project'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  (Color, Color) _statusColors(ColorScheme colors, ProjectStatus status) {
    return switch (status) {
      ProjectStatus.planning => (
          colors.surfaceContainerHighest,
          colors.onSurfaceVariant,
        ),
      ProjectStatus.inProgress => (
          colors.primaryContainer,
          colors.onPrimaryContainer,
        ),
      ProjectStatus.onHold => (
          const Color(0xFFD97706).withValues(alpha: 0.14),
          const Color(0xFFB45309),
        ),
      ProjectStatus.completed => (
          const Color(0xFF15803D).withValues(alpha: 0.14),
          const Color(0xFF15803D),
        ),
      ProjectStatus.cancelled => (
          colors.errorContainer,
          colors.onErrorContainer,
        ),
    };
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
