import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';

class QuotationScreen extends StatefulWidget {
  const QuotationScreen({
    super.key,
    required this.projectController,
  });

  final ProjectController projectController;

  @override
  State<QuotationScreen> createState() => _QuotationScreenState();
}

class _QuotationScreenState extends State<QuotationScreen> {
  final Set<String> _expandedIds = <String>{};

  @override
  Widget build(BuildContext context) {
    final controller = widget.projectController;
    final quotes = controller.quotations;
    final approvedTotal = quotes
        .where((q) => q.status == QuotationStatus.approved)
        .fold<double>(0, (sum, q) => sum + q.amount);
    final pendingTotal = quotes
        .where((q) => q.status == QuotationStatus.pending)
        .fold<double>(0, (sum, q) => sum + q.amount);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: KpiTile(
                label: 'Approved',
                value: controller.formatMoney(approvedTotal),
                subtitle:
                    '${quotes.where((q) => q.status == QuotationStatus.approved).length} quote(s)',
                icon: Icons.verified_outlined,
                accentColor: const Color(0xFF15803D),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KpiTile(
                label: 'Pending review',
                value: controller.formatMoney(pendingTotal),
                subtitle:
                    '${quotes.where((q) => q.status == QuotationStatus.pending).length} awaiting action',
                icon: Icons.pending_actions_outlined,
                accentColor: const Color(0xFFD97706),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        for (final quote in quotes) ...[
          _QuotationCard(
            quote: quote,
            expanded: _expandedIds.contains(quote.id),
            formatMoney: controller.formatMoney,
            onToggleExpand: () {
              setState(() {
                if (!_expandedIds.remove(quote.id)) {
                  _expandedIds.add(quote.id);
                }
              });
            },
            onApprove: () => controller.updateQuotationStatus(
              quote.id,
              QuotationStatus.approved,
            ),
            onDecline: () => controller.updateQuotationStatus(
              quote.id,
              QuotationStatus.declined,
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _QuotationCard extends StatelessWidget {
  const _QuotationCard({
    required this.quote,
    required this.expanded,
    required this.formatMoney,
    required this.onToggleExpand,
    required this.onApprove,
    required this.onDecline,
  });

  final QuotationItem quote;
  final bool expanded;
  final String Function(double) formatMoney;
  final VoidCallback onToggleExpand;
  final VoidCallback onApprove;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final (statusLabel, bg, fg) = switch (quote.status) {
      QuotationStatus.approved => (
          'Approved',
          const Color(0xFF15803D).withValues(alpha: 0.14),
          const Color(0xFF15803D),
        ),
      QuotationStatus.pending => (
          'Pending',
          const Color(0xFFD97706).withValues(alpha: 0.14),
          const Color(0xFFB45309),
        ),
      QuotationStatus.declined => (
          'Declined',
          colors.errorContainer,
          colors.onErrorContainer,
        ),
      QuotationStatus.draft => (
          'Draft',
          colors.surfaceContainerHighest,
          colors.onSurfaceVariant,
        ),
    };

    return SectionCard(
      onTap: onToggleExpand,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                quote.reference,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(
                label: statusLabel,
                backgroundColor: bg,
                foregroundColor: fg,
              ),
              const Spacer(),
              Text(
                formatMoney(quote.amount),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            quote.vendor,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            quote.scope,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.event_outlined,
                size: 14,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                'Valid until ${quote.validUntil}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Icon(
                expanded
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
          if (expanded) ...[
            const Divider(height: 22),
            Text(
              'Included items',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            for (final line in quote.lineItems)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.circle,
                      size: 6,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        line,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            if (quote.status == QuotationStatus.pending) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onDecline,
                      child: const Text('Decline'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: onApprove,
                      child: const Text('Approve'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}
