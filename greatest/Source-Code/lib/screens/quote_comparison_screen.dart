import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../utils/quote_comparator.dart';
import '../widgets/summary_ui.dart';
import 'awards_change_orders_screen.dart';
import 'quotation_detail_screen.dart';
import 'quote_analysis_screen.dart';

/// Side-by-side contractor quotation comparison displaying total cost, labour
/// cost, material cost, exclusions, lowest quotation highlight, and budget
/// difference against the active project budget (or a custom target).
class QuoteComparisonScreen extends StatefulWidget {
  const QuoteComparisonScreen({
    super.key,
    required this.projectController,
    this.initialSelectedIds,
  });

  final ProjectController projectController;
  final Set<String>? initialSelectedIds;

  @override
  State<QuoteComparisonScreen> createState() => _QuoteComparisonScreenState();
}

class _QuoteComparisonScreenState extends State<QuoteComparisonScreen> {
  late Set<String> _selectedIds;
  late TextEditingController _budgetController;
  bool _useCustomBudget = false;

  @override
  void initState() {
    super.initState();
    final quotes = widget.projectController.quotations;
    if (widget.initialSelectedIds != null &&
        widget.initialSelectedIds!.isNotEmpty) {
      _selectedIds = Set<String>.from(widget.initialSelectedIds!);
    } else {
      final nonDeclined = quotes
          .where((q) => q.status != QuotationStatus.declined)
          .map((q) => q.id)
          .toSet();
      _selectedIds = nonDeclined.length >= 2
          ? nonDeclined
          : quotes.map((q) => q.id).toSet();
    }

    final initialBudget = widget.projectController.summary.totalBudget;
    _budgetController = TextEditingController(
      text: initialBudget == initialBudget.roundToDouble()
          ? initialBudget.toStringAsFixed(0)
          : initialBudget.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _budgetController.dispose();
    super.dispose();
  }

  double get _referenceBudget {
    if (_useCustomBudget) {
      final clean = _budgetController.text.trim().replaceAll(',', '');
      final parsed = double.tryParse(clean);
      if (parsed != null && parsed.isFinite && parsed >= 0) {
        return parsed;
      }
    }
    return widget.projectController.summary.totalBudget;
  }

  void _toggleSelection(String id) {
    setState(() {
      if (!_selectedIds.remove(id)) {
        _selectedIds.add(id);
      }
    });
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
        final allQuotes = controller.quotations;
        final selectedQuotes =
            allQuotes.where((q) => _selectedIds.contains(q.id)).toList();
        final comparison = QuoteComparator.compare(
          quotes: selectedQuotes,
          referenceBudget: _referenceBudget,
        );
        final lowest = comparison.lowestEntry;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Compare Quotations'),
            actions: [
              IconButton(
                tooltip: 'Analyze quotes',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => QuoteAnalysisScreen(
                      projectController: controller,
                    ),
                  ),
                ),
                icon: const Icon(Icons.analytics_outlined),
              ),
              IconButton(
                tooltip: 'Awards & change orders',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AwardsChangeOrdersScreen(
                      projectController: controller,
                    ),
                  ),
                ),
                icon: const Icon(Icons.workspace_premium_outlined),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            children: [
              // Selector card
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Select quotes to compare',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${selectedQuotes.length} selected',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final quote in allQuotes)
                          FilterChip(
                            key: ValueKey('compare_select_${quote.id}'),
                            label: Text(
                              '${quote.vendor} (${formatMoney(quote.grandTotal)})',
                            ),
                            selected: _selectedIds.contains(quote.id),
                            onSelected: (_) => _toggleSelection(quote.id),
                          ),
                      ],
                    ),
                    const Divider(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Reference budget: ${formatMoney(_referenceBudget)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          key: const ValueKey('compare_custom_budget_toggle'),
                          onPressed: () {
                            setState(
                              () => _useCustomBudget = !_useCustomBudget,
                            );
                          },
                          child: Text(
                            _useCustomBudget ? 'Use project budget' : 'Custom',
                          ),
                        ),
                      ],
                    ),
                    if (_useCustomBudget) ...[
                      const SizedBox(height: 8),
                      TextField(
                        key: const ValueKey('compare_custom_budget_field'),
                        controller: _budgetController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText:
                              'Comparison budget (${controller.currency.code})',
                          prefixText: '${controller.currency.symbol} ',
                          isDense: true,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Lowest quotation highlight KPI row
              if (lowest != null) ...[
                Container(
                  key: const ValueKey('compare_lowest_banner'),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF15803D).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFF15803D).withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.workspace_premium_rounded,
                        color: Color(0xFF15803D),
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'LOWEST QUOTATION',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: const Color(0xFF15803D),
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${lowest.quote.vendor} — ${formatMoney(lowest.quote.grandTotal)}',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              lowest.isWithinBudget
                                  ? '${formatMoney(lowest.budgetDifference)} under budget'
                                  : '${formatMoney(lowest.budgetDifference.abs())} over budget',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: lowest.isWithinBudget
                                    ? const Color(0xFF15803D)
                                    : colors.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (selectedQuotes.length >= 2)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Spread',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              formatMoney(comparison.spread),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colors.onSurface,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Side-by-side matrix
              if (selectedQuotes.length < 2)
                SectionCard(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      allQuotes.length < 2
                          ? 'Add at least two contractor quotations to compare side by side.'
                          : 'Select at least two quotations above to view the side-by-side comparison.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                _ComparisonTable(
                  result: comparison,
                  formatMoney: formatMoney,
                  onOpenQuote: (quote) => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => QuotationDetailScreen(
                        projectController: controller,
                        quotationId: quote.id,
                      ),
                    ),
                  ),
                  onApproveQuote: (quote) => controller.updateQuotationStatus(
                    quote.id,
                    QuotationStatus.approved,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ComparisonTable extends StatelessWidget {
  const _ComparisonTable({
    required this.result,
    required this.formatMoney,
    required this.onOpenQuote,
    required this.onApproveQuote,
  });

  final QuoteComparisonResult result;
  final String Function(double) formatMoney;
  final ValueChanged<QuotationItem> onOpenQuote;
  final ValueChanged<QuotationItem> onApproveQuote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final entries = result.entries;
    const labelColWidth = 132.0;
    const quoteColWidth = 186.0;
    const green = Color(0xFF15803D);

    Widget buildRow({
      required String label,
      required List<Widget> cells,
      bool shaded = false,
      bool alignTop = false,
    }) {
      return Container(
        decoration: BoxDecoration(
          color: shaded
              ? colors.surfaceContainerHighest.withValues(alpha: 0.35)
              : null,
          border: Border(
            bottom: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment:
                alignTop ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              Container(
                width: labelColWidth,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              for (var i = 0; i < cells.length; i++)
                Container(
                  width: quoteColWidth,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: entries[i].isLowest
                        ? green.withValues(alpha: 0.06)
                        : null,
                    border: Border(
                      left: BorderSide(
                        color: colors.outlineVariant.withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                  child: cells[i],
                ),
            ],
          ),
        ),
      );
    }

    return SectionCard(
      key: const ValueKey('compare_side_by_side_table'),
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row
              buildRow(
                label: 'Contractor',
                shaded: true,
                alignTop: true,
                cells: [
                  for (final entry in entries)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (entry.isLowest)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: StatusPill(
                              label: 'Lowest',
                              icon: Icons.star_rounded,
                              backgroundColor: green.withValues(alpha: 0.16),
                              foregroundColor: green,
                            ),
                          ),
                        Text(
                          entry.quote.vendor,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${entry.quote.reference} • ${entry.quote.status.label}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                ],
              ),

              // Total cost
              buildRow(
                label: 'Total cost',
                cells: [
                  for (final entry in entries)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatMoney(entry.quote.grandTotal),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: entry.isLowest ? green : colors.primary,
                          ),
                        ),
                        if (!entry.isLowest)
                          Text(
                            '+${formatMoney(entry.deltaFromLowest)} vs lowest',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                ],
              ),

              // Budget difference
              buildRow(
                label: 'Budget difference',
                shaded: true,
                cells: [
                  for (final entry in entries)
                    Text(
                      entry.isWithinBudget
                          ? '+${formatMoney(entry.budgetDifference)} under'
                          : '-${formatMoney(entry.budgetDifference.abs())} over',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: entry.isWithinBudget ? green : colors.error,
                      ),
                    ),
                ],
              ),

              // Labour cost
              buildRow(
                label: 'Labour cost',
                cells: [
                  for (final entry in entries)
                    Text(
                      formatMoney(entry.quote.labourCost),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),

              // Material cost
              buildRow(
                label: 'Material cost',
                shaded: true,
                cells: [
                  for (final entry in entries)
                    Text(
                      formatMoney(entry.quote.materialCost),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),

              // Work scope items
              buildRow(
                label: 'Scope items',
                cells: [
                  for (final entry in entries)
                    Text(
                      formatMoney(entry.quote.scopeItemsTotal),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),

              // Taxes & Fees
              buildRow(
                label: 'Taxes & fees',
                shaded: true,
                cells: [
                  for (final entry in entries)
                    Text(
                      '${formatMoney(entry.quote.taxAmount)} (${entry.quote.taxRatePercent.toStringAsFixed(0)}%) + ${formatMoney(entry.quote.additionalFees)}',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),

              // Deposit
              buildRow(
                label: 'Deposit',
                cells: [
                  for (final entry in entries)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatMoney(entry.quote.depositAmount),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Bal ${formatMoney(entry.quote.balanceAfterDeposit)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                ],
              ),

              // Exclusions
              buildRow(
                label: 'Exclusions',
                shaded: true,
                alignTop: true,
                cells: [
                  for (final entry in entries)
                    entry.quote.exclusions.isEmpty
                        ? Text(
                            'None listed',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontStyle: FontStyle.italic,
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final ex in entry.quote.exclusions)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 3),
                                  child: Text(
                                    '• $ex',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                            ],
                          ),
                ],
              ),

              // Warranty
              buildRow(
                label: 'Warranty',
                alignTop: true,
                cells: [
                  for (final entry in entries)
                    Text(
                      entry.quote.warranty.isEmpty
                          ? 'Not specified'
                          : entry.quote.warranty,
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),

              // Validity date
              buildRow(
                label: 'Valid until',
                shaded: true,
                cells: [
                  for (final entry in entries)
                    Text(
                      entry.quote.validUntil,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: entry.quote.isExpired
                            ? colors.error
                            : colors.onSurface,
                        fontWeight: entry.quote.isExpired
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                ],
              ),

              // Actions
              buildRow(
                label: 'Actions',
                cells: [
                  for (final entry in entries)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        OutlinedButton(
                          onPressed: () => onOpenQuote(entry.quote),
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('Details'),
                        ),
                        if (entry.quote.status == QuotationStatus.pending ||
                            entry.quote.status == QuotationStatus.draft) ...[
                          const SizedBox(height: 6),
                          FilledButton(
                            onPressed: () => onApproveQuote(entry.quote),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Text('Approve'),
                          ),
                        ],
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
