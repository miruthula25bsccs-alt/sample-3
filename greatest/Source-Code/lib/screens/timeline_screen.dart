import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../utils/csv_exporter.dart';
import '../utils/schedule_analyzer.dart';
import '../widgets/summary_ui.dart';
import 'job_detail_screen.dart';

enum _TimelineViewMode { chronological, gantt }

enum _TimelineFilter { all, overdue, conflicts, active, done }

enum _TimelineSort {
  deadlineAsc(label: 'Deadline (Soonest)'),
  startAsc(label: 'Start date'),
  progressDesc(label: 'Progress (High–Low)'),
  nameAsc(label: 'Name (A–Z)');

  const _TimelineSort({required this.label});
  final String label;
}

enum _GanttZoom {
  compact(label: 'Compact', dayWidth: 20),
  normal(label: 'Normal', dayWidth: 30),
  detailed(label: 'Detailed', dayWidth: 42);

  const _GanttZoom({
    required this.label,
    required this.dayWidth,
  });

  final String label;
  final double dayWidth;
}

/// Interactive chronological and Gantt-style project timeline displaying
/// tasks, deadlines, progress, overdue alerts, and schedule conflicts.
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({
    super.key,
    required this.projectController,
    this.referenceDate,
  });

  final ProjectController projectController;

  /// Optional override for deterministic overdue calculations in tests.
  final DateTime? referenceDate;

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  _TimelineViewMode _viewMode = _TimelineViewMode.chronological;
  _TimelineFilter _filter = _TimelineFilter.all;
  _TimelineSort _sort = _TimelineSort.deadlineAsc;
  _GanttZoom _zoom = _GanttZoom.normal;
  DateTimeRange? _dateRange;
  String? _selectedJobId;
  bool _showConflicts = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickDateRange() async {
    final now = widget.referenceDate ?? DateTime.now();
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

  bool _matchesDateRange(JobItem job, DateTime ref) {
    final range = _dateRange;
    if (range == null) return true;
    final (start, end) = ScheduleAnalyzer.spanForJob(job, ref);
    final rs = ScheduleAnalyzer.dateOnly(range.start);
    final re = ScheduleAnalyzer.dateOnly(range.end);
    return !end.isBefore(rs) && !start.isAfter(re);
  }

  void _openJobDetail(JobItem job) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => JobDetailScreen(
          projectController: widget.projectController,
          jobId: job.id,
        ),
      ),
    );
  }

  List<JobItem> _applyFilter(
    ScheduleReport report,
  ) {
    final query = _searchQuery.trim().toLowerCase();
    final list = report.scheduledJobs.where((job) {
      final matchesStatus = switch (_filter) {
        _TimelineFilter.all => true,
        _TimelineFilter.overdue => report.isOverdue(job),
        _TimelineFilter.conflicts => report.hasConflict(job),
        _TimelineFilter.active => !job.isDone,
        _TimelineFilter.done => job.isDone,
      };
      if (!matchesStatus) return false;
      if (!_matchesDateRange(job, report.referenceDate)) return false;
      if (query.isEmpty) return true;
      return job.title.toLowerCase().contains(query) ||
          job.roomName.toLowerCase().contains(query) ||
          job.category.toLowerCase().contains(query) ||
          job.assignee.toLowerCase().contains(query);
    }).toList();

    switch (_sort) {
      case _TimelineSort.deadlineAsc:
        // Already sorted chronologically by deadline in ScheduleAnalyzer.
        break;
      case _TimelineSort.startAsc:
        list.sort((a, b) {
          final (as, _) = ScheduleAnalyzer.spanForJob(a, report.referenceDate);
          final (bs, _) = ScheduleAnalyzer.spanForJob(b, report.referenceDate);
          return as.compareTo(bs);
        });
      case _TimelineSort.progressDesc:
        list.sort(
          (a, b) => ScheduleAnalyzer.progressForJob(b)
              .compareTo(ScheduleAnalyzer.progressForJob(a)),
        );
      case _TimelineSort.nameAsc:
        list.sort((a, b) => a.title.compareTo(b.title));
    }

    return list;
  }

  Color _statusColor(ColorScheme colors, JobStatus status) {
    return switch (status) {
      JobStatus.done => const Color(0xFF15803D),
      JobStatus.inProgress => colors.primary,
      JobStatus.quoted => const Color(0xFF0284C7),
      JobStatus.blocked => colors.error,
      JobStatus.planned => colors.outline,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = widget.projectController;
    final report = ScheduleAnalyzer.analyze(
      controller.jobs,
      referenceDate: widget.referenceDate,
    );
    final filteredJobs = _applyFilter(report);
    final milestones = controller.milestones;
    final overallPercent = (controller.summary.overallProgress * 100).round();
    final completedPhases =
        milestones.where((m) => m.status == MilestoneStatus.completed).length;

    JobItem? selectedJob;
    if (_selectedJobId != null) {
      for (final job in filteredJobs) {
        if (job.id == _selectedJobId) {
          selectedJob = job;
          break;
        }
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        // Schedule progress summary card.
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Schedule Progress',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '$overallPercent%',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              RoundedProgressBar(
                value: controller.summary.overallProgress,
                height: 10,
              ),
              const SizedBox(height: 10),
              Text(
                '$completedPhases of ${milestones.length} phases done  •  '
                '${report.scheduledJobs.length} scheduled task${report.scheduledJobs.length == 1 ? '' : 's'}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // KPI row highlighting overdue and schedule conflicts.
        Row(
          children: [
            Expanded(
              child: KpiTile(
                key: const ValueKey('timeline_overdue_kpi'),
                label: 'Overdue tasks',
                value: '${report.overdueJobs.length}',
                subtitle: report.overdueJobs.isEmpty
                    ? 'On schedule'
                    : 'Needs attention',
                icon: Icons.event_busy_outlined,
                accentColor: report.overdueJobs.isEmpty
                    ? const Color(0xFF15803D)
                    : colors.error,
                onTap: () => setState(() => _filter = _TimelineFilter.overdue),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KpiTile(
                key: const ValueKey('timeline_conflicts_kpi'),
                label: 'Conflicts',
                value: '${report.conflicts.length}',
                subtitle: report.conflicts.isEmpty
                    ? 'No overlaps'
                    : 'Tap to inspect',
                icon: Icons.warning_amber_rounded,
                accentColor: report.conflicts.isEmpty
                    ? const Color(0xFF15803D)
                    : const Color(0xFFD97706),
                onTap: () =>
                    setState(() => _filter = _TimelineFilter.conflicts),
              ),
            ),
          ],
        ),
        if (report.conflicts.isNotEmpty) ...[
          const SizedBox(height: 14),
          _ConflictsCard(
            conflicts: report.conflicts,
            expanded: _showConflicts,
            onToggle: () => setState(() => _showConflicts = !_showConflicts),
            onOpenJob: _openJobDetail,
          ),
        ],
        const SizedBox(height: 16),
        // Mode switcher: Chronological vs Gantt.
        SegmentedButton<_TimelineViewMode>(
          key: const ValueKey('timeline_view_toggle'),
          segments: const [
            ButtonSegment(
              value: _TimelineViewMode.chronological,
              label: Text('Chronological'),
              icon: Icon(Icons.view_agenda_outlined),
            ),
            ButtonSegment(
              value: _TimelineViewMode.gantt,
              label: Text('Gantt Chart'),
              icon: Icon(Icons.view_timeline_outlined),
            ),
          ],
          selected: {_viewMode},
          onSelectionChanged: (selection) {
            setState(() => _viewMode = selection.first);
          },
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('timeline_search_field'),
          controller: _searchController,
          onChanged: (value) => setState(() => _searchQuery = value),
          decoration: InputDecoration(
            hintText: 'Search tasks, contractor, or room',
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
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PopupMenuButton<_TimelineSort>(
              key: const ValueKey('timeline_sort_button'),
              onSelected: (value) => setState(() => _sort = value),
              itemBuilder: (context) => [
                for (final s in _TimelineSort.values)
                  PopupMenuItem(value: s, child: Text(s.label)),
              ],
              child: Chip(
                avatar: const Icon(Icons.sort_rounded, size: 16),
                label: Text(_sort.label),
              ),
            ),
            ActionChip(
              key: const ValueKey('timeline_date_filter_button'),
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
                label: const Text('Clear'),
                onPressed: () => setState(() => _dateRange = null),
              ),
            ActionChip(
              key: const ValueKey('timeline_export_csv_button'),
              avatar: const Icon(Icons.download_outlined, size: 16),
              label: const Text('Export CSV'),
              onPressed: () => CsvExporter.showExportDialog(
                context,
                title: 'Export Timeline CSV',
                filename: 'timeline.csv',
                csvContent: CsvExporter.exportTimeline(
                  jobs: filteredJobs,
                  milestones: milestones,
                  referenceDate: report.referenceDate,
                ),
                recordCount: filteredJobs.length + milestones.length,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Task filter chips.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _filterChip(_TimelineFilter.all, 'All (${report.scheduledJobs.length})'),
              const SizedBox(width: 8),
              _filterChip(_TimelineFilter.overdue, 'Overdue (${report.overdueJobs.length})'),
              const SizedBox(width: 8),
              _filterChip(
                _TimelineFilter.conflicts,
                'Conflicts (${report.conflictingJobIds.length})',
              ),
              const SizedBox(width: 8),
              _filterChip(
                _TimelineFilter.active,
                'Active (${report.scheduledJobs.where((j) => !j.isDone).length})',
              ),
              const SizedBox(width: 8),
              _filterChip(
                _TimelineFilter.done,
                'Done (${report.scheduledJobs.where((j) => j.isDone).length})',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_viewMode == _TimelineViewMode.gantt) ...[
          _buildGanttView(
            context: context,
            report: report,
            jobs: filteredJobs,
            selectedJob: selectedJob,
          ),
        ] else ...[
          const SectionHeader(title: 'Scheduled Tasks (Chronological)'),
          const SizedBox(height: 8),
          if (filteredJobs.isEmpty)
            SectionCard(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  'No tasks match this timeline filter.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            for (var i = 0; i < filteredJobs.length; i++)
              _ChronologicalTaskRow(
                job: filteredJobs[i],
                isLast: i == filteredJobs.length - 1,
                isOverdue: report.isOverdue(filteredJobs[i]),
                hasConflict: report.hasConflict(filteredJobs[i]),
                progress: ScheduleAnalyzer.progressForJob(filteredJobs[i]),
                statusColor: _statusColor(colors, filteredJobs[i].status),
                referenceDate: report.referenceDate,
                onTap: () => _openJobDetail(filteredJobs[i]),
              ),
          const SizedBox(height: 22),
          const SectionHeader(title: 'Project Phases & Milestones'),
          const SizedBox(height: 10),
          for (var i = 0; i < milestones.length; i++)
            _MilestoneRow(
              milestone: milestones[i],
              isLast: i == milestones.length - 1,
              onToggleCheckpoint: (cpIdx) => controller
                  .toggleMilestoneCheckpoint(milestones[i].id, cpIdx),
            ),
        ],
        const SizedBox(height: 20),
        _ScheduleHistoryCard(
          history: controller.scheduleHistory,
          canUndo: controller.canUndoScheduleChange,
          onUndo: () async {
            final undone = await controller.undoLastScheduleChange();
            if (!context.mounted || undone == null) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Undid: $undone'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _filterChip(_TimelineFilter value, String label) {
    return ChoiceChip(
      key: ValueKey('timeline_filter_${value.name}'),
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  Widget _buildGanttView({
    required BuildContext context,
    required ScheduleReport report,
    required List<JobItem> jobs,
    required JobItem? selectedJob,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const labelWidth = 148.0;
    const rowHeight = 58.0;
    final dayWidth = _zoom.dayWidth;
    final totalDays = report.totalDays;
    final chartWidth = totalDays * dayWidth;
    final todayOffset = report.referenceDate
            .difference(report.rangeStart)
            .inDays *
        dayWidth;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Gantt Schedule',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (final z in _GanttZoom.values) ...[
              ChoiceChip(
                label: Text(z.label),
                visualDensity: VisualDensity.compact,
                selected: _zoom == z,
                onSelected: (_) => setState(() => _zoom = z),
              ),
              if (z != _GanttZoom.detailed) const SizedBox(width: 6),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (jobs.isEmpty)
          SectionCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'No tasks match this timeline filter.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          )
        else
          SectionCard(
            padding: const EdgeInsets.all(0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SingleChildScrollView(
                key: const ValueKey('timeline_gantt_scroll'),
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: labelWidth + chartWidth,
                  child: Column(
                    children: [
                      // Header timeline axis.
                      Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest
                              .withValues(alpha: 0.55),
                          border: Border(
                            bottom: BorderSide(color: colors.outlineVariant),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: labelWidth,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Task',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: chartWidth,
                              child: Stack(
                                children: [
                                  for (var d = 0; d < totalDays; d++)
                                    Positioned(
                                      left: d * dayWidth,
                                      top: 0,
                                      bottom: 0,
                                      width: dayWidth,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          border: Border(
                                            left: BorderSide(
                                              color: colors.outlineVariant
                                                  .withValues(
                                                alpha: d % 7 == 0 ? 0.65 : 0.2,
                                              ),
                                            ),
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: (dayWidth >= 28 || d % 2 == 0)
                                            ? Text(
                                                _axisDayLabel(
                                                  report.rangeStart.add(
                                                    Duration(days: d),
                                                  ),
                                                ),
                                                style: theme
                                                    .textTheme.labelSmall
                                                    ?.copyWith(
                                                  fontSize: 10,
                                                  color: colors.onSurfaceVariant,
                                                  fontWeight: d % 7 == 0
                                                      ? FontWeight.w700
                                                      : FontWeight.w400,
                                                ),
                                              )
                                            : null,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Task rows.
                      for (var i = 0; i < jobs.length; i++)
                        Builder(
                          builder: (context) {
                            final job = jobs[i];
                            final (start, end) = ScheduleAnalyzer.spanForJob(
                              job,
                              report.referenceDate,
                            );
                            final startOffset = start
                                    .difference(report.rangeStart)
                                    .inDays *
                                dayWidth;
                            final spanDays =
                                (end.difference(start).inDays + 1).clamp(1, 365);
                            final barWidth =
                                (spanDays * dayWidth).clamp(16.0, chartWidth);
                            final isOverdue = report.isOverdue(job);
                            final hasConflict = report.hasConflict(job);
                            final isSelected = _selectedJobId == job.id;
                            final baseColor = isOverdue
                                ? colors.error
                                : _statusColor(colors, job.status);
                            final progress =
                                ScheduleAnalyzer.progressForJob(job);

                            return InkWell(
                              onTap: () =>
                                  setState(() => _selectedJobId = job.id),
                              onDoubleTap: () => _openJobDetail(job),
                              child: Container(
                                height: rowHeight,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? colors.primaryContainer
                                          .withValues(alpha: 0.25)
                                      : null,
                                  border: Border(
                                    bottom: i < jobs.length - 1
                                        ? BorderSide(
                                            color: colors.outlineVariant
                                                .withValues(alpha: 0.45),
                                          )
                                        : BorderSide.none,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: labelWidth,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      alignment: Alignment.centerLeft,
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            job.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  job.assignee,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: theme
                                                      .textTheme.labelSmall
                                                      ?.copyWith(
                                                    color:
                                                        colors.onSurfaceVariant,
                                                  ),
                                                ),
                                              ),
                                              if (hasConflict)
                                                const Icon(
                                                  Icons.warning_amber_rounded,
                                                  size: 13,
                                                  color: Color(0xFFD97706),
                                                ),
                                              if (isOverdue)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    left: 2,
                                                  ),
                                                  child: Icon(
                                                    Icons.event_busy_rounded,
                                                    size: 13,
                                                    color: colors.error,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(
                                      width: chartWidth,
                                      child: Stack(
                                        children: [
                                          // Vertical grid ticks.
                                          for (var d = 0; d < totalDays; d += 7)
                                            Positioned(
                                              left: d * dayWidth,
                                              top: 0,
                                              bottom: 0,
                                              child: Container(
                                                width: 1,
                                                color: colors.outlineVariant
                                                    .withValues(alpha: 0.35),
                                              ),
                                            ),
                                          // Today reference marker line.
                                          if (todayOffset >= 0 &&
                                              todayOffset <= chartWidth)
                                            Positioned(
                                              left: todayOffset + (dayWidth / 2),
                                              top: 0,
                                              bottom: 0,
                                              child: Container(
                                                width: 1.5,
                                                color: colors.tertiary
                                                    .withValues(alpha: 0.8),
                                              ),
                                            ),
                                          // Gantt task bar with progress fill.
                                          Positioned(
                                            left: startOffset.clamp(
                                              0.0,
                                              (chartWidth - barWidth)
                                                  .clamp(0.0, chartWidth),
                                            ),
                                            top: 14,
                                            width: barWidth,
                                            height: 30,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: baseColor.withValues(
                                                  alpha: 0.22,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: hasConflict
                                                      ? const Color(0xFFD97706)
                                                      : baseColor,
                                                  width: hasConflict ? 2 : 1,
                                                ),
                                              ),
                                              child: Stack(
                                                children: [
                                                  FractionallySizedBox(
                                                    widthFactor: progress,
                                                    child: Container(
                                                      decoration: BoxDecoration(
                                                        color: baseColor
                                                            .withValues(
                                                          alpha: 0.72,
                                                        ),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                      ),
                                                    ),
                                                  ),
                                                  Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 6,
                                                    ),
                                                    child: Align(
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      child: Text(
                                                        '${(progress * 100).round()}%',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: theme.textTheme
                                                            .labelSmall
                                                            ?.copyWith(
                                                          color: Colors.white,
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
        if (selectedJob != null)
          _SelectedTaskInspector(
            job: selectedJob,
            isOverdue: report.isOverdue(selectedJob),
            hasConflict: report.hasConflict(selectedJob),
            referenceDate: report.referenceDate,
            onOpenDetails: () => _openJobDetail(selectedJob),
          )
        else
          Text(
            'Tip: Scroll horizontally to pan dates. Tap a bar to inspect it, or double-tap to open details.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            _LegendDot(color: const Color(0xFF15803D), label: 'Done'),
            _LegendDot(color: colors.primary, label: 'In progress'),
            const _LegendDot(color: Color(0xFF0284C7), label: 'Quoted'),
            _LegendDot(color: colors.error, label: 'Blocked / Overdue'),
            const _LegendDot(color: Color(0xFFD97706), label: 'Conflict border'),
          ],
        ),
      ],
    );
  }

  String _axisDayLabel(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return date.day == 1 ? '$m/$d' : '${date.day}';
  }
}

class _ConflictsCard extends StatelessWidget {
  const _ConflictsCard({
    required this.conflicts,
    required this.expanded,
    required this.onToggle,
    required this.onOpenJob,
  });

  final List<ScheduleConflict> conflicts;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<JobItem> onOpenJob;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const amber = Color(0xFFD97706);

    return Container(
      key: const ValueKey('timeline_conflicts_banner'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: amber.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: amber.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(10),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: amber, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${conflicts.length} schedule conflict${conflicts.length == 1 ? '' : 's'} detected',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                Icon(
                  expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
          if (expanded) ...[
            const SizedBox(height: 10),
            for (final conflict in conflicts.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: () => onOpenJob(conflict.firstJob),
                  borderRadius: BorderRadius.circular(8),
                  child: Text(
                    '• ${conflict.reasonLabel}: "${conflict.firstJob.title}" '
                    'overlaps "${conflict.secondJob.title}" '
                    '(${conflict.overlapDays}d)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            if (conflicts.length > 4)
              Text(
                '+ ${conflicts.length - 4} more conflict(s) in filter view.',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _SelectedTaskInspector extends StatelessWidget {
  const _SelectedTaskInspector({
    required this.job,
    required this.isOverdue,
    required this.hasConflict,
    required this.referenceDate,
    required this.onOpenDetails,
  });

  final JobItem job;
  final bool isOverdue;
  final bool hasConflict;
  final DateTime referenceDate;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (start, end) = ScheduleAnalyzer.spanForJob(job, referenceDate);

    return SectionCard(
      padding: const EdgeInsets.all(14),
      onTap: onOpenDetails,
      child: Row(
        children: [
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
                const SizedBox(height: 2),
                Text(
                  '${ProjectController.formatDate(start)} → ${ProjectController.formatDate(end)}  •  ${job.assignee}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (isOverdue || hasConflict) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      if (isOverdue)
                        StatusPill(
                          label: 'Overdue',
                          backgroundColor: colors.errorContainer,
                          foregroundColor: colors.onErrorContainer,
                        ),
                      if (hasConflict)
                        StatusPill(
                          label: 'Conflict',
                          backgroundColor:
                              const Color(0xFFD97706).withValues(alpha: 0.14),
                          foregroundColor: const Color(0xFFB45309),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          TextButton(
            onPressed: onOpenDetails,
            child: const Text('Open'),
          ),
        ],
      ),
    );
  }
}

class _ChronologicalTaskRow extends StatelessWidget {
  const _ChronologicalTaskRow({
    required this.job,
    required this.isLast,
    required this.isOverdue,
    required this.hasConflict,
    required this.progress,
    required this.statusColor,
    required this.referenceDate,
    required this.onTap,
  });

  final JobItem job;
  final bool isLast;
  final bool isOverdue;
  final bool hasConflict;
  final double progress;
  final Color statusColor;
  final DateTime referenceDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (start, end) = ScheduleAnalyzer.spanForJob(job, referenceDate);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: isOverdue ? colors.error : statusColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isOverdue ? Icons.priority_high_rounded : job.status.icon,
                    size: 13,
                    color: Colors.white,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: colors.outlineVariant.withValues(alpha: 0.65),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
              child: SectionCard(
                onTap: onTap,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${ProjectController.formatDate(start)} → ${ProjectController.formatDate(end)}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: isOverdue ? colors.error : colors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        StatusPill(
                          label: job.status.label,
                          backgroundColor: statusColor.withValues(alpha: 0.14),
                          foregroundColor: statusColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      job.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${job.roomName}  •  ${job.assignee}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (isOverdue || hasConflict || job.dependsOn.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (job.dependsOn.isNotEmpty)
                            StatusPill(
                              label:
                                  '${job.dependsOn.length} dep${job.dependsOn.length == 1 ? '' : 's'}',
                              icon: Icons.link_rounded,
                              backgroundColor: colors.surfaceContainerHighest,
                              foregroundColor: colors.onSurfaceVariant,
                            ),
                          if (isOverdue)
                            StatusPill(
                              label: 'Overdue',
                              icon: Icons.event_busy_rounded,
                              backgroundColor: colors.errorContainer,
                              foregroundColor: colors.onErrorContainer,
                            ),
                          if (hasConflict)
                            StatusPill(
                              label: 'Schedule conflict',
                              icon: Icons.warning_amber_rounded,
                              backgroundColor:
                                  const Color(0xFFD97706).withValues(alpha: 0.14),
                              foregroundColor: const Color(0xFFB45309),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: RoundedProgressBar(
                            value: progress,
                            height: 6,
                            color: isOverdue ? colors.error : statusColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${(progress * 100).round()}%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isOverdue ? colors.error : statusColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({
    required this.milestone,
    required this.isLast,
    required this.onToggleCheckpoint,
  });

  final TimelineMilestone milestone;
  final bool isLast;
  final ValueChanged<int> onToggleCheckpoint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final (nodeColor, nodeIcon, statusLabel, pillBg, pillFg) =
        switch (milestone.status) {
      MilestoneStatus.completed => (
          const Color(0xFF15803D),
          Icons.check_rounded,
          'Completed',
          const Color(0xFF15803D).withValues(alpha: 0.14),
          const Color(0xFF15803D),
        ),
      MilestoneStatus.active => (
          colors.primary,
          Icons.timelapse_rounded,
          'Active',
          colors.primaryContainer,
          colors.onPrimaryContainer,
        ),
      MilestoneStatus.upcoming => (
          colors.outlineVariant,
          Icons.schedule_rounded,
          'Upcoming',
          colors.surfaceContainerHighest,
          colors.onSurfaceVariant,
        ),
    };

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: nodeColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    nodeIcon,
                    size: 14,
                    color: milestone.status == MilestoneStatus.upcoming
                        ? colors.onSurfaceVariant
                        : Colors.white,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: colors.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
              child: SectionCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          milestone.phase,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(
                          label: statusLabel,
                          backgroundColor: pillBg,
                          foregroundColor: pillFg,
                        ),
                        const Spacer(),
                        Text(
                          milestone.dateRange,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      milestone.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      milestone.summary,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: RoundedProgressBar(
                            value: milestone.progress,
                            height: 6,
                            color: milestone.status == MilestoneStatus.completed
                                ? const Color(0xFF15803D)
                                : colors.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${(milestone.progress * 100).round()}%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: milestone.status == MilestoneStatus.completed
                                ? const Color(0xFF15803D)
                                : colors.primary,
                          ),
                        ),
                      ],
                    ),
                    if (milestone.checkpoints.isNotEmpty) ...[
                      const Divider(height: 18),
                      Text(
                        'Checkpoints (${milestone.completedCheckpointsCount}/${milestone.checkpoints.length})',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (var ci = 0; ci < milestone.checkpoints.length; ci++)
                        InkWell(
                          key: ValueKey('checkpoint_${milestone.id}_$ci'),
                          onTap: () => onToggleCheckpoint(ci),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Icon(
                                  milestone.checkpoints[ci].completed
                                      ? Icons.check_box_rounded
                                      : Icons.check_box_outline_blank_rounded,
                                  size: 18,
                                  color: milestone.checkpoints[ci].completed
                                      ? const Color(0xFF15803D)
                                      : colors.onSurfaceVariant,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    milestone.checkpoints[ci].label,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      decoration:
                                          milestone.checkpoints[ci].completed
                                              ? TextDecoration.lineThrough
                                              : null,
                                      color: milestone.checkpoints[ci].completed
                                          ? colors.onSurfaceVariant
                                          : colors.onSurface,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleHistoryCard extends StatelessWidget {
  const _ScheduleHistoryCard({
    required this.history,
    required this.canUndo,
    required this.onUndo,
  });

  final List<ScheduleHistoryEntry> history;
  final bool canUndo;
  final VoidCallback onUndo;

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '${ProjectController.formatDate(local)} $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final recent = history.reversed.take(5).toList();

    return SectionCard(
      key: const ValueKey('timeline_history_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history_rounded, color: colors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Change History',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('timeline_undo_button'),
                onPressed: canUndo ? onUndo : null,
                icon: const Icon(Icons.undo_rounded, size: 17),
                label: const Text('Undo'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (recent.isEmpty)
            Text(
              'No dependency or schedule changes recorded yet.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            )
          else
            for (var i = 0; i < recent.length; i++) ...[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recent[i].description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    _formatTime(recent[i].timestamp),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  for (final note in recent[i].adjustedNotes)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '  • $note',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                        ),
                      ),
                    ),
                ],
              ),
              if (i < recent.length - 1) const Divider(height: 16),
            ],
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ],
    );
  }
}
