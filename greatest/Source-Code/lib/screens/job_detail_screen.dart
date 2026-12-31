import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';
import 'job_form_screen.dart';

/// Displays complete details for a single job with status switcher, edit, and delete.
class JobDetailScreen extends StatelessWidget {
  const JobDetailScreen({
    super.key,
    required this.projectController,
    required this.jobId,
  });

  final ProjectController projectController;
  final String jobId;

  Future<void> _editJob(BuildContext context, JobItem job) async {
    final updated = await Navigator.of(context).push<JobItem>(
      MaterialPageRoute<JobItem>(
        builder: (_) => JobFormScreen(
          projectController: projectController,
          existingJob: job,
        ),
      ),
    );
    if (updated != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Updated "${updated.title}".'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDelete(BuildContext context, JobItem job) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete job?'),
        content: Text(
          'Are you sure you want to delete "${job.title}"? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('job_confirm_delete_button'),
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
    await projectController.deleteJob(job.id);
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Deleted "${job.title}".'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: projectController,
      builder: (context, _) {
        final job = projectController.getJobById(jobId);
        if (job == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Job Details')),
            body: const Center(
              child: Text('This job is no longer available.'),
            ),
          );
        }

        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final (statusBg, statusFg) = _statusColors(colors, job.status);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Job Details'),
            actions: [
              IconButton(
                key: const ValueKey('job_detail_edit_button'),
                tooltip: 'Edit job',
                onPressed: () => _editJob(context, job),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                key: const ValueKey('job_detail_delete_button'),
                tooltip: 'Delete job',
                onPressed: () => _confirmDelete(context, job),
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
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        StatusPill(
                          label: job.status.label,
                          icon: job.status.icon,
                          backgroundColor: statusBg,
                          foregroundColor: statusFg,
                        ),
                        StatusPill(
                          label: job.category,
                          backgroundColor: colors.surfaceContainerHighest,
                          foregroundColor: colors.onSurfaceVariant,
                        ),
                        if (job.isOverdue)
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
                      job.title,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${job.roomName}  •  Contractor: ${job.assignee}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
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
                      job.description.isEmpty
                          ? 'No description added yet.'
                          : job.description,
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
                      label: 'Job budget',
                      value: projectController.formatMoney(job.estimatedCost),
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: KpiTile(
                      label: 'Actual cost',
                      value: projectController.formatMoney(job.actualCost),
                      subtitle: job.actualCost > job.estimatedCost
                          ? 'Over budget'
                          : 'Within budget',
                      icon: Icons.receipt_long_outlined,
                      accentColor: job.actualCost > job.estimatedCost
                          ? colors.error
                          : const Color(0xFF15803D),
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
                      'Schedule & Contractor',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _DetailRow(label: 'Room', value: job.roomName),
                    _DetailRow(label: 'Category', value: job.category),
                    _DetailRow(label: 'Contractor', value: job.assignee),
                    _DetailRow(
                      label: 'Start date',
                      value: job.startDate != null
                          ? ProjectController.formatDate(job.startDate!)
                          : 'Not set',
                    ),
                    _DetailRow(label: 'Deadline', value: job.deadlineDisplay),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Update Status',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final status in JobStatus.values)
                          ChoiceChip(
                            key: ValueKey('job_detail_status_${status.name}'),
                            avatar: Icon(status.icon, size: 16),
                            label: Text(status.label),
                            selected: job.status == status,
                            onSelected: (_) =>
                                projectController.setJobStatus(job.id, status),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: () => _editJob(context, job),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit job'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () => _confirmDelete(context, job),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.error,
                    side: BorderSide(color: colors.error.withValues(alpha: 0.5)),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Delete job'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  (Color, Color) _statusColors(ColorScheme colors, JobStatus status) {
    return switch (status) {
      JobStatus.planned => (
          colors.surfaceContainerHighest,
          colors.onSurfaceVariant,
        ),
      JobStatus.quoted => (
          const Color(0xFF0284C7).withValues(alpha: 0.14),
          const Color(0xFF0369A1),
        ),
      JobStatus.inProgress => (
          colors.primaryContainer,
          colors.onPrimaryContainer,
        ),
      JobStatus.blocked => (
          colors.errorContainer,
          colors.onErrorContainer,
        ),
      JobStatus.done => (
          const Color(0xFF15803D).withValues(alpha: 0.14),
          const Color(0xFF15803D),
        ),
    };
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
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
