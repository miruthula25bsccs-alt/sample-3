import 'package:material_ui/material_ui.dart';

import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({
    super.key,
    required this.projectController,
  });

  final ProjectController projectController;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final summary = projectController.summary;
    final categoryTotals = projectController.expensesByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxCategory = categoryTotals.isEmpty
        ? 1.0
        : categoryTotals
            .map((e) => e.value)
            .reduce((a, b) => a > b ? a : b);
    final usagePercent = (summary.budgetUsageRatio * 100).round();
    final progressPercent = (summary.overallProgress * 100).round();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: KpiTile(
                label: 'Budget used',
                value: '$usagePercent%',
                subtitle:
                    '${projectController.formatMoney(summary.totalExpenses)} of ${projectController.formatMoney(summary.totalBudget)}',
                icon: Icons.pie_chart_outline_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KpiTile(
                label: 'Overall progress',
                value: '$progressPercent%',
                subtitle:
                    '${summary.completedJobs}/${summary.totalJobs} jobs completed',
                icon: Icons.trending_up_rounded,
                accentColor: colors.tertiary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Expenses by Category',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Committed spend across payment categories',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < categoryTotals.length; i++) ...[
                _CategoryBar(
                  label: categoryTotals[i].key,
                  amount: projectController.formatMoney(categoryTotals[i].value),
                  ratio: (categoryTotals[i].value / maxCategory).clamp(0.0, 1.0),
                  color: i == 0
                      ? colors.primary
                      : i == 1
                          ? colors.tertiary
                          : colors.secondary,
                ),
                if (i < categoryTotals.length - 1) const SizedBox(height: 14),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Room Budget vs Progress',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Compare spending utilization against room completion',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < projectController.rooms.length; i++) ...[
                Builder(
                  builder: (context) {
                    final room = projectController.rooms[i];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                room.name,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              '${projectController.formatMoney(room.spentAmount)} / ${projectController.formatMoney(room.allocatedBudget)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: RoundedProgressBar(
                                value: room.budgetRatio,
                                height: 7,
                                color: colors.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 44,
                              child: Text(
                                '${(room.progress * 100).round()}%',
                                textAlign: TextAlign.end,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.tertiary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
                if (i < projectController.rooms.length - 1)
                  const SizedBox(height: 14),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Summary Totals',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              _SummaryRow(
                label: 'Total project budget',
                value: projectController.formatMoney(summary.totalBudget),
              ),
              _SummaryRow(
                label: 'Paid expenses',
                value: projectController.formatMoney(summary.paidExpenses),
              ),
              _SummaryRow(
                label: 'Pending payments',
                value: projectController.formatMoney(summary.pendingExpenses),
              ),
              _SummaryRow(
                label: 'Overdue payments',
                value: projectController.formatMoney(summary.overdueExpenses),
              ),
              const Divider(height: 20),
              _SummaryRow(
                label: 'Remaining budget',
                value: projectController.formatMoney(summary.remainingBudget),
                emphasize: true,
              ),
              _SummaryRow(
                label: 'Shopping list estimate',
                value: projectController.formatMoney(summary.shoppingTotal),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.label,
    required this.amount,
    required this.ratio,
    required this.color,
  });

  final String label;
  final String amount;
  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              amount,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        RoundedProgressBar(value: ratio, height: 9, color: color),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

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
                color: emphasize ? colors.onSurface : colors.onSurfaceVariant,
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: emphasize ? colors.primary : colors.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
