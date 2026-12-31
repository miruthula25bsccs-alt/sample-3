import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';
import 'job_detail_screen.dart';
import 'job_form_screen.dart';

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
  final _searchController = TextEditingController();
  String _searchQuery = '';
  JobStatus? _filter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreateForm() async {
    final created = await Navigator.of(context).push<JobItem>(
      MaterialPageRoute<JobItem>(
        builder: (_) => JobFormScreen(
          projectController: widget.projectController,
        ),
      ),
    );
    if (created != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Created "${created.title}".'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openEditForm(JobItem job) async {
    final updated = await Navigator.of(context).push<JobItem>(
      MaterialPageRoute<JobItem>(
        builder: (_) => JobFormScreen(
          projectController: widget.projectController,
          existingJob: job,
        ),
      ),
    );
    if (updated != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Updated "${updated.title}".'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openDetails(JobItem job) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => JobDetailScreen(
          projectController: widget.projectController,
          jobId: job.id,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(JobItem job) async {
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

    if (confirmed != true || !mounted) return;
    await widget.projectController.deleteJob(job.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Deleted "${job.title}".'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = widget.projectController;
    final allJobs = controller.jobs;
    final query = _searchQuery.trim().toLowerCase();

    final filtered = allJobs.where((j) {
      if (_filter != null && j.status != _filter) return false;
      if (query.isEmpty) return true;
      return j.title.toLowerCase().contains(query) ||
          j.roomName.toLowerCase().contains(query) ||
          j.category.toLowerCase().contains(query) ||
          j.assignee.toLowerCase().contains(query) ||
          j.description.toLowerCase().contains(query);
    }).toList();

    final doneCount = allJobs.where((j) => j.status == JobStatus.done).length;
    final totalBudget =
        allJobs.fold<double>(0, (sum, j) => sum + j.estimatedCost);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: KpiTile(
                label: 'Done jobs',
                value: '$doneCount / ${allJobs.length}',
                subtitle: '${allJobs.length - doneCount} open',
                icon: Icons.task_alt_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KpiTile(
                label: 'Total budget',
                value: controller.formatMoney(totalBudget),
                subtitle:
                    '${allJobs.where((j) => j.status == JobStatus.blocked).length} blocked',
                icon: Icons.handyman_outlined,
                accentColor: colors.tertiary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('jobs_search_field'),
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Search jobs, room, or contractor',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                  isDense: true,
                  filled: true,
                  fillColor:
                      colors.surfaceContainerHighest.withValues(alpha: 0.45),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.outlineVariant),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.outlineVariant),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 46,
              child: FilledButton.icon(
                key: const ValueKey('jobs_create_button'),
                onPressed: _openCreateForm,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('New'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _filter == null,
                onSelected: (_) => setState(() => _filter = null),
              ),
              for (final status in JobStatus.values) ...[
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(status.label),
                  selected: _filter == status,
                  onSelected: (_) => setState(() => _filter = status),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final job in filtered) ...[
          _JobCard(
            job: job,
            formatMoney: controller.formatMoney,
            onTap: () => _openDetails(job),
            onToggle: () => controller.toggleJobCompletion(job.id),
            onEdit: () => _openEditForm(job),
            onDelete: () => _confirmDelete(job),
          ),
          const SizedBox(height: 10),
        ],
        if (filtered.isEmpty)
          SectionCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Column(
                children: [
                  Icon(
                    Icons.handyman_outlined,
                    size: 40,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    allJobs.isEmpty
                        ? 'No jobs created yet'
                        : 'No jobs match your search or status',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    allJobs.isEmpty
                        ? 'Create a job to assign contractors, budgets, and deadlines.'
                        : 'Try clearing your search or selecting another status filter.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _openCreateForm,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Create job'),
                  ),
                ],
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
    required this.onTap,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final JobItem job;
  final String Function(double) formatMoney;
  final VoidCallback onTap;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDone = job.status == JobStatus.done;

    final (statusBg, statusFg) = switch (job.status) {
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

    return SectionCard(
      padding: const EdgeInsets.fromLTRB(6, 10, 8, 12),
      onTap: onTap,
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
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          job.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            decoration:
                                isDone ? TextDecoration.lineThrough : null,
                            color: isDone
                                ? colors.onSurfaceVariant
                                : colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Job actions',
                      onSelected: (value) {
                        switch (value) {
                          case 'view':
                            onTap();
                          case 'edit':
                            onEdit();
                          case 'delete':
                            onDelete();
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'view',
                          child: Text('View details'),
                        ),
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit'),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Delete',
                            style: TextStyle(color: colors.error),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Text(
                  '${job.roomName}  •  ${job.assignee}  •  Due ${job.deadlineDisplay}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (job.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    job.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(
                    children: [
                      StatusPill(
                        label: job.status.label,
                        icon: job.status.icon,
                        backgroundColor: statusBg,
                        foregroundColor: statusFg,
                      ),
                      const SizedBox(width: 6),
                      StatusPill(
                        label: job.category,
                        backgroundColor: colors.surfaceContainerHighest,
                        foregroundColor: colors.onSurfaceVariant,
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
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
