import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.onCalculate,
    this.projectController,
    this.onNavigate,
    this.onOpenHistory,
    this.onOpenGuide,
    this.username,
    this.onOpenAccount,
    this.onLogout,
    this.showHeader = true,
  });

  final VoidCallback onCalculate;
  final ProjectController? projectController;
  final ValueChanged<AppSection>? onNavigate;
  final VoidCallback? onOpenHistory;
  final VoidCallback? onOpenGuide;
  final String? username;
  final VoidCallback? onOpenAccount;
  final VoidCallback? onLogout;
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = projectController;
    final hasUsername = username != null && username!.isNotEmpty;

    return SafeArea(
      top: showHeader,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          if (showHeader) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'RainWater',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Collection & project planner',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      if (hasUsername) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Signed in as $username',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (onOpenAccount != null)
                  IconButton(
                    key: const ValueKey('dashboard_account_button'),
                    tooltip: 'Account & session',
                    onPressed: onOpenAccount,
                    icon: const Icon(Icons.account_circle_outlined),
                  ),
                if (onLogout != null)
                  IconButton(
                    key: const ValueKey('dashboard_logout_button'),
                    tooltip: 'Sign out',
                    onPressed: onLogout,
                    icon: const Icon(Icons.logout_rounded),
                  ),
              ],
            ),
            const SizedBox(height: 20),
          ] else if (hasUsername) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Signed in as $username',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          _buildHeroCard(colors),
          if (controller != null) ...[
            if (controller.activeProject != null) ...[
              const SizedBox(height: 16),
              _buildActiveProjectBanner(context, controller, controller.activeProject!),
            ],
            const SizedBox(height: 20),
            _buildSummarySection(context, controller),
            const SizedBox(height: 20),
            _buildQuickNavSection(context, controller),
            const SizedBox(height: 20),
            _buildUpcomingJobsSection(context, controller),
          ],
          const SizedBox(height: 20),
          _buildToolsStrip(context),
        ],
      ),
    );
  }

  Widget _buildHeroCard(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.primary, colors.tertiary],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'READY TO PLAN?',
            style: TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Estimate your rainwater potential',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onCalculate,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: colors.primary,
            ),
            icon: const Icon(Icons.calculate),
            label: const Text('Start calculation'),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveProjectBanner(
    BuildContext context,
    ProjectController controller,
    ProjectItem project,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SectionCard(
      key: const ValueKey('dashboard_active_project_card'),
      onTap: () => onNavigate?.call(AppSection.projects),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.folder_rounded, color: colors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'ACTIVE PROJECT',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusPill(
                      label: project.status.label,
                      backgroundColor: colors.primaryContainer,
                      foregroundColor: colors.onPrimaryContainer,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  project.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${project.location}  •  ${ProjectController.formatDate(project.startDate)} → ${ProjectController.formatDate(project.endDate)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () => onNavigate?.call(AppSection.projects),
            child: const Text('Manage'),
          ),
        ],
      ),
    );
  }

  Widget _buildSummarySection(
    BuildContext context,
    ProjectController controller,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final summary = controller.summary;
    final usagePercent = (summary.budgetUsageRatio * 100).round();
    final progressPercent = (summary.overallProgress * 100).round();
    final isHighUsage =
        controller.budgetAlertsEnabled && summary.budgetUsageRatio >= 0.7;

    final paidFraction = summary.totalBudget <= 0
        ? 0.0
        : (summary.paidExpenses / summary.totalBudget).clamp(0.0, 1.0);
    final pendingFraction = summary.totalBudget <= 0
        ? 0.0
        : ((summary.pendingExpenses + summary.overdueExpenses) /
                summary.totalBudget)
            .clamp(0.0, 1.0 - paidFraction);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Project Overview',
          actionLabel: 'View reports',
          onAction: () => onNavigate?.call(AppSection.reports),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 600;
            final tiles = [
              KpiTile(
                key: const ValueKey('summary_budget_tile'),
                label: 'Project budget',
                value: controller.formatMoney(summary.totalBudget),
                subtitle: '${summary.totalRooms} rooms allocated',
                icon: Icons.account_balance_wallet_outlined,
                onTap: () => onNavigate?.call(AppSection.reports),
              ),
              KpiTile(
                key: const ValueKey('summary_expenses_tile'),
                label: 'Total expenses',
                value: controller.formatMoney(summary.totalExpenses),
                subtitle: '$usagePercent% of budget',
                icon: Icons.receipt_long_outlined,
                accentColor: isHighUsage ? const Color(0xFFD97706) : colors.secondary,
                onTap: () => onNavigate?.call(AppSection.payments),
              ),
              KpiTile(
                key: const ValueKey('summary_remaining_tile'),
                label: 'Remaining',
                value: controller.formatMoney(summary.remainingBudget),
                subtitle: summary.remainingBudget >= 0
                    ? 'Available balance'
                    : 'Over budget',
                icon: Icons.savings_outlined,
                accentColor: summary.remainingBudget >= 0
                    ? const Color(0xFF15803D)
                    : colors.error,
                onTap: () => onNavigate?.call(AppSection.payments),
              ),
              KpiTile(
                key: const ValueKey('summary_progress_tile'),
                label: 'Overall progress',
                value: '$progressPercent%',
                subtitle: '${summary.completedJobs}/${summary.totalJobs} jobs done',
                icon: Icons.trending_up_rounded,
                accentColor: colors.tertiary,
                onTap: () => onNavigate?.call(AppSection.timeline),
              ),
            ];

            if (isWide) {
              return Row(
                children: [
                  for (var i = 0; i < tiles.length; i++) ...[
                    Expanded(child: tiles[i]),
                    if (i < tiles.length - 1) const SizedBox(width: 12),
                  ],
                ],
              );
            }

            return Column(
              children: [
                Row(
                  children: [
                    Expanded(child: tiles[0]),
                    const SizedBox(width: 12),
                    Expanded(child: tiles[1]),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: tiles[2]),
                    const SizedBox(width: 12),
                    Expanded(child: tiles[3]),
                  ],
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        SectionCard(
          onTap: () => onNavigate?.call(AppSection.payments),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Budget & Expenses Breakdown',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (isHighUsage)
                    StatusPill(
                      label: '$usagePercent% used',
                      icon: Icons.warning_amber_rounded,
                      backgroundColor:
                          const Color(0xFFD97706).withValues(alpha: 0.14),
                      foregroundColor: const Color(0xFFB45309),
                    )
                  else
                    StatusPill(
                      label: 'On track',
                      icon: Icons.check_circle_outline_rounded,
                      backgroundColor:
                          const Color(0xFF15803D).withValues(alpha: 0.14),
                      foregroundColor: const Color(0xFF15803D),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: SizedBox(
                  height: 12,
                  child: Row(
                    children: [
                      if (paidFraction > 0)
                        Expanded(
                          flex: (paidFraction * 1000).round().clamp(1, 1000),
                          child: Container(color: colors.primary),
                        ),
                      if (pendingFraction > 0)
                        Expanded(
                          flex: (pendingFraction * 1000).round().clamp(1, 1000),
                          child: Container(color: const Color(0xFFD97706)),
                        ),
                      if (paidFraction + pendingFraction < 1)
                        Expanded(
                          flex: ((1 - paidFraction - pendingFraction) * 1000)
                              .round()
                              .clamp(1, 1000),
                          child: Container(
                            color: colors.surfaceContainerHighest,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  _LegendItem(
                    color: colors.primary,
                    label: 'Paid ${controller.formatMoney(summary.paidExpenses)}',
                  ),
                  _LegendItem(
                    color: const Color(0xFFD97706),
                    label:
                        'Pending ${controller.formatMoney(summary.pendingExpenses + summary.overdueExpenses)}',
                  ),
                  _LegendItem(
                    color: colors.outlineVariant,
                    label:
                        'Remaining ${controller.formatMoney(summary.remainingBudget)}',
                  ),
                ],
              ),
              const Divider(height: 24),
              Row(
                children: [
                  Text(
                    'Completion progress',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$progressPercent%  •  ${summary.completedRooms}/${summary.totalRooms} rooms done',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              RoundedProgressBar(value: summary.overallProgress, height: 10),
            ],
          ),
        ),
        Builder(
          builder: (context) {
            final report = controller.progressReport;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (report.warningMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    key: const ValueKey('dashboard_spend_progress_warning'),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: (report.hasProjectWarning
                              ? colors.error
                              : const Color(0xFFD97706))
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: (report.hasProjectWarning
                                ? colors.error
                                : const Color(0xFFD97706))
                            .withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: report.hasProjectWarning
                              ? colors.error
                              : const Color(0xFFB45309),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Spending vs. Progress Warning',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: report.hasProjectWarning
                                      ? colors.error
                                      : const Color(0xFFB45309),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                report.warningMessage!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SectionCard(
                  key: const ValueKey('dashboard_room_progress_card'),
                  onTap: () => onNavigate?.call(AppSection.rooms),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Room Progress & Checkpoints',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          StatusPill(
                            label:
                                '${report.checkpointsCompleted}/${report.checkpointsTotal} checkpoints',
                            backgroundColor: colors.primaryContainer,
                            foregroundColor: colors.onPrimaryContainer,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      for (final r in report.rooms) ...[
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                r.room.name,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (r.hasSpendingWarning)
                              const Padding(
                                padding: EdgeInsets.only(right: 6),
                                child: Icon(
                                  Icons.warning_amber_rounded,
                                  size: 14,
                                  color: Color(0xFFD97706),
                                ),
                              ),
                            Text(
                              '${r.progressPct}%  •  ${r.spendPct}% spent',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: r.hasSpendingWarning
                                    ? const Color(0xFFB45309)
                                    : colors.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        RoundedProgressBar(
                          value: r.progressPct / 100.0,
                          height: 6,
                          color: r.hasSpendingWarning
                              ? const Color(0xFFD97706)
                              : colors.primary,
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildQuickNavSection(
    BuildContext context,
    ProjectController controller,
  ) {
    final summary = controller.summary;
    final items = <_QuickNavItem>[
      _QuickNavItem(
        section: AppSection.rooms,
        badge: '${summary.totalRooms} spaces',
      ),
      _QuickNavItem(
        section: AppSection.jobs,
        badge: '${summary.completedJobs}/${summary.totalJobs} done',
      ),
      _QuickNavItem(
        section: AppSection.timeline,
        badge: '${controller.milestones.length} phases',
      ),
      _QuickNavItem(
        section: AppSection.quotation,
        badge: '${summary.pendingQuotations} pending',
      ),
      _QuickNavItem(
        section: AppSection.payments,
        badge: '${controller.payments.length} entries',
      ),
      _QuickNavItem(
        section: AppSection.shopping,
        badge:
            '${summary.purchasedShoppingCount}/${summary.totalShoppingCount} bought',
      ),
      _QuickNavItem(
        section: AppSection.reports,
        badge: 'Analytics',
      ),
      _QuickNavItem(
        section: AppSection.settings,
        badge: controller.currency.code,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Project Modules'),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final crossAxisCount = constraints.maxWidth >= 680 ? 4 : 2;
            final spacing = 12.0;
            final itemWidth =
                (constraints.maxWidth - (spacing * (crossAxisCount - 1))) /
                    crossAxisCount;

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final item in items)
                  SizedBox(
                    width: itemWidth,
                    child: _QuickNavCard(
                      item: item,
                      onTap: () => onNavigate?.call(item.section),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildUpcomingJobsSection(
    BuildContext context,
    ProjectController controller,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final upcoming = controller.jobs
        .where((j) => j.status != JobStatus.done)
        .take(3)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Active Jobs',
          actionLabel: 'See all',
          onAction: () => onNavigate?.call(AppSection.jobs),
        ),
        const SizedBox(height: 8),
        SectionCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: upcoming.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle, color: colors.primary),
                      const SizedBox(width: 10),
                      const Text('All scheduled jobs are completed!'),
                    ],
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < upcoming.length; i++) ...[
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                        leading: Checkbox(
                          value: upcoming[i].status == JobStatus.done,
                          onChanged: (_) =>
                              controller.toggleJobCompletion(upcoming[i].id),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        title: Text(
                          upcoming[i].title,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${upcoming[i].roomName}  •  Due ${upcoming[i].dueDate}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        trailing: Text(
                          controller.formatMoney(upcoming[i].estimatedCost),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.primary,
                          ),
                        ),
                      ),
                      if (i < upcoming.length - 1) const Divider(height: 1),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildToolsStrip(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'RainWater Tools'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ActionChip(
              key: const ValueKey('tool_calculate_chip'),
              avatar: Icon(Icons.calculate_outlined, size: 18, color: colors.primary),
              label: const Text('Calculate'),
              onPressed: onCalculate,
            ),
            if (onOpenHistory != null)
              ActionChip(
                key: const ValueKey('tool_history_chip'),
                avatar: Icon(Icons.history_outlined, size: 18, color: colors.primary),
                label: const Text('History'),
                onPressed: onOpenHistory,
              ),
            if (onOpenGuide != null)
              ActionChip(
                key: const ValueKey('tool_guide_chip'),
                avatar: Icon(Icons.menu_book_outlined, size: 18, color: colors.primary),
                label: const Text('Guide'),
                onPressed: onOpenGuide,
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Existing calculator, history, and harvesting guide remain available.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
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
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
              ),
        ),
      ],
    );
  }
}

class _QuickNavItem {
  const _QuickNavItem({
    required this.section,
    required this.badge,
  });

  final AppSection section;
  final String badge;
}

class _QuickNavCard extends StatelessWidget {
  const _QuickNavCard({
    required this.item,
    required this.onTap,
  });

  final _QuickNavItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SectionCard(
      key: ValueKey('quick_nav_${item.section.name}'),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              item.section.icon,
              size: 20,
              color: colors.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.section.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  item.badge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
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
