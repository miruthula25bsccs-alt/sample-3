import '../models/project_models.dart';

enum QuoteWarningSeverity { info, warning, critical }

enum QuoteWarningCategory {
  missingInfo(label: 'Missing info'),
  unusualCost(label: 'Unusual cost'),
  exclusion(label: 'Important exclusion');

  const QuoteWarningCategory({required this.label});
  final String label;
}

enum AddOnInclusionMode {
  selectedOnly(label: 'Selected'),
  includeAll(label: 'Include all'),
  excludeAll(label: 'Exclude all');

  const AddOnInclusionMode({required this.label});
  final String label;
}

class QuoteWarning {
  const QuoteWarning({
    required this.severity,
    required this.category,
    required this.title,
    required this.detail,
  });

  final QuoteWarningSeverity severity;
  final QuoteWarningCategory category;
  final String title;
  final String detail;
}

/// Apples-to-apples normalized breakdown for a single quotation.
class NormalizedQuoteEntry {
  const NormalizedQuoteEntry({
    required this.quote,
    required this.baseTotal,
    required this.addOnsIncluded,
    required this.allowancesIncluded,
    required this.effectiveTaxRate,
    required this.taxAdjustment,
    required this.normalizedTaxAmount,
    required this.normalizedTotal,
    required this.isLowestNormalized,
    required this.warnings,
  });

  final QuotationItem quote;
  final double baseTotal;
  final double addOnsIncluded;
  final double allowancesIncluded;
  final double effectiveTaxRate;

  /// Extra tax added during normalization when original quote omitted tax.
  final double taxAdjustment;
  final double normalizedTaxAmount;
  final double normalizedTotal;
  final bool isLowestNormalized;
  final List<QuoteWarning> warnings;

  int get criticalCount =>
      warnings.where((w) => w.severity == QuoteWarningSeverity.critical).length;

  int get warningCount =>
      warnings.where((w) => w.severity == QuoteWarningSeverity.warning).length;
}

/// Portfolio-level analysis result produced by [QuoteAnalyzer].
class QuoteAnalysisReport {
  const QuoteAnalysisReport({
    required this.entries,
    required this.medianNormalizedTotal,
    required this.lowestEntry,
    required this.totalWarnings,
    required this.criticalWarnings,
  });

  final List<NormalizedQuoteEntry> entries;
  final double medianNormalizedTotal;
  final NormalizedQuoteEntry? lowestEntry;
  final int totalWarnings;
  final int criticalWarnings;
}

/// Normalizes contractor quotation totals (optional add-ons, allowances, and
/// missing taxes) and flags missing information, unusual costs, and important
/// exclusions.
abstract final class QuoteAnalyzer {
  static const List<({String keyword, String risk, QuoteWarningSeverity severity})>
      _importantExclusionRules = [
    (
      keyword: 'permit',
      risk: 'Permit & regulatory fees can add unexpected approval costs.',
      severity: QuoteWarningSeverity.critical,
    ),
    (
      keyword: 'approval',
      risk: 'Approval charges are excluded and may delay project start.',
      severity: QuoteWarningSeverity.critical,
    ),
    (
      keyword: 'structural',
      risk: 'Structural work is excluded — verify load/roof capacity first.',
      severity: QuoteWarningSeverity.critical,
    ),
    (
      keyword: 'reinforcement',
      risk: 'Reinforcement costs are excluded and may be significant.',
      severity: QuoteWarningSeverity.critical,
    ),
    (
      keyword: 'waterproof',
      risk: 'Waterproofing exclusion risks leaks and rework.',
      severity: QuoteWarningSeverity.critical,
    ),
    (
      keyword: 'scaffolding',
      risk: 'Scaffolding rental can add notable height-access charges.',
      severity: QuoteWarningSeverity.warning,
    ),
    (
      keyword: 'electrical',
      risk: 'Electrical changes are excluded and may need a separate contractor.',
      severity: QuoteWarningSeverity.warning,
    ),
    (
      keyword: 'plumbing',
      risk: 'Additional plumbing scope is excluded.',
      severity: QuoteWarningSeverity.warning,
    ),
    (
      keyword: 'cistern',
      risk: 'Cistern modifications are excluded from the base quote.',
      severity: QuoteWarningSeverity.warning,
    ),
    (
      keyword: 'disposal',
      risk: 'Debris disposal fees may be billed separately.',
      severity: QuoteWarningSeverity.info,
    ),
    (
      keyword: 'patching',
      risk: 'Patching/finishing after install is excluded.',
      severity: QuoteWarningSeverity.warning,
    ),
    (
      keyword: 'repaint',
      risk: 'Repainting/touch-ups are excluded from this quotation.',
      severity: QuoteWarningSeverity.info,
    ),
  ];

