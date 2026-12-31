import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import 'schedule_analyzer.dart';

/// RFC 4180-compliant CSV serializer and export dialog helper for Rooms,
/// Jobs, and Timeline records.
abstract final class CsvExporter {
  /// Escapes a single CSV cell per RFC 4180.
  static String escapeCell(Object? value) {
    final raw = value?.toString() ?? '';
    final needsQuotes = raw.contains(',') ||
        raw.contains('"') ||
        raw.contains('\n') ||
        raw.contains('\r');
    if (!needsQuotes) return raw;
    final escaped = raw.replaceAll('"', '""');
    return '"$escaped"';
  }

  static String _row(List<Object?> cells) => cells.map(escapeCell).join(',');

  /// Serializes [rooms] to CSV text.
  static String exportRooms(List<RoomItem> rooms) {
    final lines = <String>[
      _row([
        'ID',
        'Name',
        'Category',
        'Description',
        'AreaSqFt',
        'Status',
        'ProgressPct',
        'Budget',
        'Spent',
        'Remaining',
      ]),
      for (final room in rooms)
        _row([
          room.id,
          room.name,
          room.category,
          room.description,
          room.areaSqFt,
          room.status.label,
          (room.progress * 100).round(),
          room.allocatedBudget.toStringAsFixed(2),
          room.spentAmount.toStringAsFixed(2),
          room.remaining.toStringAsFixed(2),
        ]),
    ];
    return lines.join('\n');
  }

  /// Serializes [jobs] to CSV text.
  static String exportJobs(List<JobItem> jobs) {
    final lines = <String>[
      _row([
        'ID',
        'JobName',
        'Room',
        'Category',
        'Description',
        'Contractor',
        'Priority',
        'Status',
        'StartDate',
        'Deadline',
        'Budget',
        'ActualCost',
        'DependsOn',
      ]),
      for (final job in jobs)
        _row([
          job.id,
          job.title,
          job.roomName,
          job.category,
          job.description,
          job.assignee,
          job.priority.name,
          job.status.label,
          job.startDate != null
              ? ProjectController.formatDate(job.startDate!)
              : '',
          job.deadlineDisplay,
          job.estimatedCost.toStringAsFixed(2),
          job.actualCost.toStringAsFixed(2),
          job.dependsOn.join(';'),
        ]),
    ];
    return lines.join('\n');
  }

  /// Serializes scheduled [jobs] and [milestones] to a unified Timeline CSV.
  static String exportTimeline({
    required List<JobItem> jobs,
    required List<TimelineMilestone> milestones,
    DateTime? referenceDate,
  }) {
    final report = ScheduleAnalyzer.analyze(
      jobs,
      referenceDate: referenceDate,
    );
    final lines = <String>[
      _row([
        'RecordType',
        'ID',
        'Title',
        'PhaseOrRoom',
        'OwnerOrContractor',
        'StartDate',
        'EndOrRange',
        'Status',
        'ProgressPct',
        'Overdue',
        'Conflict',
        'Dependencies',
      ]),
      for (final job in report.scheduledJobs)
        _row([
          'Task',
          job.id,
          job.title,
          job.roomName,
          job.assignee,
          job.startDate != null
              ? ProjectController.formatDate(job.startDate!)
              : '',
          job.deadlineDisplay,
          job.status.label,
          (ScheduleAnalyzer.progressForJob(job) * 100).round(),
          report.isOverdue(job) ? 'Yes' : 'No',
          report.hasConflict(job) ? 'Yes' : 'No',
          job.dependsOn.join(';'),
        ]),
      for (final milestone in milestones)
        _row([
          'Milestone',
          milestone.id,
          milestone.title,
          milestone.phase,
          milestone.owner,
          '',
          milestone.dateRange,
          milestone.status.name,
          (milestone.progress * 100).round(),
          'No',
          'No',
          '',
        ]),
    ];
    return lines.join('\n');
  }

  /// Displays a copyable, selectable CSV export preview dialog.
  static Future<void> showExportDialog(
    BuildContext context, {
    required String title,
    required String filename,
    required String csvContent,
    required int recordCount,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$filename  •  $recordCount record${recordCount == 1 ? '' : 's'}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: Container(
                  constraints: const BoxConstraints(maxHeight: 280),
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest
                        .withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.vertical,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SelectableText(
                        csvContent,
                        key: const ValueKey('csv_export_preview_text'),
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            key: const ValueKey('csv_export_copy_button'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: csvContent));
              messenger.showSnackBar(
                SnackBar(
                  content: Text('Copied $filename to clipboard.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copy CSV'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
