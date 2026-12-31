import '../models/project_models.dart';

/// Room-level progress and spending-vs-progress assessment.
class RoomProgressSummary {
  const RoomProgressSummary({
    required this.room,
    required this.linkedJobsCount,
    required this.progressPct,
    required this.spendPct,
    required this.spendGapPct,
    required this.hasSpendingWarning,
  });

  final RoomItem room;
  final int linkedJobsCount;
  final int progressPct;
  final int spendPct;

  /// `spendPct - progressPct` (positive = spending ahead of progress).
  final int spendGapPct;
  final bool hasSpendingWarning;
}

/// Complete project-level progress, milestone checkpoint tally, and
/// spending-versus-progress warning report.
class ProjectProgressReport {
  const ProjectProgressReport({
    required this.overallProgressPct,
    required this.spendPct,
    required this.spendGapPct,
    required this.hasProjectWarning,
    required this.warningMessage,
    required this.rooms,
    required this.warnedRooms,
    required this.milestonesCompleted,
    required this.milestonesTotal,
    required this.checkpointsCompleted,
    required this.checkpointsTotal,
  });

  final int overallProgressPct;
  final int spendPct;
  final int spendGapPct;
  final bool hasProjectWarning;
  final String? warningMessage;
  final List<RoomProgressSummary> rooms;
  final List<RoomProgressSummary> warnedRooms;
  final int milestonesCompleted;
  final int milestonesTotal;
  final int checkpointsCompleted;
  final int checkpointsTotal;
}

/// Analyzes job progress (0–100%), milestone checkpoints, room-level summaries,
/// and spending-versus-progress variance warnings.
abstract final class ProgressAnalyzer {
  static const int defaultWarningThresholdPct = 15;

  static ProjectProgressReport analyze({
    required List<RoomItem> rooms,
    required List<JobItem> jobs,
    required List<TimelineMilestone> milestones,
    required double totalBudget,
    required double totalExpenses,
    int warningThresholdPct = defaultWarningThresholdPct,
  }) {
    final roomSummaries = rooms.map((room) {
      final linkedJobs = jobs
          .where(
            (j) =>
                j.roomName.trim().toLowerCase() ==
                room.name.trim().toLowerCase(),
          )
          .toList();

      final jobAvgPct = linkedJobs.isEmpty
          ? null
          : linkedJobs.fold<int>(
                0,
                (sum, j) => sum + j.effectiveProgressPercent,
              ) /
              linkedJobs.length;

      final roomBasePct = (room.progress * 100).round();
      final progressPct = jobAvgPct == null
          ? roomBasePct.clamp(0, 100)
          : ((roomBasePct * 0.5) + (jobAvgPct * 0.5)).round().clamp(0, 100);

      final spendPct = room.allocatedBudget <= 0
          ? 0
          : ((room.spentAmount / room.allocatedBudget) * 100).round();
      final gap = spendPct - progressPct;

      return RoomProgressSummary(
        room: room,
        linkedJobsCount: linkedJobs.length,
        progressPct: progressPct,
        spendPct: spendPct,
        spendGapPct: gap,
        hasSpendingWarning: gap >= warningThresholdPct,
      );
    }).toList();

    final warnedRooms =
        roomSummaries.where((r) => r.hasSpendingWarning).toList();

    final avgRoomPct = roomSummaries.isEmpty
        ? 0.0
        : roomSummaries.fold<int>(0, (sum, r) => sum + r.progressPct) /
            roomSummaries.length;
    final avgJobPct = jobs.isEmpty
        ? avgRoomPct
        : jobs.fold<int>(0, (sum, j) => sum + j.effectiveProgressPercent) /
            jobs.length;

    final overallProgressPct =
        ((avgRoomPct * 0.6) + (avgJobPct * 0.4)).round().clamp(0, 100);

    final spendPct = totalBudget <= 0
        ? 0
        : ((totalExpenses / totalBudget) * 100).round();
    final spendGapPct = spendPct - overallProgressPct;
    final hasProjectWarning = spendGapPct >= warningThresholdPct;

    String? warningMessage;
    if (hasProjectWarning) {
      warningMessage =
          'Spending ($spendPct%) is $spendGapPct% ahead of project progress ($overallProgressPct%). Review costs and pending deliverables.';
    } else if (warnedRooms.isNotEmpty) {
      final names = warnedRooms.map((r) => r.room.name).take(2).join(', ');
      warningMessage =
          '${warnedRooms.length} room${warnedRooms.length == 1 ? '' : 's'} ($names) have spending ahead of progress.';
    }

    var checkpointsCompleted = 0;
    var checkpointsTotal = 0;
    for (final m in milestones) {
      checkpointsTotal += m.checkpoints.length;
      checkpointsCompleted += m.completedCheckpointsCount;
    }

    return ProjectProgressReport(
      overallProgressPct: overallProgressPct,
      spendPct: spendPct,
      spendGapPct: spendGapPct,
      hasProjectWarning: hasProjectWarning,
      warningMessage: warningMessage,
      rooms: roomSummaries,
      warnedRooms: warnedRooms,
      milestonesCompleted:
          milestones.where((m) => m.status == MilestoneStatus.completed).length,
      milestonesTotal: milestones.length,
      checkpointsCompleted: checkpointsCompleted,
      checkpointsTotal: checkpointsTotal,
    );
  }
}
