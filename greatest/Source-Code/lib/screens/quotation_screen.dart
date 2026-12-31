import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';
import 'awards_change_orders_screen.dart';
import 'quotation_detail_screen.dart';
import 'quotation_form_screen.dart';
import 'quote_analysis_screen.dart';
import 'quote_comparison_screen.dart';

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
  final _searchController = TextEditingController();
  String _searchQuery = '';
  QuotationStatus? _statusFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreateForm() async {
    final created = await Navigator.of(context).push<QuotationItem>(
      MaterialPageRoute<QuotationItem>(
        builder: (_) => QuotationFormScreen(
          projectController: widget.projectController,
        ),
      ),
    );
    if (created != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Created quotation ${created.reference}.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openEditForm(QuotationItem quote) async {
    final updated = await Navigator.of(context).push<QuotationItem>(
      MaterialPageRoute<QuotationItem>(
        builder: (_) => QuotationFormScreen(
          projectController: widget.projectController,
          existingQuotation: quote,
        ),
      ),
    );
    if (updated != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Updated ${updated.reference}.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openDetails(QuotationItem quote) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QuotationDetailScreen(
          projectController: widget.projectController,
          quotationId: quote.id,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(QuotationItem quote) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete quotation?'),
        content: Text(
          'Delete "${quote.reference}" from ${quote.vendor}?',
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

    if (confirmed != true || !mounted) return;
    await widget.projectController.deleteQuotation(quote.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Deleted ${quote.reference}.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = widget.projectController;
    final allQuotes = controller.quotations;
    final query = _searchQuery.trim().toLowerCase();

    final quotes = allQuotes.where((q) {
      if (_statusFilter != null && q.status != _statusFilter) return false;
      if (query.isEmpty) return true;
      return q.vendor.toLowerCase().contains(query) ||
          q.reference.toLowerCase().contains(query) ||
          q.scope.toLowerCase().contains(query) ||
          q.contactPerson.toLowerCase().contains(query);
    }).toList();

    final approvedTotal = allQuotes
        .where((q) => q.status == QuotationStatus.approved)
        .fold<double>(0, (sum, q) => sum + q.grandTotal);
    final pendingTotal = allQuotes
        .where((q) => q.status == QuotationStatus.pending)
        .fold<double>(0, (sum, q) => sum + q.grandTotal);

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
                    '${allQuotes.where((q) => q.status == QuotationStatus.approved).length} quote(s)',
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
                    '${allQuotes.where((q) => q.status == QuotationStatus.pending).length} awaiting action',
                icon: Icons.pending_actions_outlined,
                accentColor: const Color(0xFFD97706),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (allQuotes.length >= 2) ...[
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    key: const ValueKey('quotations_compare_button'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => QuoteComparisonScreen(
                          projectController: controller,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.compare_arrows_rounded, size: 18),
                    label: const Text('Compare'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    key: const ValueKey('quotations_analyze_button'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => QuoteAnalysisScreen(
                          projectController: controller,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.analytics_outlined, size: 18),
                    label: const Text('Analyze'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    key: const ValueKey('quotations_awards_button'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => AwardsChangeOrdersScreen(
                          projectController: controller,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.workspace_premium_outlined, size: 18),
                    label: const Text('Awards'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('quotations_search_field'),
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Search contractor, ref, or scope',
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
                key: const ValueKey('quotations_create_button'),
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
              for (final status in QuotationStatus.values) ...[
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
        if (quotes.isEmpty)
          SectionCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Column(
                children: [
                  Icon(
                    Icons.request_quote_outlined,
                    size: 40,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    allQuotes.isEmpty
                        ? 'No quotations added yet'
                        : 'No quotations match your filter',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _openCreateForm,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add quotation'),
                  ),
                ],
              ),
            ),
          )
        else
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
              onOpenDetails: () => _openDetails(quote),
              onEdit: () => _openEditForm(quote),
              onDelete: () => _confirmDelete(quote),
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
    required this.onOpenDetails,
    required this.onEdit,
    required this.onDelete,
    required this.onApprove,
    required this.onDecline,
  });

  final QuotationItem quote;
  final bool expanded;
  final String Function(double) formatMoney;
  final VoidCallback onToggleExpand;
  final VoidCallback onOpenDetails;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onApprove;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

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

    return SectionCard(
      onTap: onOpenDetails,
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
                label: quote.status.label,
                backgroundColor: bg,
                foregroundColor: fg,
              ),
              const Spacer(),
              Text(
                formatMoney(quote.grandTotal),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Quotation actions',
                onSelected: (value) {
                  switch (value) {
                    case 'view':
                      onOpenDetails();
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
          const SizedBox(height: 6),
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
                color: quote.isExpired ? colors.error : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  quote.depositAmount > 0
                      ? 'Valid until ${quote.validUntil}  •  Deposit ${formatMoney(quote.depositAmount)}'
                      : 'Valid until ${quote.validUntil}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: quote.isExpired
                        ? colors.error
                        : colors.onSurfaceVariant,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: expanded ? 'Collapse summary' : 'Expand summary',
                onPressed: onToggleExpand,
                icon: Icon(
                  expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (expanded) ...[
            const Divider(height: 18),
            Text(
              'Included items',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            for (final line in quote.displayLineItems)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.circle, size: 6, color: colors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(line, style: theme.textTheme.bodySmall),
                    ),
                  ],
                ),
              ),
            if (quote.hasDetailedPricing) ...[
              const SizedBox(height: 6),
              Text(
                'Labour ${formatMoney(quote.labourCost)}  •  '
                'Materials ${formatMoney(quote.materialCost)}  •  '
                'Tax ${quote.taxRatePercent.toStringAsFixed(0)}%  •  '
                'Fees ${formatMoney(quote.additionalFees)}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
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
