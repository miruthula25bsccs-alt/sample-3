import '../models/project_models.dart';

/// Describes an overlapping schedule conflict between two active jobs sharing
/// the same contractor or the same room.
class ScheduleConflict {
  const ScheduleConflict({
    required this.firstJob,
    required this.secondJob,
    required this.sharedResource,
    required this.isContractorConflict,
    required this.overlapDays,
    required this.overlapStart,
    required this.overlapEnd,
  });

  final JobItem firstJob;
  final JobItem secondJob;
  final String sharedResource;
  final bool isContractorConflict;
  final int overlapDays;
  final DateTime overlapStart;
  final DateTime overlapEnd;

  String get reasonLabel => isContractorConflict
      ? 'Same contractor ($sharedResource)'
      : 'Same room ($sharedResource)';
}

/// Complete computed schedule analysis powering both chronological and
/// Gantt-style timeline views.
class ScheduleReport {
  const ScheduleReport({
    required this.referenceDate,
    required this.scheduledJobs,
    required this.overdueJobs,
    required this.conflicts,
    required this.conflictingJobIds,
    required this.rangeStart,
    required this.rangeEnd,
  });

  final DateTime referenceDate;
  final List<JobItem> scheduledJobs;
  final List<JobItem> overdueJobs;
  final List<ScheduleConflict> conflicts;
  final Set<String> conflictingJobIds;
  final DateTime rangeStart;
  final DateTime rangeEnd;

  int get totalDays {
    final diff = rangeEnd.difference(rangeStart).inDays;
    return diff < 6 ? 7 : diff + 1;
  }

  bool isOverdue(JobItem job) =>
      overdueJobs.any((item) => item.id == job.id);

  bool hasConflict(JobItem job) => conflictingJobIds.contains(job.id);
}

/// Pure computation helper for overdue tasks, overlap conflicts, and Gantt
/// date-range layout.
abstract final class ScheduleAnalyzer {
  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Derives a display progress value (0.0 - 1.0) from a job's workflow status.
  static double progressForJob(JobItem job) {
    return switch (job.status) {
      JobStatus.done => 1.0,
      JobStatus.inProgress => 0.55,
      JobStatus.blocked => 0.40,
      JobStatus.quoted => 0.20,
      JobStatus.planned => 0.08,
    };
  }

  /// Resolves the effective `[start, end]` day span for a job, falling back
  /// gracefully when either date is absent.
  static (DateTime start, DateTime end) spanForJob(
    JobItem job,
    DateTime referenceDate,
  ) {
    final ref = dateOnly(referenceDate);
    final rawStart = job.startDate != null
        ? dateOnly(job.startDate!)
        : (job.deadline != null
            ? dateOnly(job.deadline!).subtract(const Duration(days: 4))
            : ref);
    final rawEnd = job.deadline != null
        ? dateOnly(job.deadline!)
        : rawStart.add(const Duration(days: 4));

    if (rawEnd.isBefore(rawStart)) {
      return (rawStart, rawStart);
    }
    return (rawStart, rawEnd);
  }

  /// Analyzes all [jobs] relative to [referenceDate] (defaults to today).
  static ScheduleReport analyze(
    List<JobItem> jobs, {
    DateTime? referenceDate,
  }) {
    final ref = dateOnly(referenceDate ?? DateTime.now());

    // Sort jobs chronologically by deadline, then start date, then title.
    final sorted = List<JobItem>.from(jobs)
      ..sort((a, b) {
        final (aStart, aEnd) = spanForJob(a, ref);
        final (bStart, bEnd) = spanForJob(b, ref);
        final endCmp = aEnd.compareTo(bEnd);
        if (endCmp != 0) return endCmp;
        final startCmp = aStart.compareTo(bStart);
        if (startCmp != 0) return startCmp;
        return a.title.compareTo(b.title);
      });

    final overdue = <JobItem>[];
    for (final job in sorted) {
      if (job.isDone) continue;
      final (_, end) = spanForJob(job, ref);
      if (end.isBefore(ref)) {
        overdue.add(job);
      }
    }

    final conflicts = <ScheduleConflict>[];
    final conflictingIds = <String>{};

    for (var i = 0; i < sorted.length; i++) {
      final first = sorted[i];
      if (first.isDone) continue;
      final (aStart, aEnd) = spanForJob(first, ref);

      for (var j = i + 1; j < sorted.length; j++) {
        final second = sorted[j];
        if (second.isDone) continue;
        final (bStart, bEnd) = spanForJob(second, ref);

        final overlapStart = aStart.isAfter(bStart) ? aStart : bStart;
        final overlapEnd = aEnd.isBefore(bEnd) ? aEnd : bEnd;
        if (overlapEnd.isBefore(overlapStart)) continue;

        final overlapDays = overlapEnd.difference(overlapStart).inDays + 1;
        final sameContractor = first.assignee.trim().isNotEmpty &&
            first.assignee.trim().toLowerCase() ==
                second.assignee.trim().toLowerCase();
        final sameRoom = first.roomName.trim().isNotEmpty &&
            first.roomName.trim().toLowerCase() ==
                second.roomName.trim().toLowerCase();

        if (sameContractor || sameRoom) {
          conflictingIds.add(first.id);
          conflictingIds.add(second.id);
          conflicts.add(
            ScheduleConflict(
              firstJob: first,
              secondJob: second,
              sharedResource: sameContractor ? first.assignee : first.roomName,
              isContractorConflict: sameContractor,
              overlapDays: overlapDays,
              overlapStart: overlapStart,
              overlapEnd: overlapEnd,
            ),
          );
        }
      }
    }

    // Compute Gantt bounds with small padding so bars and Today line breathe.
    DateTime minDate = ref.subtract(const Duration(days: 3));
    DateTime maxDate = ref.add(const Duration(days: 10));

    for (final job in sorted) {
      final (start, end) = spanForJob(job, ref);
      if (start.isBefore(minDate)) minDate = start;
      if (end.isAfter(maxDate)) maxDate = end;
    }

    return ScheduleReport(
      referenceDate: ref,
      scheduledJobs: sorted,
      overdueJobs: overdue,
      conflicts: conflicts,
      conflictingJobIds: conflictingIds,
      rangeStart: minDate.subtract(const Duration(days: 2)),
      rangeEnd: maxDate.add(const Duration(days: 2)),
    );
  }
}
