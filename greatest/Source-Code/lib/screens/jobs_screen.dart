import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';

class JobsScreen extends StatefulWidget {
  const JobsScreen({
    super.key,
    required this.projectController,
  });

  final ProjectController projectController;

  @override
  State<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends State<JobsScreen> {
  JobStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = widget.projectController;
    final allJobs = controller.jobs;
    final filtered = _filter == null
        ? allJobs
        : allJobs.where((j) => j.status == _filter).toList();
    final completedCount =
        allJobs.where((j) => j.status == JobStatus.completed).length;
    final estimatedTotal =
        allJobs.fold<double>(0, (sum, j) => sum + j.estimatedCost);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: KpiTile(
                label: 'Completed jobs',
                value: '$completedCount / ${allJobs.length}',
                subtitle: 'Tap checkbox to update',
                icon: Icons.task_alt_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KpiTile(
                label: 'Estimated cost',
                value: controller.formatMoney(estimatedTotal),
                subtitle: '${allJobs.length - completedCount} remaining',
                icon: Icons.handyman_outlined,
                accentColor: colors.tertiary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _filter == null,
                onSelected: (_) => setState(() => _filter = null),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('In progress'),
                selected: _filter == JobStatus.inProgress,
                onSelected: (_) =>
                    setState(() => _filter = JobStatus.inProgress),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Pending'),
                selected: _filter == JobStatus.pending,
                onSelected: (_) => setState(() => _filter = JobStatus.pending),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Completed'),
                selected: _filter == JobStatus.completed,
                onSelected: (_) =>
                    setState(() => _filter = JobStatus.completed),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final job in filtered) ...[
          _JobCard(
            job: job,
            formatMoney: controller.formatMoney,
            onToggle: () => controller.toggleJobCompletion(job.id),
          ),
          const SizedBox(height: 10),
        ],
        if (filtered.isEmpty)
          SectionCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No jobs match this filter.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({
    required this.job,
    required this.formatMoney,
    required this.onToggle,
  });

  final JobItem job;
  final String Function(double) formatMoney;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDone = job.status == JobStatus.completed;

    final (priorityLabel, priorityBg, priorityFg) = switch (job.priority) {
      JobPriority.high => (
          'High',
          colors.errorContainer,
          colors.onErrorContainer,
        ),
      JobPriority.medium => (
          'Medium',
          const Color(0xFFD97706).withValues(alpha: 0.14),
          const Color(0xFFB45309),
        ),
      JobPriority.low => (
          'Low',
          colors.surfaceContainerHighest,
          colors.onSurfaceVariant,
        ),
    };

    return SectionCard(
      padding: const EdgeInsets.fromLTRB(8, 12, 16, 12),
      onTap: onToggle,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            key: ValueKey('job_checkbox_${job.id}'),
            value: isDone,
            onChanged: (_) => onToggle(),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  job.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    decoration: isDone ? TextDecoration.lineThrough : null,
                    color: isDone ? colors.onSurfaceVariant : colors.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${job.roomName}  •  ${job.assignee}  •  Due ${job.dueDate}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    StatusPill(
                      label: priorityLabel,
                      backgroundColor: priorityBg,
                      foregroundColor: priorityFg,
                    ),
                    const SizedBox(width: 8),
                    StatusPill(
                      label: isDone
                          ? 'Completed'
                          : job.status == JobStatus.inProgress
                              ? 'In progress'
                              : 'Pending',
                      backgroundColor: isDone
                          ? const Color(0xFF15803D).withValues(alpha: 0.14)
                          : colors.primaryContainer.withValues(alpha: 0.7),
                      foregroundColor: isDone
                          ? const Color(0xFF15803D)
                          : colors.onPrimaryContainer,
                    ),
                    const Spacer(),
                    Text(
                      formatMoney(job.estimatedCost),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
