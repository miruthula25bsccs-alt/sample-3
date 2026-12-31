import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../utils/quote_analyzer.dart';
import '../widgets/summary_ui.dart';
import 'quotation_detail_screen.dart';

/// Interactive quote analysis screen providing cost normalization (optional
/// add-ons, allowances, and missing taxes) plus automated warnings for missing
/// information, unusual costs, and important exclusions.
class QuoteAnalysisScreen extends StatefulWidget {
  const QuoteAnalysisScreen({
    super.key,
    required this.projectController,
    this.referenceDate,
  });

  final ProjectController projectController;
  final DateTime? referenceDate;

  @override
  State<QuoteAnalysisScreen> createState() => _QuoteAnalysisScreenState();
}

class _QuoteAnalysisScreenState extends State<QuoteAnalysisScreen> {
  bool _normalizeMissingTax = true;
  bool _includeAllowances = true;
  AddOnInclusionMode _addOnMode = AddOnInclusionMode.selectedOnly;
  late final TextEditingController _taxCtrl;

  @override
  void initState() {
    super.initState();
    _taxCtrl = TextEditingController(text: '18');
  }

  @override
  void dispose() {
    _taxCtrl.dispose();
    super.dispose();
  }

  double get _defaultTaxRate {
    final parsed = double.tryParse(_taxCtrl.text.trim().replaceAll('%', ''));
    if (parsed == null || !parsed.isFinite) return 18.0;
    return parsed.clamp(0.0, 100.0);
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

        final report = QuoteAnalyzer.analyze(
          quotes: controller.quotations,
          normalizeMissingTax: _normalizeMissingTax,
          defaultTaxRatePercent: _defaultTaxRate,
          includeAllowances: _includeAllowances,
          addOnMode: _addOnMode,
          referenceDate: widget.referenceDate,
        );

        return Scaffold(
          appBar: AppBar(
            title: const Text('Quote Analysis'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            children: [
              // Summary KPIs
              Row(
                children: [
                  Expanded(
                    child: KpiTile(
                      key: const ValueKey('analysis_lowest_kpi'),
                      label: 'Lowest normalized',
                      value: report.lowestEntry != null
                          ? formatMoney(report.lowestEntry!.normalizedTotal)
                          : '-',
                      subtitle: report.lowestEntry?.quote.vendor ?? 'No quotes',
                      icon: Icons.analytics_outlined,
                      accentColor: const Color(0xFF15803D),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: KpiTile(
                      key: const ValueKey('analysis_warnings_kpi'),
                      label: 'Warnings',
                      value: '${report.totalWarnings}',
                      subtitle: '${report.criticalWarnings} critical',
                      icon: Icons.warning_amber_rounded,
                      accentColor: report.criticalWarnings > 0
                          ? colors.error
                          : const Color(0xFFD97706),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Normalization controls
              SectionCard(
                key: const ValueKey('analysis_controls_card'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cost Normalization Settings',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Adjust add-ons, allowances, and missing tax assumptions to compare true apples-to-apples totals.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      key: const ValueKey('analysis_normalize_tax_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Normalize missing taxes'),
                      subtitle: const Text(
                        'Estimate tax for quotes listing 0% tax',
                      ),
                      value: _normalizeMissingTax,
                      onChanged: (v) =>
                          setState(() => _normalizeMissingTax = v),
                    ),
                    if (_normalizeMissingTax) ...[
                      SizedBox(
                        width: 180,
                        child: TextField(
                          key: const ValueKey('analysis_tax_rate_field'),
                          controller: _taxCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Assumed tax (%)',
                            suffixText: '%',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    SwitchListTile(
                      key: const ValueKey('analysis_allowances_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Include allowances'),
                      subtitle: const Text(
                        'Add provisional contingencies to normalized totals',
                      ),
                      value: _includeAllowances,
                      onChanged: (v) => setState(() => _includeAllowances = v),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Optional add-ons',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<AddOnInclusionMode>(
                      key: const ValueKey('analysis_addon_mode_toggle'),
                      segments: [
                        for (final mode in AddOnInclusionMode.values)
                          ButtonSegment(
                            value: mode,
                            label: Text(mode.label),
                          ),
                      ],
                      selected: {_addOnMode},
                      onSelectionChanged: (sel) =>
                          setState(() => _addOnMode = sel.first),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Text(
                'Median normalized total: ${formatMoney(report.medianNormalizedTotal)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),

              if (report.entries.isEmpty)
                const SectionCard(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'No quotations available to analyze.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                for (final entry in report.entries) ...[
                  _AnalysisCard(
                    entry: entry,
                    formatMoney: formatMoney,
                    onToggleAddOn: (idx) => controller.toggleQuotationAddOn(
                      entry.quote.id,
                      idx,
                    ),
                    onOpenDetail: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => QuotationDetailScreen(
                          projectController: controller,
                          quotationId: entry.quote.id,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
            ],
          ),
        );
      },
    );
  }
}

class _AnalysisCard extends StatelessWidget {
  const _AnalysisCard({
    required this.entry,
    required this.formatMoney,
    required this.onToggleAddOn,
    required this.onOpenDetail,
  });

  final NormalizedQuoteEntry entry;
  final String Function(double) formatMoney;
  final ValueChanged<int> onToggleAddOn;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final quote = entry.quote;
    const green = Color(0xFF15803D);

    return SectionCard(
      onTap: onOpenDetail,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Text(
                          quote.reference,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (entry.isLowestNormalized)
                          StatusPill(
                            label: 'Lowest normalized',
                            icon: Icons.star_rounded,
                            backgroundColor: green.withValues(alpha: 0.14),
                            foregroundColor: green,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      quote.vendor,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatMoney(entry.normalizedTotal),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: entry.isLowestNormalized ? green : colors.primary,
                    ),
                  ),
                  Text(
                    'Base ${formatMoney(entry.baseTotal)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _MiniBreak(
                label: 'Add-ons',
                value: '+${formatMoney(entry.addOnsIncluded)}',
              ),
              _MiniBreak(
                label: 'Allowances',
                value: '+${formatMoney(entry.allowancesIncluded)}',
              ),
              _MiniBreak(
                label: 'Tax (${entry.effectiveTaxRate.toStringAsFixed(0)}%)',
                value: formatMoney(entry.normalizedTaxAmount),
              ),
              if (entry.taxAdjustment.abs() >= 1)
                _MiniBreak(
                  label: 'Tax adj.',
                  value: '+${formatMoney(entry.taxAdjustment)}',
                ),
              _MiniBreak(
                label: 'Fees',
                value: formatMoney(quote.additionalFees),
              ),
            ],
          ),
          if (quote.optionalAddOns.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Optional add-ons (tap to toggle)',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < quote.optionalAddOns.length; i++)
                  FilterChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      '${quote.optionalAddOns[i].label} (+${formatMoney(quote.optionalAddOns[i].amount)})',
                    ),
                    selected: quote.optionalAddOns[i].included,
                    onSelected: (_) => onToggleAddOn(i),
                  ),
              ],
            ),
          ],
          const Divider(height: 22),
          if (entry.warnings.isEmpty)
            Row(
              children: [
                const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 18,
                  color: green,
                ),
                const SizedBox(width: 8),
                Text(
                  'No risk warnings detected for this quotation.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: green,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Warnings (${entry.warnings.length})',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                for (final warning in entry.warnings) ...[
                  _WarningTile(warning: warning),
                  const SizedBox(height: 6),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _MiniBreak extends StatelessWidget {
  const _MiniBreak({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Text(
      '$label: $value',
      style: theme.textTheme.labelSmall?.copyWith(
        color: colors.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _WarningTile extends StatelessWidget {
  const _WarningTile({required this.warning});

  final QuoteWarning warning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (bg, fg, icon) = switch (warning.severity) {
      QuoteWarningSeverity.critical => (
          colors.errorContainer,
          colors.onErrorContainer,
          Icons.error_outline_rounded,
        ),
      QuoteWarningSeverity.warning => (
          const Color(0xFFD97706).withValues(alpha: 0.14),
          const Color(0xFFB45309),
          Icons.warning_amber_rounded,
        ),
      QuoteWarningSeverity.info => (
          colors.primaryContainer.withValues(alpha: 0.55),
          colors.onPrimaryContainer,
          Icons.info_outline_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${warning.category.label}: ${warning.title}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  warning.detail,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: fg.withValues(alpha: 0.9),
                    fontSize: 11,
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
