import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';
import 'awards_change_orders_screen.dart';
import 'quotation_form_screen.dart';

/// Displays complete contractor quotation details, itemized scope, cost
/// breakdown, exclusions, warranty, deposit, validity, and actions.
class QuotationDetailScreen extends StatelessWidget {
  const QuotationDetailScreen({
    super.key,
    required this.projectController,
    required this.quotationId,
  });

  final ProjectController projectController;
  final String quotationId;

  Future<void> _editQuote(BuildContext context, QuotationItem quote) async {
    final updated = await Navigator.of(context).push<QuotationItem>(
      MaterialPageRoute<QuotationItem>(
        builder: (_) => QuotationFormScreen(
          projectController: projectController,
          existingQuotation: quote,
        ),
      ),
    );
    if (updated != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Updated ${updated.reference}.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDelete(BuildContext context, QuotationItem quote) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete quotation?'),
        content: Text(
          'Are you sure you want to delete quotation "${quote.reference}" from ${quote.vendor}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('quote_confirm_delete_button'),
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

    if (confirmed != true || !context.mounted) return;
    await projectController.deleteQuotation(quote.id);
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Deleted ${quote.reference}.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: projectController,
      builder: (context, _) {
        final quote = projectController.getQuotationById(quotationId);
        if (quote == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Quotation Details')),
            body: const Center(
              child: Text('This quotation is no longer available.'),
            ),
          );
        }

        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final formatMoney = projectController.formatMoney;
        final (bg, fg) = switch (quote.status) {
          QuotationStatus.approved => (
              const Color(0xFF15803D).withValues(alpha: 0.14),
              const Color(0xFF15803D),
            ),
          QuotationStatus.pending => (
              const Color(0xFFD97706).withValues(alpha: 0.14),
              const Color(0xFFB45309),
            ),
          QuotationStatus.declined => (
              colors.errorContainer,
              colors.onErrorContainer,
            ),
          QuotationStatus.draft => (
              colors.surfaceContainerHighest,
              colors.onSurfaceVariant,
            ),
        };

        final isAwarded = projectController.isQuotationAwarded(quote.id);

        return Scaffold(
          appBar: AppBar(
            title: Text(quote.reference),
            actions: [
              IconButton(
                key: const ValueKey('quote_detail_edit_button'),
                tooltip: 'Edit quotation',
                onPressed: () => _editQuote(context, quote),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                key: const ValueKey('quote_detail_delete_button'),
                tooltip: 'Delete quotation',
                onPressed: () => _confirmDelete(context, quote),
                icon: Icon(Icons.delete_outline_rounded, color: colors.error),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            children: [
              // Header & contractor info
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        StatusPill(
                          label: quote.status.label,
                          backgroundColor: bg,
                          foregroundColor: fg,
                        ),
                        if (isAwarded)
                          StatusPill(
                            label: 'Awarded',
                            icon: Icons.workspace_premium_rounded,
                            backgroundColor:
                                const Color(0xFF15803D).withValues(alpha: 0.16),
                            foregroundColor: const Color(0xFF15803D),
                          ),
                        if (quote.isExpired)
                          StatusPill(
                            label: 'Expired',
                            backgroundColor: colors.errorContainer,
                            foregroundColor: colors.onErrorContainer,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      quote.vendor,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      quote.scope,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (quote.contactPerson.isNotEmpty ||
                        quote.phone.isNotEmpty ||
                        quote.email.isNotEmpty ||
                        quote.address.isNotEmpty) ...[
                      const Divider(height: 22),
                      if (quote.contactPerson.isNotEmpty)
                        _MetaLine(
                          icon: Icons.person_outline_rounded,
                          text: quote.contactPerson,
                        ),
                      if (quote.phone.isNotEmpty)
                        _MetaLine(icon: Icons.phone_outlined, text: quote.phone),
                      if (quote.email.isNotEmpty)
                        _MetaLine(icon: Icons.email_outlined, text: quote.email),
                      if (quote.address.isNotEmpty)
                        _MetaLine(
                          icon: Icons.location_on_outlined,
                          text: quote.address,
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Summary KPIs
              Row(
                children: [
                  Expanded(
                    child: KpiTile(
                      label: 'Grand total',
                      value: formatMoney(quote.grandTotal),
                      subtitle: 'Valid until ${quote.validUntil}',
                      icon: Icons.request_quote_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: KpiTile(
                      label: 'Deposit',
                      value: formatMoney(quote.depositAmount),
                      subtitle:
                          'Balance ${formatMoney(quote.balanceAfterDeposit)}',
                      icon: Icons.savings_outlined,
                      accentColor: colors.tertiary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Itemized work scope
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Itemized Work Scope',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (quote.workScopeItems.isNotEmpty)
                      for (var i = 0; i < quote.workScopeItems.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      quote.workScopeItems[i].description,
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${quote.workScopeItems[i].quantity} ${quote.workScopeItems[i].unit} × ${formatMoney(quote.workScopeItems[i].unitPrice)}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                formatMoney(quote.workScopeItems[i].total),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (i < quote.workScopeItems.length - 1)
                          const Divider(height: 1),
                      ]
                    else if (quote.lineItems.isNotEmpty)
                      for (final line in quote.lineItems)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text('• $line', style: theme.textTheme.bodySmall),
                        )
                    else
                      Text(
                        'No itemized lines provided.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Cost breakdown
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cost Breakdown',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _CostRow(
                      label: 'Work scope items',
                      value: formatMoney(quote.scopeItemsTotal),
                    ),
                    _CostRow(
                      label: 'Labour cost',
                      value: formatMoney(quote.labourCost),
                    ),
                    _CostRow(
                      label: 'Material cost',
                      value: formatMoney(quote.materialCost),
                    ),
                    _CostRow(
                      label: 'Subtotal',
                      value: formatMoney(quote.subtotal),
                    ),
                    _CostRow(
                      label:
                          'Taxes (${quote.taxRatePercent.toStringAsFixed(quote.taxRatePercent == quote.taxRatePercent.roundToDouble() ? 0 : 1)}%)',
                      value: formatMoney(quote.taxAmount),
                    ),
                    _CostRow(
                      label: 'Additional fees',
                      value: formatMoney(quote.additionalFees),
                    ),
                    const Divider(height: 18),
                    _CostRow(
                      label: 'Grand total',
                      value: formatMoney(quote.grandTotal),
                      emphasize: true,
                    ),
                    _CostRow(
                      label: 'Deposit required',
                      value: formatMoney(quote.depositAmount),
                    ),
                    _CostRow(
                      label: 'Remaining balance',
                      value: formatMoney(quote.balanceAfterDeposit),
                    ),
                    if (quote.optionalAddOns.isNotEmpty) ...[
                      const Divider(height: 18),
                      Text(
                        'Optional Add-ons',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final addOn in quote.optionalAddOns)
                        _CostRow(
                          label: addOn.included
                              ? '${addOn.label} (included)'
                              : '${addOn.label} (optional)',
                          value: formatMoney(addOn.amount),
                        ),
                    ],
                    if (quote.allowances.isNotEmpty) ...[
                      const Divider(height: 18),
                      Text(
                        'Allowances',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final allowance in quote.allowances)
                        _CostRow(
                          label: allowance.label,
                          value: formatMoney(allowance.amount),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Terms: exclusions, warranty, validity
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Terms, Exclusions & Warranty',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Warranty',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      quote.warranty.isEmpty
                          ? 'No warranty specified.'
                          : quote.warranty,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Validity date',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      quote.validUntil,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: quote.isExpired
                            ? colors.error
                            : colors.onSurfaceVariant,
                        fontWeight: quote.isExpired ? FontWeight.w700 : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Exclusions',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (quote.exclusions.isEmpty)
                      Text(
                        'No exclusions listed.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      )
                    else
                      for (final exclusion in quote.exclusions)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            '• $exclusion',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              if (quote.status == QuotationStatus.pending ||
                  quote.status == QuotationStatus.draft) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => projectController.updateQuotationStatus(
                          quote.id,
                          QuotationStatus.declined,
                        ),
                        child: const Text('Decline'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => projectController.updateQuotationStatus(
                          quote.id,
                          QuotationStatus.approved,
                        ),
                        child: const Text('Approve'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              if (!isAwarded && quote.status != QuotationStatus.declined) ...[
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    key: const ValueKey('quote_detail_award_button'),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final award = await projectController.awardQuotation(
                        quotationId: quote.id,
                      );
                      if (award != null) {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              'Awarded ${award.quotationReference} to ${award.contractor}.',
                            ),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.workspace_premium_outlined),
                    label: const Text('Award quotation'),
                  ),
                ),
                const SizedBox(height: 10),
              ] else if (isAwarded) ...[
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => AwardsChangeOrdersScreen(
                          projectController: projectController,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.workspace_premium_rounded),
                    label: const Text('View award & change orders'),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: () => _editQuote(context, quote),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit quotation'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () => _confirmDelete(context, quote),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.error,
                    side: BorderSide(color: colors.error.withValues(alpha: 0.5)),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Delete quotation'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CostRow extends StatelessWidget {
  const _CostRow({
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
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: emphasize ? colors.onSurface : colors.onSurfaceVariant,
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: (emphasize
                    ? theme.textTheme.titleMedium
                    : theme.textTheme.bodySmall)
                ?.copyWith(
              color: emphasize ? colors.primary : colors.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
