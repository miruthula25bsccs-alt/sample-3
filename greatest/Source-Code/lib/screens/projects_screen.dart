import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';
import 'project_detail_screen.dart';
import 'project_form_screen.dart';

/// Complete project management directory supporting create, view, edit, delete,
/// search, status filtering, and selecting the active dashboard project.
class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({
    super.key,
    required this.projectController,
  });

  final ProjectController projectController;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  ProjectStatus? _statusFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreateForm() async {
    final created = await Navigator.of(context).push<ProjectItem>(
      MaterialPageRoute<ProjectItem>(
        builder: (_) => ProjectFormScreen(
          projectController: widget.projectController,
        ),
      ),
    );
    if (created != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Created "${created.name}".'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openEditForm(ProjectItem project) async {
    final updated = await Navigator.of(context).push<ProjectItem>(
      MaterialPageRoute<ProjectItem>(
        builder: (_) => ProjectFormScreen(
          projectController: widget.projectController,
          existingProject: project,
        ),
      ),
    );
    if (updated != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Updated "${updated.name}".'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openDetails(ProjectItem project) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProjectDetailScreen(
          projectController: widget.projectController,
          projectId: project.id,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(ProjectItem project) async {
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

    if (confirmed != true || !mounted) return;
    await widget.projectController.deleteProject(project.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Deleted "${project.name}".'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = widget.projectController;
    final allProjects = controller.projects;
    final query = _searchQuery.trim().toLowerCase();

    final filtered = allProjects.where((p) {
      if (_statusFilter != null && p.status != _statusFilter) return false;
      if (query.isEmpty) return true;
      return p.name.toLowerCase().contains(query) ||
          p.location.toLowerCase().contains(query) ||
          p.description.toLowerCase().contains(query);
    }).toList();

    final activeCount =
        allProjects.where((p) => p.status == ProjectStatus.inProgress).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: KpiTile(
                label: 'Projects',
                value: '${allProjects.length}',
                subtitle: '$activeCount in progress',
                icon: Icons.folder_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KpiTile(
                label: 'Total portfolio',
                value: controller.formatMoney(controller.totalPortfolioBudget),
                subtitle: 'Combined budget',
                icon: Icons.account_balance_wallet_outlined,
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
                key: const ValueKey('projects_search_field'),
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Search projects or location',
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
                key: const ValueKey('projects_create_button'),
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
                selected: _statusFilter == null,
                onSelected: (_) => setState(() => _statusFilter = null),
              ),
              for (final status in ProjectStatus.values) ...[
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(status.label),
                  selected: _statusFilter == status,
                  onSelected: (_) => setState(() => _statusFilter = status),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          SectionCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                children: [
                  Icon(
                    Icons.folder_off_outlined,
                    size: 40,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    allProjects.isEmpty
                        ? 'No projects yet'
                        : 'No projects match your filter',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    allProjects.isEmpty
                        ? 'Create your first project to track budget, dates, and status.'
                        : 'Try clearing your search or selecting another status.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _openCreateForm,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Create project'),
                  ),
                ],
              ),
            ),
          )
        else
          for (final project in filtered) ...[
            _ProjectCard(
              project: project,
              isActive: controller.activeProjectId == project.id,
              formatMoney: controller.formatMoney,
              onTap: () => _openDetails(project),
              onEdit: () => _openEditForm(project),
              onDelete: () => _confirmDelete(project),
              onSetActive: () => controller.setActiveProject(project.id),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.isActive,
    required this.formatMoney,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onSetActive,
  });

  final ProjectItem project;
  final bool isActive;
  final String Function(double) formatMoney;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onSetActive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (statusBg, statusFg) = switch (project.status) {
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

    return SectionCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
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
                        backgroundColor: colors.primary.withValues(alpha: 0.14),
                        foregroundColor: colors.primary,
                      ),
                    if (project.isOverdue)
                      StatusPill(
                        label: 'Overdue',
                        backgroundColor: colors.errorContainer,
                        foregroundColor: colors.onErrorContainer,
                      ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Project actions',
                onSelected: (value) {
                  switch (value) {
                    case 'view':
                      onTap();
                    case 'active':
                      onSetActive();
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
                  if (!isActive)
                    const PopupMenuItem(
                      value: 'active',
                      child: Text('Set as active'),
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
          const SizedBox(height: 8),
          Text(
            project.name,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            project.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 15,
                color: colors.primary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  project.location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                formatMoney(project.budget),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 14,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                '${ProjectController.formatDate(project.startDate)}  →  ${ProjectController.formatDate(project.endDate)}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Text(
                '${project.durationDays} days',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
