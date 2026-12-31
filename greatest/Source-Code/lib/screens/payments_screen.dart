import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({
    super.key,
    required this.projectController,
  });

  final ProjectController projectController;

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  PaymentStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = widget.projectController;
    final summary = controller.summary;
    final filtered = _filter == null
        ? controller.payments
        : controller.payments.where((p) => p.status == _filter).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: KpiTile(
                label: 'Paid',
                value: controller.formatMoney(summary.paidExpenses),
                subtitle: 'Cleared payments',
                icon: Icons.check_circle_outline_rounded,
                accentColor: const Color(0xFF15803D),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KpiTile(
                label: 'Pending / Overdue',
                value: controller.formatMoney(
                  summary.pendingExpenses + summary.overdueExpenses,
                ),
                subtitle:
                    '${controller.formatMoney(summary.overdueExpenses)} overdue',
                icon: Icons.schedule_rounded,
                accentColor: const Color(0xFFD97706),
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
                label: const Text('Paid'),
                selected: _filter == PaymentStatus.paid,
                onSelected: (_) => setState(() => _filter = PaymentStatus.paid),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Pending'),
                selected: _filter == PaymentStatus.pending,
                onSelected: (_) =>
                    setState(() => _filter = PaymentStatus.pending),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Overdue'),
                selected: _filter == PaymentStatus.overdue,
                onSelected: (_) =>
                    setState(() => _filter = PaymentStatus.overdue),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final payment in filtered) ...[
          _PaymentCard(
            payment: payment,
            formatMoney: controller.formatMoney,
          ),
          const SizedBox(height: 10),
        ],
        if (filtered.isEmpty)
          SectionCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No payments match this status filter.',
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

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({
    required this.payment,
    required this.formatMoney,
  });

  final PaymentItem payment;
  final String Function(double) formatMoney;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final (statusLabel, bg, fg, icon) = switch (payment.status) {
      PaymentStatus.paid => (
          'Paid',
          const Color(0xFF15803D).withValues(alpha: 0.14),
          const Color(0xFF15803D),
          Icons.check_circle_outline_rounded,
        ),
      PaymentStatus.pending => (
          'Pending',
          const Color(0xFFD97706).withValues(alpha: 0.14),
          const Color(0xFFB45309),
          Icons.schedule_rounded,
        ),
      PaymentStatus.overdue => (
          'Overdue',
          colors.errorContainer,
          colors.onErrorContainer,
          Icons.warning_amber_rounded,
        ),
    };

    return SectionCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: fg, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  payment.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${payment.vendor}  •  ${payment.method}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    StatusPill(
                      label: statusLabel,
                      backgroundColor: bg,
                      foregroundColor: fg,
                    ),
                    const SizedBox(width: 8),
                    StatusPill(
                      label: payment.category,
                      backgroundColor: colors.surfaceContainerHighest,
                      foregroundColor: colors.onSurfaceVariant,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatMoney(payment.amount),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                payment.date,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
