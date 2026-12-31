import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';

/// Manages quotation awards, approved contractor selection, committed budget
/// tracking, award history, and approved/pending change orders.
class AwardsChangeOrdersScreen extends StatefulWidget {
  const AwardsChangeOrdersScreen({
    super.key,
    required this.projectController,
  });

  final ProjectController projectController;

  @override
  State<AwardsChangeOrdersScreen> createState() =>
      _AwardsChangeOrdersScreenState();
}

class _AwardsChangeOrdersScreenState extends State<AwardsChangeOrdersScreen> {
  ChangeOrderStatus? _orderFilter;

  String _formatSigned(double delta) {
    final formatted = widget.projectController.formatMoney(delta.abs());
    if (delta > 0) return '+$formatted';
    if (delta < 0) return '-$formatted';
    return formatted;
  }

  Future<void> _showAwardDialog(QuotationItem quote) async {
    final notesCtrl = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Award Quotation'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Award "${quote.reference}" to ${quote.vendor} for '
              '${widget.projectController.formatMoney(quote.grandTotal)}?',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('award_notes_field'),
              controller: notesCtrl,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Award notes (optional)',
                hintText: 'e.g. Start site prep next Monday',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('award_confirm_button'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Confirm Award'),
          ),
        ],
      ),
    );

    final notes = notesCtrl.text;
    notesCtrl.dispose();

    if (confirmed != true) return;
    final award = await widget.projectController.awardQuotation(
      quotationId: quote.id,
      notes: notes,
    );
    if (award != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Awarded ${award.quotationReference} to ${award.contractor}.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _showNewChangeOrderDialog({AwardRecord? presetAward}) async {
    final awards = widget.projectController.awards;
    if (awards.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Award a quotation first before creating a change order.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final titleCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var selectedAwardId = presetAward?.id ?? awards.first.id;
    var status = ChangeOrderStatus.pending;
    final messenger = ScaffoldMessenger.of(context);

    final created = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('New Change Order'),
          content: Form(
            key: formKey,
            child: SizedBox(
              width: 390,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: selectedAwardId,
                      decoration: const InputDecoration(
                        labelText: 'Awarded contractor',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final award in awards)
                          DropdownMenuItem(
                            value: award.id,
                            child: Text(
                              '${award.contractor} (${award.quotationReference})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setDialogState(() => selectedAwardId = v);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const ValueKey('co_title_field'),
                      controller: titleCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Enter title' : null,
                      decoration: const InputDecoration(
                        labelText: 'Change order title',
                        hintText: 'e.g. Extra 500L booster tank',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const ValueKey('co_reason_field'),
                      controller: reasonCtrl,
                      maxLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Reason / scope impact',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const ValueKey('co_amount_field'),
                      controller: amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      validator: (v) {
                        final clean = (v ?? '').trim().replaceAll(',', '');
                        final parsed = double.tryParse(clean);
                        if (parsed == null || !parsed.isFinite || parsed == 0) {
                          return 'Enter non-zero +/- amount';
                        }
                        return null;
                      },
                      decoration: InputDecoration(
                        labelText:
                            'Cost change (${widget.projectController.currency.code})',
                        helperText: 'Use negative value for a credit/saving',
                        prefixText: '${widget.projectController.currency.symbol} ',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<ChangeOrderStatus>(
                      initialValue: status,
                      decoration: const InputDecoration(
                        labelText: 'Initial status',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final s in ChangeOrderStatus.values)
                          DropdownMenuItem(value: s, child: Text(s.label)),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialogState(() => status = v);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('co_create_confirm_button'),
              onPressed: () {
                if (!(formKey.currentState?.validate() ?? false)) return;
                Navigator.of(context).pop(true);
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );

    final title = titleCtrl.text;
    final reason = reasonCtrl.text;
    final deltaRaw = amountCtrl.text.trim().replaceAll(',', '');
    titleCtrl.dispose();
    reasonCtrl.dispose();
    amountCtrl.dispose();

    if (created != true) return;
    final order = await widget.projectController.createChangeOrder(
      awardId: selectedAwardId,
      title: title,
      reason: reason,
      amountDelta: double.parse(deltaRaw),
      status: status,
    );
    if (order != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Created change order ${order.reference}.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDeleteChangeOrder(ChangeOrder order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete change order?'),
        content: Text('Delete "${order.reference}: ${order.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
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
    if (confirmed != true) return;
    await widget.projectController.deleteChangeOrder(order.id);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.projectController,
      builder: (context, _) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final controller = widget.projectController;
        final formatMoney = controller.formatMoney;

        final projectBudget = controller.summary.totalBudget;
        final committedBase = controller.committedBaseBudget;
        final approvedDelta = controller.approvedChangeOrdersTotal;
        final pendingDelta = controller.pendingChangeOrdersTotal;
        final totalCommitted = controller.totalCommittedBudget;
        final remaining = controller.remainingAfterCommitments;
        final ratio = projectBudget <= 0
            ? 0.0
            : (totalCommitted / projectBudget).clamp(0.0, 1.0);

        final awards = controller.awards;
        final awardableQuotes = controller.quotations
            .where(
              (q) =>
                  q.status != QuotationStatus.declined &&
                  !controller.isQuotationAwarded(q.id),
            )
            .toList();

        final filteredOrders = _orderFilter == null
            ? controller.changeOrders
            : controller.changeOrders
                .where((c) => c.status == _orderFilter)
                .toList();

        const green = Color(0xFF15803D);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Awards & Change Orders'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            children: [
              // Committed budget tracker
              SectionCard(
                key: const ValueKey('awards_committed_budget_card'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Committed Budget',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        StatusPill(
                          label: remaining >= 0 ? 'Within budget' : 'Over budget',
                          backgroundColor: remaining >= 0
                              ? green.withValues(alpha: 0.14)
                              : colors.errorContainer,
                          foregroundColor:
                              remaining >= 0 ? green : colors.onErrorContainer,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      formatMoney(totalCommitted),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: remaining >= 0 ? colors.primary : colors.error,
                      ),
                    ),
                    Text(
                      'of ${formatMoney(projectBudget)} project budget  •  '
                      '${formatMoney(remaining)} remaining',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    RoundedProgressBar(
                      value: ratio,
                      height: 10,
                      color: remaining >= 0 ? colors.primary : colors.error,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        Text(
                          'Base awards: ${formatMoney(committedBase)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Approved COs: ${_formatSigned(approvedDelta)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: green,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Pending COs: ${_formatSigned(pendingDelta)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: const Color(0xFFB45309),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Ready to award section
              if (awardableQuotes.isNotEmpty) ...[
                const SectionHeader(title: 'Select Approved Contractor'),
                const SizedBox(height: 8),
                for (final quote in awardableQuotes) ...[
                  SectionCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${quote.vendor} (${quote.reference})',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${quote.scope}  •  ${formatMoney(quote.grandTotal)}',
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
                        FilledButton(
                          key: ValueKey('award_quote_button_${quote.id}'),
                          onPressed: () => _showAwardDialog(quote),
                          child: const Text('Award'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 12),
              ],

              // Award history
              const SectionHeader(title: 'Award History'),
              const SizedBox(height: 8),
              if (awards.isEmpty)
                const SectionCard(
                  child: Text('No quotations have been awarded yet.'),
                )
              else
                for (final award in awards) ...[
                  SectionCard(
                    key: ValueKey('award_history_card_${award.id}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            StatusPill(
                              label: 'Awarded',
                              icon: Icons.workspace_premium_rounded,
                              backgroundColor: green.withValues(alpha: 0.14),
                              foregroundColor: green,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              award.quotationReference,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              formatMoney(award.awardedAmount),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          award.contractor,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          award.scope,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        if (award.notes.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Notes: ${award.notes}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(
                              Icons.event_available_outlined,
                              size: 14,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Awarded ${ProjectController.formatDate(award.awardedAt)}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () =>
                                  _showNewChangeOrderDialog(presetAward: award),
                              icon: const Icon(Icons.add_rounded, size: 16),
                              label: const Text('Change order'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 16),

              // Change orders header & create
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Change Orders',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    key: const ValueKey('co_new_button'),
                    onPressed: awards.isEmpty
                        ? null
                        : () => _showNewChangeOrderDialog(),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('New CO'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: _orderFilter == null,
                      onSelected: (_) => setState(() => _orderFilter = null),
                    ),
                    for (final status in ChangeOrderStatus.values) ...[
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text(status.label),
                        selected: _orderFilter == status,
                        onSelected: (_) => setState(() => _orderFilter = status),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (filteredOrders.isEmpty)
                const SectionCard(
                  child: Text('No change orders match this filter.'),
                )
              else
                for (final order in filteredOrders) ...[
                  _ChangeOrderCard(
                    order: order,
                    formattedDelta: _formatSigned(order.amountDelta),
                    onApprove: () => controller.updateChangeOrderStatus(
                      order.id,
                      ChangeOrderStatus.approved,
                    ),
                    onReject: () => controller.updateChangeOrderStatus(
                      order.id,
                      ChangeOrderStatus.rejected,
                    ),
                    onDelete: () => _confirmDeleteChangeOrder(order),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        );
      },
    );
  }
}

class _ChangeOrderCard extends StatelessWidget {
  const _ChangeOrderCard({
    required this.order,
    required this.formattedDelta,
    required this.onApprove,
    required this.onReject,
    required this.onDelete,
  });

  final ChangeOrder order;
  final String formattedDelta;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (bg, fg) = switch (order.status) {
      ChangeOrderStatus.approved => (
          const Color(0xFF15803D).withValues(alpha: 0.14),
          const Color(0xFF15803D),
        ),
      ChangeOrderStatus.pending => (
          const Color(0xFFD97706).withValues(alpha: 0.14),
          const Color(0xFFB45309),
        ),
      ChangeOrderStatus.rejected => (
          colors.errorContainer,
          colors.onErrorContainer,
        ),
    };

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                order.reference,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(
                label: order.status.label,
                backgroundColor: bg,
                foregroundColor: fg,
              ),
              const Spacer(),
              Text(
                formattedDelta,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: order.amountDelta > 0
                      ? colors.error
                      : const Color(0xFF15803D),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Delete change order',
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: colors.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            order.title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            '${order.contractor} (${order.quotationReference})'
            '${order.reason.isNotEmpty ? '  •  ${order.reason}' : ''}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          if (order.status == ChangeOrderStatus.pending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: ValueKey('co_reject_${order.id}'),
                    onPressed: onReject,
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: ValueKey('co_approve_${order.id}'),
                    onPressed: onApprove,
                    child: const Text('Approve'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