  static QuoteAnalysisReport analyze({
    required List<QuotationItem> quotes,
    bool normalizeMissingTax = true,
    double defaultTaxRatePercent = 18.0,
    bool includeAllowances = true,
    AddOnInclusionMode addOnMode = AddOnInclusionMode.selectedOnly,
    DateTime? referenceDate,
  }) {
    if (quotes.isEmpty) {
      return const QuoteAnalysisReport(
        entries: <NormalizedQuoteEntry>[],
        medianNormalizedTotal: 0,
        lowestEntry: null,
        totalWarnings: 0,
        criticalWarnings: 0,
      );
    }

    final ref = referenceDate ?? DateTime.now();
    final refDay = DateTime(ref.year, ref.month, ref.day);
    final safeDefaultTax = defaultTaxRatePercent.clamp(0.0, 100.0);

    // Step 1: Compute normalized totals for each quote.
    final draftEntries = quotes.map((quote) {
      final addOns = switch (addOnMode) {
        AddOnInclusionMode.selectedOnly => quote.selectedAddOnsTotal,
        AddOnInclusionMode.includeAll => quote.allAddOnsTotal,
        AddOnInclusionMode.excludeAll => 0.0,
      };
      final allowances = includeAllowances ? quote.allowancesTotal : 0.0;
      final baseSubtotal = quote.subtotal;
      final normalizedSubtotal = baseSubtotal + addOns + allowances;

      final missingTax = quote.taxRatePercent <= 0;
      final effectiveTaxRate = (missingTax && normalizeMissingTax)
          ? safeDefaultTax
          : quote.taxRatePercent;

      final normalizedTaxAmount =
          normalizedSubtotal * (effectiveTaxRate / 100);
      final taxAdjustment = normalizedTaxAmount - quote.taxAmount;
      final normalizedTotal =
          normalizedSubtotal + normalizedTaxAmount + quote.additionalFees;

      return (
        quote: quote,
        addOns: addOns,
        allowances: allowances,
        effectiveTaxRate: effectiveTaxRate,
        taxAdjustment: taxAdjustment,
        normalizedTaxAmount: normalizedTaxAmount,
        normalizedTotal: normalizedTotal,
      );
    }).toList();

    // Step 2: Median normalized total for outlier/unusual cost detection.
    final sortedTotals = draftEntries.map((d) => d.normalizedTotal).toList()
      ..sort();
    final mid = sortedTotals.length ~/ 2;
    final median = sortedTotals.length.isOdd
        ? sortedTotals[mid]
        : (sortedTotals[mid - 1] + sortedTotals[mid]) / 2;
    final minTotal = sortedTotals.first;

    // Step 3: Build warnings per quotation.
    final entries = draftEntries.map((draft) {
      final warnings = _evaluateWarnings(
        quote: draft.quote,
        normalizedTotal: draft.normalizedTotal,
        medianTotal: median,
        peerCount: draftEntries.length,
        referenceDay: refDay,
      );
      return NormalizedQuoteEntry(
        quote: draft.quote,
        baseTotal: draft.quote.grandTotal,
        addOnsIncluded: draft.addOns,
        allowancesIncluded: draft.allowances,
        effectiveTaxRate: draft.effectiveTaxRate,
        taxAdjustment: draft.taxAdjustment,
        normalizedTaxAmount: draft.normalizedTaxAmount,
        normalizedTotal: draft.normalizedTotal,
        isLowestNormalized:
            (draft.normalizedTotal - minTotal).abs() < 0.01 &&
                draftEntries.length > 0,
        warnings: warnings,
      );
    }).toList();

    NormalizedQuoteEntry? lowest;
    var totalWarnings = 0;
    var criticalWarnings = 0;
    for (final entry in entries) {
      if (lowest == null || entry.normalizedTotal < lowest.normalizedTotal) {
        lowest = entry;
      }
      totalWarnings += entry.warnings.length;
      criticalWarnings += entry.criticalCount;
    }

    return QuoteAnalysisReport(
      entries: entries,
      medianNormalizedTotal: median,
      lowestEntry: lowest,
      totalWarnings: totalWarnings,
      criticalWarnings: criticalWarnings,
    );
  }

