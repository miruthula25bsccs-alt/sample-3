import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';

class TimelineScreen extends StatelessWidget {
  const TimelineScreen({
    super.key,
    required this.projectController,
  });

  final ProjectController projectController;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final milestones = projectController.milestones;
    final overallPercent =
        (projectController.summary.overallProgress * 100).round();
    final completedPhases =
        milestones.where((m) => m.status == MilestoneStatus.completed).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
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
                value: projectController.summary.overallProgress,
                height: 10,
              ),
              const SizedBox(height: 10),
              Text(
                '$completedPhases of ${milestones.length} phases completed  •  Target handover Feb 04',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < milestones.length; i++)
          _TimelineRow(
            milestone: milestones[i],
            isLast: i == milestones.length - 1,
          ),
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.milestone,
    required this.isLast,
  });

  final TimelineMilestone milestone;
  final bool isLast;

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
            width: 34,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: nodeColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    nodeIcon,
                    size: 16,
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
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
              child: SectionCard(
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
                    const SizedBox(height: 8),
                    Text(
                      milestone.title,
                      style: theme.textTheme.titleMedium?.copyWith(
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
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.group_outlined,
                          size: 15,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          milestone.owner,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${(milestone.progress * 100).round()}%',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    RoundedProgressBar(
                      value: milestone.progress,
                      height: 7,
                      color: milestone.status == MilestoneStatus.completed
                          ? const Color(0xFF15803D)
                          : colors.primary,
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
