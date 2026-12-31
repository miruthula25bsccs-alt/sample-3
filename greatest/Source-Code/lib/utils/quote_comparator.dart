import '../models/project_models.dart';

/// Per-quotation comparison metrics relative to the selected peer set and
/// reference project budget.
class QuoteComparisonEntry {
  const QuoteComparisonEntry({
    required this.quote,
    required this.isLowest,
    required this.isHighest,
    required this.deltaFromLowest,
    required this.budgetDifference,
  });

  final QuotationItem quote;
  final bool isLowest;
  final bool isHighest;

  /// Extra cost above the lowest compared quote (`0` for the lowest).
  final double deltaFromLowest;

  /// `referenceBudget - quote.grandTotal` (positive = under budget, negative = over).
  final double budgetDifference;

  bool get isWithinBudget => budgetDifference >= 0;
}

/// Complete side-by-side comparison result for 2 or more contractor quotes.
class QuoteComparisonResult {
  const QuoteComparisonResult({
    required this.referenceBudget,
    required this.entries,
    required this.lowestEntry,
    required this.highestEntry,
  });

  final double referenceBudget;
  final List<QuoteComparisonEntry> entries;
  final QuoteComparisonEntry? lowestEntry;
  final QuoteComparisonEntry? highestEntry;

  double get spread {
    if (lowestEntry == null || highestEntry == null) return 0;
    final diff = highestEntry!.quote.grandTotal - lowestEntry!.quote.grandTotal;
    return diff < 0 ? 0 : diff;
  }
}

/// Pure comparison utility computing lowest quotation, spread, and budget
/// differences across selected contractor quotations.
abstract final class QuoteComparator {
  static QuoteComparisonResult compare({
    required List<QuotationItem> quotes,
    required double referenceBudget,
  }) {
    if (quotes.isEmpty) {
      return QuoteComparisonResult(
        referenceBudget: referenceBudget,
        entries: const <QuoteComparisonEntry>[],
        lowestEntry: null,
        highestEntry: null,
      );
    }

    var minQuote = quotes.first;
    var maxQuote = quotes.first;
    for (final q in quotes.skip(1)) {
      if (q.grandTotal < minQuote.grandTotal) minQuote = q;
      if (q.grandTotal > maxQuote.grandTotal) maxQuote = q;
    }

    final minTotal = minQuote.grandTotal;
    final entries = quotes.map((q) {
      final isLowest = q.id == minQuote.id;
      final isHighest = q.id == maxQuote.id && quotes.length > 1;
      return QuoteComparisonEntry(
        quote: q,
        isLowest: isLowest,
        isHighest: isHighest,
        deltaFromLowest: q.grandTotal - minTotal,
        budgetDifference: referenceBudget - q.grandTotal,
      );
    }).toList();

    final lowestEntry = entries.firstWhere((e) => e.isLowest);
    final highestEntry = entries.firstWhere(
      (e) => e.quote.id == maxQuote.id,
      orElse: () => lowestEntry,
    );

    return QuoteComparisonResult(
      referenceBudget: referenceBudget,
      entries: entries,
      lowestEntry: lowestEntry,
      highestEntry: highestEntry,
    );
  }
}
