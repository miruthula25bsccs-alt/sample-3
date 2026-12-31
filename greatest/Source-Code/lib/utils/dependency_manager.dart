import '../models/project_models.dart';

/// Result returned when adding/removing a dependency or adjusting dates.
class DependencyUpdateResult {
  const DependencyUpdateResult.ok({
    required this.message,
    this.adjustedNotes = const <String>[],
  })  : isSuccess = true,
        errorMessage = null;

  const DependencyUpdateResult.failure(this.errorMessage)
      : isSuccess = false,
        message = null,
        adjustedNotes = const <String>[];

  final bool isSuccess;
  final String? message;
  final String? errorMessage;
  final List<String> adjustedNotes;

  int get adjustedCount => adjustedNotes.length;
}

/// Output from cascading dependent job start dates and deadlines.
class DependencyAdjustmentResult {
  const DependencyAdjustmentResult({
    required this.jobs,
    required this.adjustedNotes,
  });

  final List<JobItem> jobs;
  final List<String> adjustedNotes;

  bool get didAdjust => adjustedNotes.isNotEmpty;
}

/// Task dependency graph utilities: cycle detection, reverse lookups, and
/// automatic Finish-to-Start date adjustment across downstream dependents.
abstract final class DependencyManager {
  /// Returns `true` if adding `jobId dependsOn candidatePredecessorId` would
  /// create a self-link or a direct/transitive circular dependency.
  static bool wouldCreateCycle({
    required List<JobItem> jobs,
    required String jobId,
    required String candidatePredecessorId,
  }) {
    if (jobId == candidatePredecessorId) return true;

    final byId = <String, JobItem>{for (final j in jobs) j.id: j};
    if (!byId.containsKey(jobId) || !byId.containsKey(candidatePredecessorId)) {
      return false;
    }

    // DFS upward from candidatePredecessorId through its prerequisites.
    // If we reach jobId, then adding jobId -> candidatePredecessorId closes a cycle.
    final visited = <String>{};
    final stack = <String>[candidatePredecessorId];

    while (stack.isNotEmpty) {
      final currentId = stack.removeLast();
      if (currentId == jobId) return true;
      if (!visited.add(currentId)) continue;

      final current = byId[currentId];
      if (current == null) continue;
      for (final prereqId in current.dependsOn) {
        if (!visited.contains(prereqId)) {
          stack.add(prereqId);
        }
      }
    }

    return false;
  }

  /// Returns all jobs that directly depend on [predecessorId].
  static List<JobItem> directDependentsOf(
    List<JobItem> jobs,
    String predecessorId,
  ) {
    return jobs.where((j) => j.dependsOn.contains(predecessorId)).toList();
  }

  /// Returns prerequisite [JobItem] records for [job].
  static List<JobItem> prerequisitesOf(
    List<JobItem> jobs,
    JobItem job,
  ) {
    final byId = <String, JobItem>{for (final j in jobs) j.id: j};
    return job.dependsOn
        .map((id) => byId[id])
        .whereType<JobItem>()
        .toList();
  }

  /// Automatically shifts downstream dependent tasks (Finish-to-Start) so each
  /// dependent starts no earlier than the day after all of its prerequisites'
  /// deadlines, preserving each task's original duration.
  static DependencyAdjustmentResult autoAdjustDependents({
    required List<JobItem> jobs,
    required List<String> changedJobIds,
  }) {
    final updated = List<JobItem>.from(jobs);
    final indexById = <String, int>{
      for (var i = 0; i < updated.length; i++) updated[i].id: i,
    };

    final adjustedNotes = <String>[];
    final queue = <String>[...changedJobIds];
    final iterations = <String, int>{};
    const maxVisitsPerNode = 12;

    while (queue.isNotEmpty) {
      final currentId = queue.removeAt(0);
      final currentIdx = indexById[currentId];
      if (currentIdx == null) continue;
      final currentJob = updated[currentIdx];

      for (var i = 0; i < updated.length; i++) {
        final dependent = updated[i];
        if (!dependent.dependsOn.contains(currentId)) continue;

        final visitCount = (iterations[dependent.id] ?? 0) + 1;
        if (visitCount > maxVisitsPerNode) continue;

        // Compute the earliest allowed start date across ALL prerequisites.
        DateTime? latestPrereqEnd;
        for (final prereqId in dependent.dependsOn) {
          final pIdx = indexById[prereqId];
          if (pIdx == null) continue;
          final prereq = updated[pIdx];
          if (prereq.deadline == null) continue;
          final pEnd = _dateOnly(prereq.deadline!);
          if (latestPrereqEnd == null || pEnd.isAfter(latestPrereqEnd)) {
            latestPrereqEnd = pEnd;
          }
        }

        if (latestPrereqEnd == null) {
          final fallbackEnd = currentJob.deadline;
          if (fallbackEnd == null) continue;
          latestPrereqEnd = _dateOnly(fallbackEnd);
        }

        final earliestStart = latestPrereqEnd.add(const Duration(days: 1));
        final depStart =
            dependent.startDate != null ? _dateOnly(dependent.startDate!) : null;
        final depEnd =
            dependent.deadline != null ? _dateOnly(dependent.deadline!) : null;

        // If task already starts on or after earliestStart, no shift needed.
        if (depStart != null && !depStart.isBefore(earliestStart)) {
          continue;
        }

        final durationDays = (depStart != null && depEnd != null)
            ? depEnd.difference(depStart).inDays.clamp(0, 365)
            : 4;
        final newStart = earliestStart;
        final newEnd = newStart.add(Duration(days: durationDays));

        final oldRange = depStart != null && depEnd != null
            ? '${_fmt(depStart)}–${_fmt(depEnd)}'
            : dependent.dueDate;
        final newRange = '${_fmt(newStart)}–${_fmt(newEnd)}';

        updated[i] = dependent.copyWith(
          startDate: newStart,
          deadline: newEnd,
          dueDate: _shortDate(newEnd),
        );
        iterations[dependent.id] = visitCount;
        adjustedNotes.add(
          'Shifted "${dependent.title}" ($oldRange → $newRange)',
        );
        queue.add(dependent.id);
      }
    }

    return DependencyAdjustmentResult(
      jobs: updated,
      adjustedNotes: adjustedNotes,
    );
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String _fmt(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  static String _shortDate(DateTime date) {
    const months = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final day = date.day.toString().padLeft(2, '0');
    return '${months[date.month - 1]} $day';
  }
}
