import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../utils/csv_exporter.dart';
import '../widgets/summary_ui.dart';
import 'job_detail_screen.dart';
import 'project_detail_screen.dart';
import 'room_detail_screen.dart';

enum _SearchScope { all, rooms, jobs, timeline, projects }

enum _GlobalSort {
  nameAsc(label: 'Name (A–Z)'),
  budgetDesc(label: 'Budget (High–Low)'),
  dateAsc(label: 'Date (Soonest)');

  const _GlobalSort({required this.label});
  final String label;
}

/// Global search, filtering, sorting, date-range filtering, and CSV export
/// across Rooms, Jobs, Timeline records, and Projects.
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({
    super.key,
    required this.projectController,
    required this.onNavigateSection,
  });

  final ProjectController projectController;
  final ValueChanged<AppSection> onNavigateSection;

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final _queryController = TextEditingController();
  String _query = '';
  _SearchScope _scope = _SearchScope.all;
  _GlobalSort _sort = _GlobalSort.nameAsc;
  DateTimeRange? _dateRange;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  bool _matchesDateRange(DateTime? start, DateTime? end) {
    final range = _dateRange;
    if (range == null) return true;
    if (start == null && end == null) return false;
    final s = start ?? end!;
    final e = end ?? start!;
    final rs = DateTime(range.start.year, range.start.month, range.start.day);
    final re = DateTime(range.end.year, range.end.month, range.end.day);
    final sd = DateTime(s.year, s.month, s.day);
    final ed = DateTime(e.year, e.month, e.day);
    return !ed.isBefore(rs) && !sd.isAfter(re);
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
      initialDateRange: _dateRange ??
          DateTimeRange(
            start: DateTime(now.year, now.month, 1),
            end: DateTime(now.year, now.month + 1, 1),
          ),
    );
    if (picked == null || !mounted) return;
    setState(() => _dateRange = picked);
  }

  void _exportCurrentResults({
    required List<RoomItem> rooms,
    required List<JobItem> jobs,
    required List<TimelineMilestone> milestones,
  }) {
    final (title, file, csv, count) = switch (_scope) {
      _SearchScope.rooms => (
          'Export Filtered Rooms CSV',
          'rooms_filtered.csv',
          CsvExporter.exportRooms(rooms),
          rooms.length,
        ),
      _SearchScope.jobs => (
          'Export Filtered Jobs CSV',
          'jobs_filtered.csv',
          CsvExporter.exportJobs(jobs),
          jobs.length,
        ),
      _ => (
          'Export Timeline CSV',
          'timeline_filtered.csv',
          CsvExporter.exportTimeline(jobs: jobs, milestones: milestones),
          jobs.length + milestones.length,
        ),
    };

    CsvExporter.showExportDialog(
      context,
      title: title,
      filename: file,
      csvContent: csv,
      recordCount: count,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = widget.projectController;
    final q = _query.trim().toLowerCase();

    final rooms = (_scope == _SearchScope.all || _scope == _SearchScope.rooms)
        ? controller.rooms.where((r) {
            if (_dateRange != null) return true;
            if (q.isEmpty) return true;
            return r.name.toLowerCase().contains(q) ||
                r.category.toLowerCase().contains(q) ||
                r.description.toLowerCase().contains(q);
          }).toList()
        : <RoomItem>[];

    // If a query is active, also filter rooms even when a date range is set.
    if (q.isNotEmpty) {
      rooms.retainWhere(
        (r) =>
            r.name.toLowerCase().contains(q) ||
            r.category.toLowerCase().contains(q) ||
            r.description.toLowerCase().contains(q),
      );
    }

    final jobs = (_scope == _SearchScope.all ||
            _scope == _SearchScope.jobs ||
            _scope == _SearchScope.timeline)
        ? controller.jobs.where((j) {
            if (!_matchesDateRange(j.startDate, j.deadline)) return false;
            if (q.isEmpty) return true;
            return j.title.toLowerCase().contains(q) ||
                j.roomName.toLowerCase().contains(q) ||
                j.category.toLowerCase().contains(q) ||
                j.assignee.toLowerCase().contains(q) ||
                j.description.toLowerCase().contains(q);
          }).toList()
        : <JobItem>[];

    final milestones =
        (_scope == _SearchScope.all || _scope == _SearchScope.timeline)
            ? controller.milestones.where((m) {
                if (q.isEmpty) return true;
                return m.title.toLowerCase().contains(q) ||
                    m.phase.toLowerCase().contains(q) ||
                    m.owner.toLowerCase().contains(q) ||
                    m.summary.toLowerCase().contains(q);
              }).toList()
            : <TimelineMilestone>[];

    final projects =
        (_scope == _SearchScope.all || _scope == _SearchScope.projects)
            ? controller.projects.where((p) {
                if (!_matchesDateRange(p.startDate, p.endDate)) return false;
                if (q.isEmpty) return true;
                return p.name.toLowerCase().contains(q) ||
                    p.location.toLowerCase().contains(q) ||
                    p.description.toLowerCase().contains(q);
              }).toList()
            : <ProjectItem>[];

    // Apply sorting.
    switch (_sort) {
      case _GlobalSort.nameAsc:
        rooms.sort((a, b) => a.name.compareTo(b.name));
        jobs.sort((a, b) => a.title.compareTo(b.title));
        projects.sort((a, b) => a.name.compareTo(b.name));
      case _GlobalSort.budgetDesc:
        rooms.sort((a, b) => b.allocatedBudget.compareTo(a.allocatedBudget));
        jobs.sort((a, b) => b.estimatedCost.compareTo(a.estimatedCost));
        projects.sort((a, b) => b.budget.compareTo(a.budget));
      case _GlobalSort.dateAsc:
        jobs.sort((a, b) {
          final ad = a.deadline ?? DateTime(2099);
          final bd = b.deadline ?? DateTime(2099);
          return ad.compareTo(bd);
        });
        projects.sort((a, b) => a.endDate.compareTo(b.endDate));
    }

    final totalCount =
        rooms.length + jobs.length + milestones.length + projects.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Global Search'),
        actions: [
          IconButton(
            key: const ValueKey('global_search_export_csv_button'),
            tooltip: 'Export CSV',
            onPressed: () => _exportCurrentResults(
              rooms: rooms,
              jobs: jobs,
              milestones: milestones,
            ),
            icon: const Icon(Icons.download_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          TextField(
            key: const ValueKey('global_search_input'),
            controller: _queryController,
            autofocus: true,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'Search rooms, jobs, timeline, or projects',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _queryController.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.close_rounded, size: 18),
                    )
                  : null,
              filled: true,
              fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.45),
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
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final scope in _SearchScope.values) ...[
                  ChoiceChip(
                    key: ValueKey('global_scope_${scope.name}'),
                    label: Text(
                      scope.name[0].toUpperCase() + scope.name.substring(1),
                    ),
                    selected: _scope == scope,
                    onSelected: (_) => setState(() => _scope = scope),
                  ),
                  if (scope != _SearchScope.projects) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PopupMenuButton<_GlobalSort>(
                key: const ValueKey('global_sort_button'),
                onSelected: (value) => setState(() => _sort = value),
                itemBuilder: (context) => [
                  for (final s in _GlobalSort.values)
                    PopupMenuItem(value: s, child: Text(s.label)),
                ],
                child: Chip(
                  avatar: const Icon(Icons.sort_rounded, size: 16),
                  label: Text('Sort: ${_sort.label}'),
                ),
              ),
              ActionChip(
                key: const ValueKey('global_date_filter_button'),
                avatar: const Icon(Icons.date_range_outlined, size: 16),
                label: Text(
                  _dateRange == null
                      ? 'Date range'
                      : '${ProjectController.formatDate(_dateRange!.start)} → ${ProjectController.formatDate(_dateRange!.end)}',
                ),
                onPressed: _pickDateRange,
              ),
              if (_dateRange != null)
                ActionChip(
                  avatar: const Icon(Icons.close_rounded, size: 16),
                  label: const Text('Clear dates'),
                  onPressed: () => setState(() => _dateRange = null),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '$totalCount matching result${totalCount == 1 ? '' : 's'}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          if (projects.isNotEmpty) ...[
            const SectionHeader(title: 'Projects'),
            const SizedBox(height: 6),
            for (final project in projects) ...[
              SectionCard(
                padding: const EdgeInsets.all(14),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ProjectDetailScreen(
                      projectController: controller,
                      projectId: project.id,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.folder_outlined, color: colors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            project.name,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${project.location}  •  ${project.status.label}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      controller.formatMoney(project.budget),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
          if (rooms.isNotEmpty) ...[
            const SizedBox(height: 6),
            const SectionHeader(title: 'Rooms'),
            const SizedBox(height: 6),
            for (final room in rooms) ...[
              SectionCard(
                padding: const EdgeInsets.all(14),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RoomDetailScreen(
                      projectController: controller,
                      roomId: room.id,
                      onOpenJobs: () => onNavigateSectionSafe(
                        context,
                        AppSection.jobs,
                      ),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(room.icon, color: colors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            room.name,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${room.category}  •  ${room.status.label}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      controller.formatMoney(room.allocatedBudget),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
          if (jobs.isNotEmpty) ...[
            const SizedBox(height: 6),
            const SectionHeader(title: 'Jobs'),
            const SizedBox(height: 6),
            for (final job in jobs) ...[
              SectionCard(
                padding: const EdgeInsets.all(14),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => JobDetailScreen(
                      projectController: controller,
                      jobId: job.id,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(job.status.icon, color: colors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            job.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${job.roomName}  •  ${job.assignee}  •  Due ${job.deadlineDisplay}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      controller.formatMoney(job.estimatedCost),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
          if (milestones.isNotEmpty) ...[
            const SizedBox(height: 6),
            const SectionHeader(title: 'Timeline Milestones'),
            const SizedBox(height: 6),
            for (final milestone in milestones) ...[
              SectionCard(
                padding: const EdgeInsets.all(14),
                onTap: () => onNavigateSectionSafe(
                  context,
                  AppSection.timeline,
                ),
                child: Row(
                  children: [
                    Icon(Icons.timeline_rounded, color: colors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${milestone.phase}: ${milestone.title}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${milestone.dateRange}  •  ${milestone.owner}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
          if (totalCount == 0)
            SectionCard(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'No matching records found. Try another keyword or clear your filters.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void onNavigateSectionSafe(BuildContext context, AppSection section) {
    Navigator.of(context).pop();
    widget.onNavigateSection(section);
  }
}