  static List<QuoteWarning> _evaluateWarnings({
    required QuotationItem quote,
    required double normalizedTotal,
    required double medianTotal,
    required int peerCount,
    required DateTime referenceDay,
  }) {
    final warnings = <QuoteWarning>[];

    // 1. Missing information warnings.
    if (quote.contactPerson.trim().isEmpty ||
        (quote.phone.trim().isEmpty && quote.email.trim().isEmpty)) {
      warnings.add(
        const QuoteWarning(
          severity: QuoteWarningSeverity.warning,
          category: QuoteWarningCategory.missingInfo,
          title: 'Missing contractor contact details',
          detail: 'Add a contact person and phone or email before approving.',
        ),
      );
    }

    if (quote.workScopeItems.isEmpty && quote.lineItems.isEmpty) {
      warnings.add(
        const QuoteWarning(
          severity: QuoteWarningSeverity.critical,
          category: QuoteWarningCategory.missingInfo,
          title: 'No itemized work scope',
          detail: 'Request an itemized breakdown to verify deliverables.',
        ),
      );
    }

    if (quote.warranty.trim().isEmpty) {
      warnings.add(
        const QuoteWarning(
          severity: QuoteWarningSeverity.warning,
          category: QuoteWarningCategory.missingInfo,
          title: 'Missing warranty terms',
          detail: 'No workmanship or materials warranty is stated.',
        ),
      );
    }

    if (quote.taxRatePercent <= 0) {
      warnings.add(
        const QuoteWarning(
          severity: QuoteWarningSeverity.warning,
          category: QuoteWarningCategory.missingInfo,
          title: 'Tax rate not specified',
          detail: 'Confirm whether taxes are included or billed extra.',
        ),
      );
    }

    if (quote.validityDate != null) {
      final vd = DateTime(
        quote.validityDate!.year,
        quote.validityDate!.month,
        quote.validityDate!.day,
      );
      if (vd.isBefore(referenceDay) &&
          quote.status != QuotationStatus.approved &&
          quote.status != QuotationStatus.declined) {
        warnings.add(
          QuoteWarning(
            severity: QuoteWarningSeverity.critical,
            category: QuoteWarningCategory.missingInfo,
            title: 'Quotation expired',
            detail: 'Validity ended on ${quote.validUntil}. Confirm pricing.',
          ),
        );
      }
    }

    // 2. Unusual cost warnings.
    if (peerCount >= 2 && medianTotal > 0) {
      final ratio = normalizedTotal / medianTotal;
      if (ratio < 0.72) {
        final pct = ((1 - ratio) * 100).round();
        warnings.add(
          QuoteWarning(
            severity: QuoteWarningSeverity.warning,
            category: QuoteWarningCategory.unusualCost,
            title: 'Unusually low cost ($pct% below median)',
            detail: 'Verify that required scope items were not omitted.',
          ),
        );
      } else if (ratio > 1.40) {
        final pct = ((ratio - 1) * 100).round();
        warnings.add(
          QuoteWarning(
            severity: QuoteWarningSeverity.warning,
            category: QuoteWarningCategory.unusualCost,
            title: 'Unusually high cost ($pct% above median)',
            detail: 'Compare scope and material grades against peer quotes.',
          ),
        );
      }
    }

    if (quote.grandTotal > 0 && quote.depositAmount > quote.grandTotal * 0.5) {
      final pct = ((quote.depositAmount / quote.grandTotal) * 100).round();
      warnings.add(
        QuoteWarning(
          severity: quote.depositAmount > quote.grandTotal
              ? QuoteWarningSeverity.critical
              : QuoteWarningSeverity.warning,
          category: QuoteWarningCategory.unusualCost,
          title: 'High deposit requirement ($pct%)',
          detail: 'Deposits above 50% increase upfront contractor risk.',
        ),
      );
    }

    if (quote.taxRatePercent > 28) {
      warnings.add(
        QuoteWarning(
          severity: QuoteWarningSeverity.warning,
          category: QuoteWarningCategory.unusualCost,
          title: 'Unusual tax rate (${quote.taxRatePercent.toStringAsFixed(0)}%)',
          detail: 'Double-check the applied tax rate percentage.',
        ),
      );
    }

    if (quote.subtotal > 0 && quote.additionalFees > quote.subtotal * 0.15) {
      warnings.add(
        const QuoteWarning(
          severity: QuoteWarningSeverity.warning,
          category: QuoteWarningCategory.unusualCost,
          title: 'High additional fees (> 15% of subtotal)',
          detail: 'Ask for an itemized breakdown of extra fees.',
        ),
      );
    }

    if (quote.hasDetailedPricing &&
        quote.labourCost == 0 &&
        quote.scopeItemsTotal > 0) {
      warnings.add(
        const QuoteWarning(
          severity: QuoteWarningSeverity.info,
          category: QuoteWarningCategory.unusualCost,
          title: 'Labour cost listed as zero',
          detail: 'Confirm whether installation labour is bundled in scope items.',
        ),
      );
    }

    // 3. Important exclusions warnings.
    for (final exclusion in quote.exclusions) {
      final lower = exclusion.toLowerCase();
      for (final rule in _importantExclusionRules) {
        if (lower.contains(rule.keyword)) {
          warnings.add(
            QuoteWarning(
              severity: rule.severity,
              category: QuoteWarningCategory.exclusion,
              title: 'Excluded: $exclusion',
              detail: rule.risk,
            ),
          );
          break;
        }
      }
    }

    return warnings;
  }
}
