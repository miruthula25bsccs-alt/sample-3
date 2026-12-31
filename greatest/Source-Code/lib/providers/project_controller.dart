import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../services/local_storage_service.dart';
import '../services/project_repository.dart';
import '../utils/dependency_manager.dart';
import '../utils/progress_analyzer.dart';

/// Persistence & offline status for centralized workspace state.
enum DataSyncState {
  loading,
  ready,
  saving,
  error,
}

/// Centralized, offline-first state controller for all project data, computed
/// summaries, JSON snapshots, and workspace settings.
class ProjectController extends ChangeNotifier {
  ProjectController({ProjectRepository? repository})
      : _repository = repository ?? ProjectRepository() {
    _projects = _seedProjects();
    _activeProjectId = _projects.isEmpty ? null : _projects.first.id;
    _rooms = _seedRooms();
    _jobs = _seedJobs();
    _milestones = _seedMilestones();
    _quotations = _seedQuotations();
    _payments = _seedPayments();
    _shoppingItems = _seedShoppingItems();
    _settings = const ProjectSettings();
    _pendingChanges = <OfflineChangeRecord>[];
    _scheduleHistory = <ScheduleHistoryEntry>[];
    _awards = _seedAwards();
    _changeOrders = _seedChangeOrders();
  }

  final ProjectRepository _repository;

  late List<ProjectItem> _projects;
  String? _activeProjectId;
  int _idCounter = 0;

  late List<RoomItem> _rooms;
  late List<JobItem> _jobs;
  late List<TimelineMilestone> _milestones;
  late List<QuotationItem> _quotations;
  late List<PaymentItem> _payments;
  late List<ShoppingItem> _shoppingItems;
  late ProjectSettings _settings;
  late List<OfflineChangeRecord> _pendingChanges;
  late List<ScheduleHistoryEntry> _scheduleHistory;
  late List<AwardRecord> _awards;
  late List<ChangeOrder> _changeOrders;

  DataSyncState _syncState = DataSyncState.ready;
  DateTime? _lastSavedAt;
  String? _storageError;
  bool _isHydrated = false;
  bool _disposed = false;

  List<ProjectItem> get projects => List.unmodifiable(_projects);
  String? get activeProjectId => _activeProjectId;

  ProjectItem? get activeProject {
    if (_projects.isEmpty) return null;
    if (_activeProjectId != null) {
      for (final p in _projects) {
        if (p.id == _activeProjectId) return p;
      }
    }
    return _projects.first;
  }

  double get totalPortfolioBudget =>
      _projects.fold<double>(0, (sum, p) => sum + p.budget);

  List<RoomItem> get rooms => List.unmodifiable(_rooms);
  List<JobItem> get jobs => List.unmodifiable(_jobs);
  List<TimelineMilestone> get milestones => List.unmodifiable(_milestones);
  List<QuotationItem> get quotations => List.unmodifiable(_quotations);
  List<PaymentItem> get payments => List.unmodifiable(_payments);
  List<ShoppingItem> get shoppingItems => List.unmodifiable(_shoppingItems);
  ProjectSettings get settings => _settings;
  List<OfflineChangeRecord> get pendingChanges =>
      List.unmodifiable(_pendingChanges);
  List<ScheduleHistoryEntry> get scheduleHistory =>
      List.unmodifiable(_scheduleHistory);
  List<AwardRecord> get awards => List.unmodifiable(_awards);
  List<ChangeOrder> get changeOrders => List.unmodifiable(_changeOrders);

  AwardRecord? get latestAward => _awards.isEmpty ? null : _awards.first;

  double get committedBaseBudget =>
      _awards.fold<double>(0, (sum, a) => sum + a.awardedAmount);

  double get approvedChangeOrdersTotal => _changeOrders
      .where((c) => c.status == ChangeOrderStatus.approved)
      .fold<double>(0, (sum, c) => sum + c.amountDelta);

  double get pendingChangeOrdersTotal => _changeOrders
      .where((c) => c.status == ChangeOrderStatus.pending)
      .fold<double>(0, (sum, c) => sum + c.amountDelta);

  double get totalCommittedBudget =>
      committedBaseBudget + approvedChangeOrdersTotal;

  double get remainingAfterCommitments =>
      summary.totalBudget - totalCommittedBudget;

  bool isQuotationAwarded(String quotationId) =>
      _awards.any((a) => a.quotationId == quotationId);

  /// Live room-level and project-level progress & spending-vs-progress report.
  ProjectProgressReport get progressReport {
    final s = summary;
    return ProgressAnalyzer.analyze(
      rooms: _rooms,
      jobs: _jobs,
      milestones: _milestones,
      totalBudget: s.totalBudget,
      totalExpenses: s.totalExpenses,
    );
  }
  bool get canUndoScheduleChange => _scheduleHistory.isNotEmpty;
  ScheduleHistoryEntry? get lastScheduleChange =>
      _scheduleHistory.isEmpty ? null : _scheduleHistory.last;

  ThemeMode get themeMode => _settings.themeMode;
  AppCurrency get currency => _settings.currency;
  bool get budgetAlertsEnabled => _settings.budgetAlertsEnabled;

  DataSyncState get syncState => _syncState;
  DateTime? get lastSavedAt => _lastSavedAt;
  String? get storageError => _storageError;
  int get pendingChangesCount => _pendingChanges.length;
  bool get isHydrated => _isHydrated;

  String formatMoney(double amount, {int decimals = 0}) =>
      _settings.currency.format(amount, decimals: decimals);

  /// Formats a [DateTime] cleanly as `YYYY-MM-DD`.
  static String formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  ProjectItem? getProjectById(String id) {
    for (final p in _projects) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Creates an immutable serializable snapshot of current workspace state.
  ProjectWorkspaceSnapshot buildSnapshot() {
    return ProjectWorkspaceSnapshot(
      savedAt: _lastSavedAt ?? DateTime.now(),
      activeProjectId: _activeProjectId,
      projects: _projects,
      rooms: _rooms,
      jobs: _jobs,
      milestones: _milestones,
      quotations: _quotations,
      payments: _payments,
      shoppingItems: _shoppingItems,
      settings: _settings,
      pendingChanges: _pendingChanges,
      scheduleHistory: _scheduleHistory,
      awards: _awards,
      changeOrders: _changeOrders,
    );
  }

  /// Restores persisted workspace data (or migrates legacy project keys).
  Future<void> initialize() async {
    _syncState = DataSyncState.loading;
    _storageError = null;
    _safeNotify();

    final result = await _repository.loadWorkspace(
      fallbackDefaults: buildSnapshot(),
    );

    if (_disposed) return;

    if (!result.isSuccess) {
      _syncState = DataSyncState.error;
      _storageError = result.errorMessage;
      _isHydrated = true;
      _safeNotify();
      return;
    }

    final snapshot = result.value;
    if (snapshot != null) {
      _applySnapshot(snapshot);
    }

    _isHydrated = true;
    _syncState = DataSyncState.ready;
    _storageError = null;
    _safeNotify();
  }

  /// Backwards-compatible alias for [initialize].
  Future<void> loadProjects() => initialize();

  /// Exports the entire workspace as a formatted JSON backup string.
  String exportBackupJson() {
    return _repository.exportBackupJson(buildSnapshot());
  }

  /// Validates and restores a JSON backup without losing current data on error.
  Future<StorageResult<ProjectWorkspaceSnapshot>> importBackupJson(
    String rawJson,
  ) async {
    final parsed = _repository.parseBackupJson(rawJson);
    if (!parsed.isSuccess || parsed.value == null) {
      return StorageResult.failure(
        parsed.errorMessage ?? 'Unable to import backup.',
      );
    }

    final snapshot = parsed.value!;
    final previous = buildSnapshot();
    _applySnapshot(snapshot);
    _recordChange('workspace', 'all', 'import');
    final saved = await _persistWorkspace();

    if (!saved) {
      _applySnapshot(previous);
      return StorageResult.failure(
        _storageError ?? 'Failed to save imported workspace locally.',
      );
    }

    return StorageResult.ok(snapshot);
  }

  /// Retries persisting the current in-memory workspace state to local storage.
  Future<bool> retrySave() => _persistWorkspace();

  /// Creates and persists a new project record.
  Future<ProjectItem> createProject({
    required String name,
    required String description,
    required String location,
    required double budget,
    required DateTime startDate,
    required DateTime endDate,
    required ProjectStatus status,
    bool setAsActive = false,
  }) async {
    final cleanName = name.trim();
    final cleanDescription = description.trim();
    final cleanLocation = location.trim();

    if (cleanName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Project name is required.');
    }
    if (!budget.isFinite || budget <= 0) {
      throw ArgumentError.value(
        budget,
        'budget',
        'Budget must be a positive number.',
      );
    }
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    if (end.isBefore(start)) {
      throw ArgumentError('End date cannot be before start date.');
    }

    final now = DateTime.now();
    _idCounter += 1;
    final item = ProjectItem(
      id: 'proj_${now.microsecondsSinceEpoch}_$_idCounter',
      name: cleanName,
      description: cleanDescription,
      location: cleanLocation,
      budget: budget,
      startDate: start,
      endDate: end,
      status: status,
      createdAt: now,
      updatedAt: now,
    );

    _projects = [item, ..._projects];
    if (setAsActive || _activeProjectId == null || _projects.length == 1) {
      _activeProjectId = item.id;
    }

    _recordChange('project', item.id, 'create');
    _safeNotify();
    await _persistWorkspace();
    return item;
  }

  /// Updates an existing project record by id and persists changes.
  Future<ProjectItem?> updateProject(ProjectItem updated) async {
    final index = _projects.indexWhere((p) => p.id == updated.id);
    if (index == -1) return null;

    final start = DateTime(
      updated.startDate.year,
      updated.startDate.month,
      updated.startDate.day,
    );
    final end = DateTime(
      updated.endDate.year,
      updated.endDate.month,
      updated.endDate.day,
    );
    if (end.isBefore(start)) {
      throw ArgumentError('End date cannot be before start date.');
    }
    if (!updated.budget.isFinite || updated.budget <= 0) {
      throw ArgumentError.value(
        updated.budget,
        'budget',
        'Budget must be a positive number.',
      );
    }

    final normalized = updated.copyWith(
      name: updated.name.trim(),
      description: updated.description.trim(),
      location: updated.location.trim(),
      startDate: start,
      endDate: end,
      updatedAt: DateTime.now(),
    );

    final next = List<ProjectItem>.from(_projects);
    next[index] = normalized;
    _projects = next;

    _recordChange('project', normalized.id, 'update');
    _safeNotify();
    await _persistWorkspace();
    return normalized;
  }

  /// Deletes a project record by id and reassigns active project if needed.
  Future<bool> deleteProject(String id) async {
    final index = _projects.indexWhere((p) => p.id == id);
    if (index == -1) return false;

    final next = List<ProjectItem>.from(_projects)..removeAt(index);
    _projects = next;

    if (_activeProjectId == id) {
      _activeProjectId = _projects.isEmpty ? null : _projects.first.id;
    }

    _recordChange('project', id, 'delete');
    _safeNotify();
    await _persistWorkspace();
    return true;
  }

  /// Sets the active project reflected in the Dashboard summary.
  Future<void> setActiveProject(String id) async {
    if (!_projects.any((p) => p.id == id) || _activeProjectId == id) return;
    _activeProjectId = id;
    _recordChange('project', id, 'setActive');
    _safeNotify();
    await _persistWorkspace();
  }

  RoomItem? getRoomById(String id) {
    for (final r in _rooms) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// Creates a new room record and persists the updated workspace locally.
  Future<RoomItem> createRoom({
    required String name,
    required String category,
    required String description,
    required double allocatedBudget,
    required RoomStatus status,
    double? progress,
    int areaSqFt = 0,
    double spentAmount = 0,
    IconData icon = Icons.home_outlined,
  }) async {
    final cleanName = name.trim();
    final cleanCategory = category.trim();
    final cleanDescription = description.trim();

    if (cleanName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Room name is required.');
    }
    if (!allocatedBudget.isFinite || allocatedBudget <= 0) {
      throw ArgumentError.value(
        allocatedBudget,
        'allocatedBudget',
        'Room budget must be greater than zero.',
      );
    }

    final resolvedProgress = switch (status) {
      RoomStatus.completed => 1.0,
      RoomStatus.planned => (progress ?? 0.0).clamp(0.0, 0.99),
      RoomStatus.inProgress => (progress ?? 0.5).clamp(0.0, 0.99),
    };

    _idCounter += 1;
    final room = RoomItem(
      id: 'room_${DateTime.now().microsecondsSinceEpoch}_$_idCounter',
      name: cleanName,
      category: cleanCategory.isEmpty ? 'Interior' : cleanCategory,
      description: cleanDescription,
      areaSqFt: areaSqFt < 0 ? 0 : areaSqFt,
      status: status,
      progress: resolvedProgress,
      allocatedBudget: allocatedBudget,
      spentAmount: spentAmount < 0 ? 0 : spentAmount,
      icon: icon,
    );

    _rooms = [..._rooms, room];
    _recordChange('room', room.id, 'create');
    _safeNotify();
    await _persistWorkspace();
    return room;
  }

  /// Updates an existing room record and keeps renamed room references in sync.
  Future<RoomItem?> updateRoom(RoomItem updated) async {
    final index = _rooms.indexWhere((r) => r.id == updated.id);
    if (index == -1) return null;

    final previous = _rooms[index];
    final cleanName = updated.name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError.value(updated.name, 'name', 'Room name is required.');
    }
    if (!updated.allocatedBudget.isFinite || updated.allocatedBudget <= 0) {
      throw ArgumentError.value(
        updated.allocatedBudget,
        'allocatedBudget',
        'Room budget must be greater than zero.',
      );
    }

    final resolvedProgress = switch (updated.status) {
      RoomStatus.completed => 1.0,
      RoomStatus.planned => updated.progress.clamp(0.0, 0.99),
      RoomStatus.inProgress => updated.progress.clamp(0.0, 0.99),
    };

    final normalized = updated.copyWith(
      name: cleanName,
      category: updated.category.trim().isEmpty
          ? 'Interior'
          : updated.category.trim(),
      description: updated.description.trim(),
      areaSqFt: updated.areaSqFt < 0 ? 0 : updated.areaSqFt,
      progress: resolvedProgress,
      spentAmount: updated.spentAmount < 0 ? 0 : updated.spentAmount,
    );

    final nextRooms = List<RoomItem>.from(_rooms);
    nextRooms[index] = normalized;
    _rooms = nextRooms;

    if (previous.name != normalized.name) {
      _jobs = _jobs
          .map(
            (job) => job.roomName == previous.name
                ? job.copyWith(roomName: normalized.name)
                : job,
          )
          .toList();
    }

    _recordChange('room', normalized.id, 'update');
    _safeNotify();
    await _persistWorkspace();
    return normalized;
  }

  /// Quickly updates a room's completion status and normalizes its progress.
  Future<RoomItem?> setRoomStatus(String roomId, RoomStatus status) async {
    final current = getRoomById(roomId);
    if (current == null) return null;
    final nextProgress = switch (status) {
      RoomStatus.completed => 1.0,
      RoomStatus.planned => 0.0,
      RoomStatus.inProgress =>
        current.progress == 0.0 || current.progress == 1.0
            ? 0.5
            : current.progress,
    };
    return updateRoom(current.copyWith(status: status, progress: nextProgress));
  }

  /// Deletes a room record by id and persists changes locally.
  Future<bool> deleteRoom(String id) async {
    final index = _rooms.indexWhere((r) => r.id == id);
    if (index == -1) return false;

    final nextRooms = List<RoomItem>.from(_rooms)..removeAt(index);
    _rooms = nextRooms;
    _recordChange('room', id, 'delete');
    _safeNotify();
    await _persistWorkspace();
    return true;
  }

  JobItem? getJobById(String id) {
    for (final j in _jobs) {
      if (j.id == id) return j;
    }
    return null;
  }

  /// Creates a new job record and persists changes locally.
  Future<JobItem> createJob({
    required String title,
    required String roomName,
    required String category,
    required String description,
    required String contractor,
    required double budget,
    double actualCost = 0,
    required DateTime startDate,
    required DateTime deadline,
    required JobStatus status,
    JobPriority priority = JobPriority.medium,
  }) async {
    final cleanTitle = title.trim();
    final cleanRoom = roomName.trim();
    final cleanCategory = category.trim();
    final cleanContractor = contractor.trim();

    if (cleanTitle.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Job name is required.');
    }
    if (!budget.isFinite || budget <= 0) {
      throw ArgumentError.value(
        budget,
        'budget',
        'Job budget must be greater than zero.',
      );
    }
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(deadline.year, deadline.month, deadline.day);
    if (end.isBefore(start)) {
      throw ArgumentError('Deadline cannot be before start date.');
    }

    _idCounter += 1;
    final job = JobItem(
      id: 'job_${DateTime.now().microsecondsSinceEpoch}_$_idCounter',
      title: cleanTitle,
      roomName: cleanRoom.isEmpty ? 'General' : cleanRoom,
      category: cleanCategory.isEmpty ? 'General' : cleanCategory,
      description: description.trim(),
      assignee: cleanContractor,
      priority: priority,
      status: status,
      dueDate: _formatShortDate(end),
      startDate: start,
      deadline: end,
      estimatedCost: budget,
      actualCost: actualCost < 0 ? 0 : actualCost,
    );

    _jobs = [job, ..._jobs];
    _recordChange('job', job.id, 'create');
    _safeNotify();
    await _persistWorkspace();
    return job;
  }

  /// Updates an existing job record and persists changes locally.
  Future<JobItem?> updateJob(JobItem updated) async {
    final index = _jobs.indexWhere((j) => j.id == updated.id);
    if (index == -1) return null;

    if (updated.title.trim().isEmpty) {
      throw ArgumentError.value(updated.title, 'title', 'Job name is required.');
    }
    if (!updated.estimatedCost.isFinite || updated.estimatedCost <= 0) {
      throw ArgumentError.value(
        updated.estimatedCost,
        'estimatedCost',
        'Job budget must be greater than zero.',
      );
    }

    DateTime? start;
    DateTime? end;
    if (updated.startDate != null) {
      start = DateTime(
        updated.startDate!.year,
        updated.startDate!.month,
        updated.startDate!.day,
      );
    }
    if (updated.deadline != null) {
      end = DateTime(
        updated.deadline!.year,
        updated.deadline!.month,
        updated.deadline!.day,
      );
    }
    if (start != null && end != null && end.isBefore(start)) {
      throw ArgumentError('Deadline cannot be before start date.');
    }

    final normalized = updated.copyWith(
      title: updated.title.trim(),
      roomName: updated.roomName.trim().isEmpty
          ? 'General'
          : updated.roomName.trim(),
      category: updated.category.trim().isEmpty
          ? 'General'
          : updated.category.trim(),
      description: updated.description.trim(),
      assignee: updated.assignee.trim(),
      startDate: start,
      deadline: end,
      dueDate: end != null ? _formatShortDate(end) : updated.dueDate,
      actualCost: updated.actualCost < 0 ? 0 : updated.actualCost,
    );

    final nextJobs = List<JobItem>.from(_jobs);
    final previousSnapshot = List<JobItem>.from(_jobs);
    nextJobs[index] = normalized;

    // Auto-adjust downstream dependent jobs if dates changed.
    final datesChanged = previousSnapshot[index].startDate != normalized.startDate ||
        previousSnapshot[index].deadline != normalized.deadline;
    List<String> adjustedNotes = const <String>[];
    if (datesChanged) {
      final adjusted = DependencyManager.autoAdjustDependents(
        jobs: nextJobs,
        changedJobIds: [normalized.id],
      );
      _jobs = adjusted.jobs;
      adjustedNotes = adjusted.adjustedNotes;
      if (adjusted.didAdjust) {
        _pushScheduleHistory(
          description: 'Updated "${normalized.title}" dates',
          previousJobs: previousSnapshot,
          adjustedNotes: adjustedNotes,
        );
      }
    } else {
      _jobs = nextJobs;
    }

    _recordChange('job', normalized.id, 'update');
    _safeNotify();
    await _persistWorkspace();
    return normalized;
  }

  /// Adds a Finish-to-Start dependency (`jobId` depends on `predecessorId`),
  /// preventing circular dependencies, auto-adjusting dependent dates when
  /// needed, and recording an undoable history entry.
  Future<DependencyUpdateResult> addJobDependency(
    String jobId,
    String predecessorId,
  ) async {
    final jobIndex = _jobs.indexWhere((j) => j.id == jobId);
    final predIndex = _jobs.indexWhere((j) => j.id == predecessorId);
    if (jobIndex == -1 || predIndex == -1) {
      return const DependencyUpdateResult.failure(
        'One of the selected jobs no longer exists.',
      );
    }

    final job = _jobs[jobIndex];
    final pred = _jobs[predIndex];

    if (job.dependsOn.contains(predecessorId)) {
      return const DependencyUpdateResult.failure(
        'This dependency already exists.',
      );
    }

    if (DependencyManager.wouldCreateCycle(
      jobs: _jobs,
      jobId: jobId,
      candidatePredecessorId: predecessorId,
    )) {
      return DependencyUpdateResult.failure(
        jobId == predecessorId
            ? 'A job cannot depend on itself.'
            : 'Circular dependency blocked: "${pred.title}" already depends on "${job.title}".',
      );
    }

    final previousSnapshot = List<JobItem>.from(_jobs);
    final nextJobs = List<JobItem>.from(_jobs);
    nextJobs[jobIndex] = job.copyWith(
      dependsOn: [...job.dependsOn, predecessorId],
    );

    final adjusted = DependencyManager.autoAdjustDependents(
      jobs: nextJobs,
      changedJobIds: [predecessorId],
    );
    _jobs = adjusted.jobs;

    final desc = 'Linked "${job.title}" to depend on "${pred.title}"';
    _pushScheduleHistory(
      description: desc,
      previousJobs: previousSnapshot,
      adjustedNotes: adjusted.adjustedNotes,
    );
    _recordChange('job_dependency', jobId, 'add:$predecessorId');
    _safeNotify();
    await _persistWorkspace();

    final msg = adjusted.didAdjust
        ? 'Dependency added. Adjusted ${adjusted.adjustedNotes.length} task schedule(s).'
        : 'Dependency added.';
    return DependencyUpdateResult.ok(
      message: msg,
      adjustedNotes: adjusted.adjustedNotes,
    );
  }

  /// Removes a dependency link and records an undoable history entry.
  Future<DependencyUpdateResult> removeJobDependency(
    String jobId,
    String predecessorId,
  ) async {
    final jobIndex = _jobs.indexWhere((j) => j.id == jobId);
    if (jobIndex == -1) {
      return const DependencyUpdateResult.failure('Job not found.');
    }
    final job = _jobs[jobIndex];
    if (!job.dependsOn.contains(predecessorId)) {
      return const DependencyUpdateResult.failure('Dependency not found.');
    }

    final predTitle = getJobById(predecessorId)?.title ?? predecessorId;
    final previousSnapshot = List<JobItem>.from(_jobs);
    final nextJobs = List<JobItem>.from(_jobs);
    nextJobs[jobIndex] = job.copyWith(
      dependsOn: job.dependsOn.where((id) => id != predecessorId).toList(),
    );
    _jobs = nextJobs;

    _pushScheduleHistory(
      description: 'Removed dependency "$predTitle" from "${job.title}"',
      previousJobs: previousSnapshot,
    );
    _recordChange('job_dependency', jobId, 'remove:$predecessorId');
    _safeNotify();
    await _persistWorkspace();

    return const DependencyUpdateResult.ok(message: 'Dependency removed.');
  }

  /// Reverts the most recent dependency or automatic schedule adjustment.
  Future<String?> undoLastScheduleChange() async {
    if (_scheduleHistory.isEmpty) return null;
    final nextHistory = List<ScheduleHistoryEntry>.from(_scheduleHistory);
    final entry = nextHistory.removeLast();

    _jobs = List<JobItem>.from(entry.previousJobs);
    _scheduleHistory = nextHistory;
    _recordChange('schedule', entry.id, 'undo');
    _safeNotify();
    await _persistWorkspace();
    return entry.description;
  }

  void _pushScheduleHistory({
    required String description,
    required List<JobItem> previousJobs,
    List<String> adjustedNotes = const <String>[],
  }) {
    _idCounter += 1;
    final entry = ScheduleHistoryEntry(
      id: 'hist_${DateTime.now().microsecondsSinceEpoch}_$_idCounter',
      description: description,
      timestamp: DateTime.now(),
      previousJobs: previousJobs,
      adjustedNotes: adjustedNotes,
    );
    final next = List<ScheduleHistoryEntry>.from(_scheduleHistory)..add(entry);
    if (next.length > 20) {
      next.removeRange(0, next.length - 20);
    }
    _scheduleHistory = next;
  }

  /// Sets a job's status across Planned, Quoted, In progress, Blocked, or Done.
  Future<JobItem?> setJobStatus(String jobId, JobStatus status) async {
    final current = getJobById(jobId);
    if (current == null) return null;
    final nextPct = switch (status) {
      JobStatus.done => 100,
      JobStatus.planned => 0,
      JobStatus.quoted => current.effectiveProgressPercent > 25 ? 20 : current.effectiveProgressPercent,
      JobStatus.inProgress =>
        (current.effectiveProgressPercent == 0 || current.effectiveProgressPercent == 100)
            ? 55
            : current.effectiveProgressPercent,
      JobStatus.blocked =>
        current.effectiveProgressPercent == 100 ? 40 : current.effectiveProgressPercent,
    };
    return updateJob(current.copyWith(status: status, progressPercent: nextPct));
  }

  /// Updates explicit 0–100% progress on a job and auto-syncs workflow status.
  Future<JobItem?> updateJobProgress(String jobId, int progressPercent) async {
    final current = getJobById(jobId);
    if (current == null) return null;
    final clamped = progressPercent.clamp(0, 100);
    final nextStatus = clamped == 100
        ? JobStatus.done
        : (clamped == 0
            ? JobStatus.planned
            : (current.status == JobStatus.done ||
                    current.status == JobStatus.planned
                ? JobStatus.inProgress
                : current.status));
    return updateJob(
      current.copyWith(
        progressPercent: clamped,
        status: nextStatus,
      ),
    );
  }

  /// Toggles a milestone checkpoint and recalculates milestone progress/status.
  Future<TimelineMilestone?> toggleMilestoneCheckpoint(
    String milestoneId,
    int checkpointIndex,
  ) async {
    final index = _milestones.indexWhere((m) => m.id == milestoneId);
    if (index == -1) return null;
    final milestone = _milestones[index];
    if (checkpointIndex < 0 ||
        checkpointIndex >= milestone.checkpoints.length) {
      return null;
    }

    final nextCheckpoints = List<MilestoneCheckpoint>.from(milestone.checkpoints);
    final current = nextCheckpoints[checkpointIndex];
    nextCheckpoints[checkpointIndex] =
        current.copyWith(completed: !current.completed);

    final doneCount = nextCheckpoints.where((c) => c.completed).length;
    final total = nextCheckpoints.length;
    final progress = total == 0 ? milestone.progress : doneCount / total;
    final status = doneCount == total
        ? MilestoneStatus.completed
        : (doneCount > 0 ? MilestoneStatus.active : MilestoneStatus.upcoming);

    final updated = milestone.copyWith(
      checkpoints: nextCheckpoints,
      progress: progress,
      status: status,
    );

    final nextMilestones = List<TimelineMilestone>.from(_milestones);
    nextMilestones[index] = updated;
    _milestones = nextMilestones;

    _recordChange('milestone', milestoneId, 'checkpoint:$checkpointIndex');
    _safeNotify();
    await _persistWorkspace();
    return updated;
  }

  /// Deletes a job record by id, removes dangling dependency references, and
  /// persists changes locally.
  Future<bool> deleteJob(String id) async {
    final index = _jobs.indexWhere((j) => j.id == id);
    if (index == -1) return false;

    final deletedTitle = _jobs[index].title;
    final previousSnapshot = List<JobItem>.from(_jobs);
    final hadDependents = _jobs.any((j) => j.dependsOn.contains(id));

    final nextJobs = List<JobItem>.from(_jobs)..removeAt(index);
    _jobs = hadDependents
        ? nextJobs
            .map(
              (j) => j.dependsOn.contains(id)
                  ? j.copyWith(
                      dependsOn:
                          j.dependsOn.where((depId) => depId != id).toList(),
                    )
                  : j,
            )
            .toList()
        : nextJobs;

    if (hadDependents) {
      _pushScheduleHistory(
        description: 'Deleted "$deletedTitle" and unlinked dependents',
        previousJobs: previousSnapshot,
      );
    }

    _recordChange('job', id, 'delete');
    _safeNotify();
    await _persistWorkspace();
    return true;
  }

  static String _formatShortDate(DateTime date) {
    const months = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final day = date.day.toString().padLeft(2, '0');
    return '${months[date.month - 1]} $day';
  }

  ProjectSummary get summary {
    final roomBudgetTotal = _rooms.fold<double>(
      0,
      (sum, room) => sum + room.allocatedBudget,
    );
    final totalBudget = activeProject?.budget ?? roomBudgetTotal;
    final paidExpenses = _payments
        .where((p) => p.status == PaymentStatus.paid)
        .fold<double>(0, (sum, p) => sum + p.amount);
    final pendingExpenses = _payments
        .where((p) => p.status == PaymentStatus.pending)
        .fold<double>(0, (sum, p) => sum + p.amount);
    final overdueExpenses = _payments
        .where((p) => p.status == PaymentStatus.overdue)
        .fold<double>(0, (sum, p) => sum + p.amount);
    final totalCommitted = paidExpenses + pendingExpenses + overdueExpenses;
    final remainingBudget = totalBudget - totalCommitted;
    final budgetUsageRatio =
        totalBudget <= 0 ? 0.0 : (totalCommitted / totalBudget).clamp(0.0, 1.5);

    final completedJobs =
        _jobs.where((j) => j.status == JobStatus.done).length;
    final roomProgressAvg = _rooms.isEmpty
        ? 0.0
        : _rooms.fold<double>(0, (sum, r) => sum + r.progress) / _rooms.length;
    final jobProgressRatio =
        _jobs.isEmpty ? 0.0 : completedJobs / _jobs.length;
    final overallProgress = (roomProgressAvg * 0.6) + (jobProgressRatio * 0.4);

    return ProjectSummary(
      totalBudget: totalBudget,
      paidExpenses: paidExpenses,
      pendingExpenses: pendingExpenses,
      overdueExpenses: overdueExpenses,
      remainingBudget: remainingBudget,
      budgetUsageRatio: budgetUsageRatio,
      overallProgress: overallProgress.clamp(0.0, 1.0),
      completedJobs: completedJobs,
      totalJobs: _jobs.length,
      completedRooms:
          _rooms.where((r) => r.status == RoomStatus.completed).length,
      totalRooms: _rooms.length,
      pendingQuotations:
          _quotations.where((q) => q.status == QuotationStatus.pending).length,
      purchasedShoppingCount:
          _shoppingItems.where((s) => s.isPurchased).length,
      totalShoppingCount: _shoppingItems.length,
      shoppingTotal:
          _shoppingItems.fold<double>(0, (sum, s) => sum + s.totalPrice),
    );
  }

  /// Totals grouped by payment category for Reports & Dashboard breakdown.
  Map<String, double> get expensesByCategory {
    final map = <String, double>{};
    for (final payment in _payments) {
      map[payment.category] = (map[payment.category] ?? 0) + payment.amount;
    }
    return map;
  }

  int jobCountForRoom(String roomName) =>
      _jobs.where((j) => j.roomName == roomName).length;

  void setThemeMode(ThemeMode mode) {
    if (_settings.themeMode == mode) return;
    _settings = _settings.copyWith(themeMode: mode);
    _recordChange('settings', 'themeMode', 'update');
    _safeNotify();
    _persistWorkspace();
  }

  void setCurrency(AppCurrency value) {
    if (_settings.currency == value) return;
    _settings = _settings.copyWith(currency: value);
    _recordChange('settings', 'currency', 'update');
    _safeNotify();
    _persistWorkspace();
  }

  void setBudgetAlertsEnabled(bool value) {
    if (_settings.budgetAlertsEnabled == value) return;
    _settings = _settings.copyWith(budgetAlertsEnabled: value);
    _recordChange('settings', 'budgetAlerts', 'update');
    _safeNotify();
    _persistWorkspace();
  }

  void toggleJobCompletion(String jobId) {
    final index = _jobs.indexWhere((j) => j.id == jobId);
    if (index == -1) return;
    final current = _jobs[index];
    final nextStatus = current.status == JobStatus.done
        ? JobStatus.inProgress
        : JobStatus.done;
    final nextPct = nextStatus == JobStatus.done ? 100 : 55;
    final next = List<JobItem>.from(_jobs);
    next[index] = current.copyWith(status: nextStatus, progressPercent: nextPct);
    _jobs = next;
    _recordChange('job', jobId, 'toggle');
    _safeNotify();
    _persistWorkspace();
  }

  void toggleShoppingItem(String itemId) {
    final index = _shoppingItems.indexWhere((s) => s.id == itemId);
    if (index == -1) return;
    final current = _shoppingItems[index];
    final next = List<ShoppingItem>.from(_shoppingItems);
    next[index] = current.copyWith(isPurchased: !current.isPurchased);
    _shoppingItems = next;
    _recordChange('shopping', itemId, 'toggle');
    _safeNotify();
    _persistWorkspace();
  }

  void updateQuotationStatus(String quotationId, QuotationStatus status) {
    final index = _quotations.indexWhere((q) => q.id == quotationId);
    if (index == -1) return;
    final next = List<QuotationItem>.from(_quotations);
    next[index] = _quotations[index].copyWith(status: status);
    _quotations = next;
    _recordChange('quotation', quotationId, 'status:${status.name}');
    _safeNotify();
    _persistWorkspace();
  }

  QuotationItem? getQuotationById(String id) {
    for (final q in _quotations) {
      if (q.id == id) return q;
    }
    return null;
  }

  /// Generates a sequential quotation reference such as `QT-2026-022`.
  String generateQuotationReference() {
    final year = DateTime.now().year;
    final nextNumber = _quotations.length + 1;
    final seq = nextNumber.toString().padLeft(3, '0');
    return 'QT-$year-$seq';
  }

  /// Creates a detailed contractor quotation and persists the workspace.
  Future<QuotationItem> createQuotation({
    required String reference,
    required String vendor,
    required String contactPerson,
    required String phone,
    required String email,
    required String address,
    required String scope,
    required List<QuotationLineItem> workScopeItems,
    required double labourCost,
    required double materialCost,
    required List<String> exclusions,
    required double taxRatePercent,
    required double additionalFees,
    required String warranty,
    required double depositAmount,
    required DateTime validityDate,
    List<QuotationAdjustmentItem> optionalAddOns =
        const <QuotationAdjustmentItem>[],
    List<QuotationAdjustmentItem> allowances =
        const <QuotationAdjustmentItem>[],
    QuotationStatus status = QuotationStatus.draft,
  }) async {
    final cleanVendor = vendor.trim();
    final cleanScope = scope.trim();
    if (cleanVendor.isEmpty) {
      throw ArgumentError.value(vendor, 'vendor', 'Contractor name is required.');
    }
    if (cleanScope.isEmpty) {
      throw ArgumentError.value(scope, 'scope', 'Work scope is required.');
    }

    final cleanItems = workScopeItems
        .where((item) => item.description.trim().isNotEmpty && item.unitPrice >= 0)
        .toList();
    final cleanExclusions =
        exclusions.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final cleanValidity = DateTime(
      validityDate.year,
      validityDate.month,
      validityDate.day,
    );

    final scopeTotal =
        cleanItems.fold<double>(0, (sum, item) => sum + item.total);
    final safeLabour = labourCost < 0 ? 0.0 : labourCost;
    final safeMaterial = materialCost < 0 ? 0.0 : materialCost;
    final safeTax = taxRatePercent.clamp(0.0, 100.0);
    final safeFees = additionalFees < 0 ? 0.0 : additionalFees;
    final safeDeposit = depositAmount < 0 ? 0.0 : depositAmount;
    final subtotal = scopeTotal + safeLabour + safeMaterial;
    final grandTotal = subtotal + (subtotal * safeTax / 100) + safeFees;

    _idCounter += 1;
    final quote = QuotationItem(
      id: 'qt_${DateTime.now().microsecondsSinceEpoch}_$_idCounter',
      reference: reference.trim().isEmpty
          ? generateQuotationReference()
          : reference.trim(),
      vendor: cleanVendor,
      contactPerson: contactPerson.trim(),
      phone: phone.trim(),
      email: email.trim(),
      address: address.trim(),
      scope: cleanScope,
      amount: grandTotal,
      status: status,
      validUntil: _formatLongDate(cleanValidity),
      validityDate: cleanValidity,
      lineItems: cleanItems.map((e) => e.toSummaryString()).toList(),
      workScopeItems: cleanItems,
      labourCost: safeLabour,
      materialCost: safeMaterial,
      exclusions: cleanExclusions,
      taxRatePercent: safeTax,
      additionalFees: safeFees,
      warranty: warranty.trim(),
      depositAmount: safeDeposit,
      optionalAddOns: optionalAddOns
          .where((a) => a.label.trim().isNotEmpty && a.amount >= 0)
          .toList(),
      allowances: allowances
          .where((a) => a.label.trim().isNotEmpty && a.amount >= 0)
          .toList(),
    );

    _quotations = [quote, ..._quotations];
    _recordChange('quotation', quote.id, 'create');
    _safeNotify();
    await _persistWorkspace();
    return quote;
  }

  /// Updates an existing contractor quotation and recalculates totals.
  Future<QuotationItem?> updateQuotation(QuotationItem updated) async {
    final index = _quotations.indexWhere((q) => q.id == updated.id);
    if (index == -1) return null;

    final cleanItems = updated.workScopeItems
        .where((item) => item.description.trim().isNotEmpty && item.unitPrice >= 0)
        .toList();
    final cleanExclusions = updated.exclusions
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final safeLabour = updated.labourCost < 0 ? 0.0 : updated.labourCost;
    final safeMaterial = updated.materialCost < 0 ? 0.0 : updated.materialCost;
    final safeTax = updated.taxRatePercent.clamp(0.0, 100.0);
    final safeFees = updated.additionalFees < 0 ? 0.0 : updated.additionalFees;
    final safeDeposit = updated.depositAmount < 0 ? 0.0 : updated.depositAmount;
    final scopeTotal =
        cleanItems.fold<double>(0, (sum, item) => sum + item.total);
    final hasDetailed = cleanItems.isNotEmpty ||
        safeLabour > 0 ||
        safeMaterial > 0 ||
        safeTax > 0 ||
        safeFees > 0;
    final subtotal =
        hasDetailed ? (scopeTotal + safeLabour + safeMaterial) : updated.amount;
    final grandTotal =
        hasDetailed ? subtotal + (subtotal * safeTax / 100) + safeFees : updated.amount;

    final normalizedValidity = updated.validityDate != null
        ? DateTime(
            updated.validityDate!.year,
            updated.validityDate!.month,
            updated.validityDate!.day,
          )
        : null;

    final normalized = updated.copyWith(
      reference: updated.reference.trim(),
      vendor: updated.vendor.trim(),
      contactPerson: updated.contactPerson.trim(),
      phone: updated.phone.trim(),
      email: updated.email.trim(),
      address: updated.address.trim(),
      scope: updated.scope.trim(),
      amount: grandTotal,
      validityDate: normalizedValidity,
      validUntil: normalizedValidity != null
          ? _formatLongDate(normalizedValidity)
          : updated.validUntil,
      workScopeItems: cleanItems,
      lineItems: cleanItems.isNotEmpty
          ? cleanItems.map((e) => e.toSummaryString()).toList()
          : updated.lineItems,
      labourCost: safeLabour,
      materialCost: safeMaterial,
      exclusions: cleanExclusions,
      taxRatePercent: safeTax,
      additionalFees: safeFees,
      warranty: updated.warranty.trim(),
      depositAmount: safeDeposit,
    );

    final next = List<QuotationItem>.from(_quotations);
    next[index] = normalized;
    _quotations = next;

    _recordChange('quotation', normalized.id, 'update');
    _safeNotify();
    await _persistWorkspace();
    return normalized;
  }

  /// Toggles whether an optional add-on on a quotation is included during
  /// normalized cost analysis.
  Future<void> toggleQuotationAddOn(String quotationId, int addOnIndex) async {
    final index = _quotations.indexWhere((q) => q.id == quotationId);
    if (index == -1) return;
    final quote = _quotations[index];
    if (addOnIndex < 0 || addOnIndex >= quote.optionalAddOns.length) return;

    final nextAddOns = List<QuotationAdjustmentItem>.from(quote.optionalAddOns);
    final current = nextAddOns[addOnIndex];
    nextAddOns[addOnIndex] = current.copyWith(included: !current.included);

    final nextQuotes = List<QuotationItem>.from(_quotations);
    nextQuotes[index] = quote.copyWith(optionalAddOns: nextAddOns);
    _quotations = nextQuotes;

    _recordChange('quotation', quotationId, 'toggleAddOn:$addOnIndex');
    _safeNotify();
    await _persistWorkspace();
  }

  /// Deletes a quotation record by id and persists changes locally.
  Future<bool> deleteQuotation(String id) async {
    final index = _quotations.indexWhere((q) => q.id == id);
    if (index == -1) return false;

    final next = List<QuotationItem>.from(_quotations)..removeAt(index);
    _quotations = next;
    _recordChange('quotation', id, 'delete');
    _safeNotify();
    await _persistWorkspace();
    return true;
  }

  static String _formatLongDate(DateTime date) {
    const months = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final day = date.day.toString().padLeft(2, '0');
    return '${months[date.month - 1]} $day, ${date.year}';
  }

  AwardRecord? getAwardById(String id) {
    for (final a in _awards) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// Awards a quotation to its contractor, marks the quotation approved,
  /// records award history, and commits its grand total to committed budget.
  Future<AwardRecord?> awardQuotation({
    required String quotationId,
    String notes = '',
  }) async {
    final index = _quotations.indexWhere((q) => q.id == quotationId);
    if (index == -1) return null;

    // Prevent duplicate award entries for the same quotation.
    for (final existing in _awards) {
      if (existing.quotationId == quotationId) return existing;
    }

    final quote = _quotations[index];
    final nextQuotes = List<QuotationItem>.from(_quotations);
    nextQuotes[index] = quote.copyWith(status: QuotationStatus.approved);
    _quotations = nextQuotes;

    _idCounter += 1;
    final award = AwardRecord(
      id: 'awd_${DateTime.now().microsecondsSinceEpoch}_$_idCounter',
      quotationId: quote.id,
      quotationReference: quote.reference,
      contractor: quote.vendor,
      scope: quote.scope,
      awardedAmount: quote.grandTotal,
      awardedAt: DateTime.now(),
      notes: notes.trim(),
    );

    _awards = [award, ..._awards];
    _recordChange('award', award.id, 'award:${quote.reference}');
    _safeNotify();
    await _persistWorkspace();
    return award;
  }

  /// Creates a post-award change order (positive = addition, negative = credit).
  Future<ChangeOrder?> createChangeOrder({
    required String awardId,
    required String title,
    required String reason,
    required double amountDelta,
    ChangeOrderStatus status = ChangeOrderStatus.pending,
  }) async {
    final award = getAwardById(awardId);
    if (award == null) return null;

    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty || !amountDelta.isFinite) {
      throw ArgumentError('Valid title and amount are required.');
    }

    _idCounter += 1;
    final seq = (_changeOrders.length + 1).toString().padLeft(3, '0');
    final now = DateTime.now();
    final order = ChangeOrder(
      id: 'co_${now.microsecondsSinceEpoch}_$_idCounter',
      reference: 'CO-${now.year}-$seq',
      awardId: award.id,
      quotationReference: award.quotationReference,
      contractor: award.contractor,
      title: cleanTitle,
      reason: reason.trim(),
      amountDelta: amountDelta,
      status: status,
      createdAt: now,
      decidedAt: status == ChangeOrderStatus.pending ? null : now,
    );

    _changeOrders = [order, ..._changeOrders];
    _recordChange('change_order', order.id, 'create:${status.name}');
    _safeNotify();
    await _persistWorkspace();
    return order;
  }

  /// Updates the approval state of a change order (`pending`/`approved`/`rejected`).
  Future<ChangeOrder?> updateChangeOrderStatus(
    String changeOrderId,
    ChangeOrderStatus status,
  ) async {
    final index = _changeOrders.indexWhere((c) => c.id == changeOrderId);
    if (index == -1) return null;

    final next = List<ChangeOrder>.from(_changeOrders);
    final updated = next[index].copyWith(
      status: status,
      decidedAt: status == ChangeOrderStatus.pending ? null : DateTime.now(),
    );
    next[index] = updated;
    _changeOrders = next;

    _recordChange('change_order', changeOrderId, 'status:${status.name}');
    _safeNotify();
    await _persistWorkspace();
    return updated;
  }

  /// Deletes a change order and persists the updated workspace.
  Future<bool> deleteChangeOrder(String changeOrderId) async {
    final index = _changeOrders.indexWhere((c) => c.id == changeOrderId);
    if (index == -1) return false;

    final next = List<ChangeOrder>.from(_changeOrders)..removeAt(index);
    _changeOrders = next;
    _recordChange('change_order', changeOrderId, 'delete');
    _safeNotify();
    await _persistWorkspace();
    return true;
  }

  void _applySnapshot(ProjectWorkspaceSnapshot snapshot) {
    _projects = List<ProjectItem>.from(snapshot.projects);
    _activeProjectId = snapshot.activeProjectId;
    _rooms = List<RoomItem>.from(snapshot.rooms);
    _jobs = List<JobItem>.from(snapshot.jobs);
    _milestones = List<TimelineMilestone>.from(snapshot.milestones);
    _quotations = List<QuotationItem>.from(snapshot.quotations);
    _payments = List<PaymentItem>.from(snapshot.payments);
    _shoppingItems = List<ShoppingItem>.from(snapshot.shoppingItems);
    _settings = snapshot.settings;
    _pendingChanges = List<OfflineChangeRecord>.from(snapshot.pendingChanges);
    _scheduleHistory = List<ScheduleHistoryEntry>.from(snapshot.scheduleHistory);
    _awards = List<AwardRecord>.from(snapshot.awards);
    _changeOrders = List<ChangeOrder>.from(snapshot.changeOrders);
    _lastSavedAt = snapshot.savedAt;
  }

  void _recordChange(String entityType, String entityId, String action) {
    final next = List<OfflineChangeRecord>.from(_pendingChanges)
      ..add(
        OfflineChangeRecord(
          entityType: entityType,
          entityId: entityId,
          action: action,
          timestamp: DateTime.now(),
        ),
      );
    // Keep offline queue bounded so local JSON storage stays compact.
    if (next.length > 50) {
      next.removeRange(0, next.length - 50);
    }
    _pendingChanges = next;
  }

  Future<bool> _persistWorkspace() async {
    _syncState = DataSyncState.saving;
    _storageError = null;
    _safeNotify();

    final now = DateTime.now();
    final snapshot = ProjectWorkspaceSnapshot(
      savedAt: now,
      activeProjectId: _activeProjectId,
      projects: _projects,
      rooms: _rooms,
      jobs: _jobs,
      milestones: _milestones,
      quotations: _quotations,
      payments: _payments,
      shoppingItems: _shoppingItems,
      settings: _settings,
      pendingChanges: _pendingChanges,
      scheduleHistory: _scheduleHistory,
      awards: _awards,
      changeOrders: _changeOrders,
    );

    final result = await _repository.saveWorkspace(snapshot);
    if (_disposed) return result.isSuccess;

    if (!result.isSuccess) {
      _syncState = DataSyncState.error;
      _storageError = result.errorMessage;
      _safeNotify();
      return false;
    }

    _lastSavedAt = now;
    _syncState = DataSyncState.ready;
    _storageError = null;
    _safeNotify();
    return true;
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  static List<ProjectItem> _seedProjects() => [
        ProjectItem(
          id: 'proj_greenfield',
          name: 'Greenfield Rainwater & Home Remodel',
          description:
              'Full rooftop rainwater harvesting installation with 5,000L filtration tank alongside living, kitchen, bedroom, and bathroom upgrades.',
          location: 'Indiranagar, Bengaluru',
          budget: 50000,
          startDate: DateTime(2026, 11, 10),
          endDate: DateTime(2027, 2, 4),
          status: ProjectStatus.inProgress,
          createdAt: DateTime(2026, 11, 1),
          updatedAt: DateTime(2026, 12, 28),
        ),
        ProjectItem(
          id: 'proj_courtyard',
          name: 'Courtyard Cistern Upgrade',
          description:
              'Secondary underground recharge pit and drip irrigation manifold for the garden courtyard.',
          location: 'Whitefield, Bengaluru',
          budget: 14500,
          startDate: DateTime(2027, 2, 10),
          endDate: DateTime(2027, 3, 25),
          status: ProjectStatus.planning,
          createdAt: DateTime(2026, 12, 15),
          updatedAt: DateTime(2026, 12, 20),
        ),
      ];

  static List<RoomItem> _seedRooms() => const [
        RoomItem(
          id: 'r1',
          name: 'Living Room',
          category: 'Interior',
          description: 'Flooring, recessed LED lighting, and smart thermostat installation.',
          areaSqFt: 420,
          status: RoomStatus.inProgress,
          progress: 0.85,
          allocatedBudget: 14000,
          spentAmount: 11200,
          icon: Icons.chair_outlined,
        ),
        RoomItem(
          id: 'r2',
          name: 'Kitchen',
          category: 'Interior',
          description: 'Modular cabinetry, splashback sealing, and low-flow faucet upgrade.',
          areaSqFt: 260,
          status: RoomStatus.inProgress,
          progress: 0.90,
          allocatedBudget: 12500,
          spentAmount: 10800,
          icon: Icons.kitchen_outlined,
        ),
        RoomItem(
          id: 'r3',
          name: 'Primary Bedroom',
          category: 'Interior',
          description: 'Low-VOC matte wall finish, ceiling fan balancing, and dimmable lamps.',
          areaSqFt: 310,
          status: RoomStatus.completed,
          progress: 1.00,
          allocatedBudget: 9000,
          spentAmount: 9000,
          icon: Icons.bed_outlined,
        ),
        RoomItem(
          id: 'r4',
          name: 'Roof & Harvest Tank',
          category: 'Exterior',
          description: 'Gutter mesh guards, first-flush diverter, and 5,000L filtration tank.',
          areaSqFt: 680,
          status: RoomStatus.inProgress,
          progress: 0.45,
          allocatedBudget: 8500,
          spentAmount: 3900,
          icon: Icons.water_drop_outlined,
        ),
        RoomItem(
          id: 'r5',
          name: 'Bathroom',
          category: 'Utility',
          description: 'Shower floor waterproofing, anti-slip tiles, and water-saving fixtures.',
          areaSqFt: 110,
          status: RoomStatus.planned,
          progress: 0.20,
          allocatedBudget: 6000,
          spentAmount: 1200,
          icon: Icons.bathtub_outlined,
        ),
      ];

  static List<JobItem> _seedJobs() => [
        JobItem(
          id: 'j1',
          title: 'Install gutter leaf guards',
          roomName: 'Roof & Harvest Tank',
          category: 'Roofing',
          description: 'Fit stainless mesh leaf guards across all main roof gutters.',
          assignee: 'Arjun M.',
          priority: JobPriority.high,
          status: JobStatus.inProgress,
          dueDate: 'Jan 04',
          startDate: DateTime(2026, 12, 27),
          deadline: DateTime(2027, 1, 4),
          estimatedCost: 1400,
          actualCost: 1250,
        ),
        JobItem(
          id: 'j2',
          title: 'Mount recessed LED ceiling lights',
          roomName: 'Living Room',
          category: 'Electrical',
          description: 'Install 12 warm dimmable LED downlights with clean ceiling trim.',
          assignee: 'Priya S.',
          priority: JobPriority.medium,
          status: JobStatus.done,
          dueDate: 'Dec 28',
          startDate: DateTime(2026, 12, 18),
          deadline: DateTime(2026, 12, 28),
          estimatedCost: 2200,
          actualCost: 2100,
        ),
        JobItem(
          id: 'j3',
          title: 'Seal countertop splashback',
          roomName: 'Kitchen',
          category: 'Waterproofing',
          description: 'Apply mold-resistant silicone seal around backsplash and sink edge.',
          assignee: 'Rohan K.',
          priority: JobPriority.medium,
          status: JobStatus.done,
          dueDate: 'Dec 29',
          startDate: DateTime(2026, 12, 24),
          deadline: DateTime(2026, 12, 29),
          estimatedCost: 1100,
          actualCost: 1050,
        ),
        JobItem(
          id: 'j4',
          title: 'Pressure-test rainwater storage tank',
          roomName: 'Roof & Harvest Tank',
          category: 'Plumbing',
          description: 'Run full fill and leak test on the 5,000L tank and overflow line.',
          assignee: 'Arjun M.',
          priority: JobPriority.high,
          status: JobStatus.blocked,
          dueDate: 'Jan 08',
          startDate: DateTime(2027, 1, 2),
          deadline: DateTime(2027, 1, 8),
          estimatedCost: 1900,
          actualCost: 0,
          dependsOn: ['j1'],
        ),
        JobItem(
          id: 'j5',
          title: 'Final coat matte wall paint',
          roomName: 'Primary Bedroom',
          category: 'Painting',
          description: 'Complete second coat of low-VOC matte emulsion and edge touch-ups.',
          assignee: 'Neha D.',
          priority: JobPriority.low,
          status: JobStatus.done,
          dueDate: 'Dec 22',
          startDate: DateTime(2026, 12, 12),
          deadline: DateTime(2026, 12, 22),
          estimatedCost: 1600,
          actualCost: 1580,
        ),
        JobItem(
          id: 'j6',
          title: 'Waterproof shower floor membrane',
          roomName: 'Bathroom',
          category: 'Waterproofing',
          description: 'Lay two-coat elastomeric membrane before anti-slip porcelain tiling.',
          assignee: 'Rohan K.',
          priority: JobPriority.high,
          status: JobStatus.quoted,
          dueDate: 'Jan 12',
          startDate: DateTime(2027, 1, 6),
          deadline: DateTime(2027, 1, 12),
          estimatedCost: 2100,
          actualCost: 0,
          dependsOn: ['j3'],
        ),
        JobItem(
          id: 'j7',
          title: 'Install smart thermostat & sensor',
          roomName: 'Living Room',
          category: 'Electrical',
          description: 'Wire controller and calibrate room temperature and humidity sensor.',
          assignee: 'Priya S.',
          priority: JobPriority.low,
          status: JobStatus.done,
          dueDate: 'Dec 26',
          startDate: DateTime(2026, 12, 22),
          deadline: DateTime(2026, 12, 26),
          estimatedCost: 650,
          actualCost: 620,
          dependsOn: ['j2'],
        ),
      ];

  static List<TimelineMilestone> _seedMilestones() => const [
        TimelineMilestone(
          id: 'm1',
          title: 'Site Survey & Design Sign-off',
          phase: 'Phase 1',
          dateRange: 'Nov 10 – Nov 20',
          owner: 'Lead Architect',
          status: MilestoneStatus.completed,
          progress: 1.0,
          summary:
              'Measurements, roof catchment sizing, and material palette approved.',
          checkpoints: [
            MilestoneCheckpoint(label: 'Roof area measured', completed: true),
            MilestoneCheckpoint(label: 'Tank capacity approved', completed: true),
            MilestoneCheckpoint(label: 'Design drawings signed', completed: true),
          ],
        ),
        TimelineMilestone(
          id: 'm2',
          title: 'Bedroom & Living Finishing',
          phase: 'Phase 2',
          dateRange: 'Nov 21 – Dec 28',
          owner: 'Interior Team',
          status: MilestoneStatus.completed,
          progress: 1.0,
          summary:
              'Flooring, electrical fixtures, and painting completed within budget.',
          checkpoints: [
            MilestoneCheckpoint(label: 'Living room flooring laid', completed: true),
            MilestoneCheckpoint(label: 'LED lighting commissioned', completed: true),
            MilestoneCheckpoint(label: 'Bedroom matte coat done', completed: true),
          ],
        ),
        TimelineMilestone(
          id: 'm3',
          title: 'Kitchen & Rainwater System',
          phase: 'Phase 3',
          dateRange: 'Dec 29 – Jan 15',
          owner: 'Plumbing & Roof',
          status: MilestoneStatus.active,
          progress: 0.67,
          summary:
              'Gutter routing, filtration chamber, and final countertop seal underway.',
          checkpoints: [
            MilestoneCheckpoint(label: 'Kitchen countertop sealed', completed: true),
            MilestoneCheckpoint(label: 'Gutter mesh installed', completed: true),
            MilestoneCheckpoint(label: 'Tank pressure test passed', completed: false),
          ],
        ),
        TimelineMilestone(
          id: 'm4',
          title: 'Bathroom Remodel & Fixtures',
          phase: 'Phase 4',
          dateRange: 'Jan 16 – Jan 28',
          owner: 'Utility Crew',
          status: MilestoneStatus.upcoming,
          progress: 0.0,
          summary:
              'Waterproofing, tile laying, and low-flow sanitaryware installation.',
          checkpoints: [
            MilestoneCheckpoint(label: 'Waterproof membrane cured', completed: false),
            MilestoneCheckpoint(label: 'Floor tiles installed', completed: false),
            MilestoneCheckpoint(label: 'Fixtures leak tested', completed: false),
          ],
        ),
        TimelineMilestone(
          id: 'm5',
          title: 'Inspection & Final Handover',
          phase: 'Phase 5',
          dateRange: 'Jan 29 – Feb 04',
          owner: 'Project Manager',
          status: MilestoneStatus.upcoming,
          progress: 0.0,
          summary:
              'Full flow test, punch-list verification, and warranty handover.',
          checkpoints: [
            MilestoneCheckpoint(label: 'Final punch list cleared', completed: false),
            MilestoneCheckpoint(label: 'Warranty docs handed over', completed: false),
          ],
        ),
      ];

  static List<QuotationItem> _seedQuotations() => [
        QuotationItem(
          id: 'q1',
          reference: 'QT-2026-014',
          vendor: 'AquaFlow Systems',
          contactPerson: 'Suresh Menon',
          phone: '+91 98450 22104',
          email: 'quotes@aquaflow.example',
          address: '14th Main, HSR Layout, Bengaluru',
          scope: 'Rainwater filtration & 5,000L tank setup',
          amount: 7200,
          status: QuotationStatus.approved,
          validUntil: 'Jan 20, 2027',
          validityDate: DateTime(2027, 1, 20),
          lineItems: const [
            '5,000L UV-stabilized storage tank — 3,200',
            'First-flush diverter & mesh filter — 1,100',
            'Piping & stainless clamps — 700',
          ],
          workScopeItems: const [
            QuotationLineItem(
              description: '5,000L UV-stabilized storage tank',
              quantity: 1,
              unit: 'unit',
              unitPrice: 3200,
            ),
            QuotationLineItem(
              description: 'First-flush diverter & mesh filter',
              quantity: 1,
              unit: 'kit',
              unitPrice: 1100,
            ),
            QuotationLineItem(
              description: 'Piping & stainless clamps',
              quantity: 1,
              unit: 'lot',
              unitPrice: 700,
            ),
          ],
          labourCost: 1000,
          materialCost: 0,
          exclusions: const [
            'Structural roof reinforcement',
            'Municipal plumbing permit fees',
          ],
          taxRatePercent: 18,
          additionalFees: 120,
          warranty: '5 years on tank, 2 years on workmanship',
          depositAmount: 2500,
          optionalAddOns: const [
            QuotationAdjustmentItem(
              label: 'Smart tank level sensor',
              amount: 320,
              included: true,
            ),
            QuotationAdjustmentItem(
              label: 'Extended 5-year service pack',
              amount: 450,
              included: false,
            ),
          ],
          allowances: const [
            QuotationAdjustmentItem(
              label: 'Pipe rerouting allowance',
              amount: 250,
            ),
          ],
        ),
        QuotationItem(
          id: 'q2',
          reference: 'QT-2026-018',
          vendor: 'BrightLine Electrical',
          contactPerson: 'Kavya Nair',
          phone: '+91 99001 44512',
          email: 'billing@brightline.example',
          address: '80 Feet Road, Indiranagar, Bengaluru',
          scope: 'Smart lighting & surge protection upgrade',
          amount: 3450,
          status: QuotationStatus.pending,
          validUntil: 'Jan 14, 2027',
          validityDate: DateTime(2027, 1, 14),
          lineItems: const [
            'Dimmable LED downlights (18 units) — 1,350',
            'Smart wall switches & hub — 750',
          ],
          workScopeItems: const [
            QuotationLineItem(
              description: 'Dimmable LED downlights',
              quantity: 18,
              unit: 'pcs',
              unitPrice: 75,
            ),
            QuotationLineItem(
              description: 'Smart wall switches & hub',
              quantity: 1,
              unit: 'set',
              unitPrice: 750,
            ),
          ],
          labourCost: 700,
          materialCost: 200,
          exclusions: const ['False ceiling patching and repainting'],
          taxRatePercent: 12,
          additionalFees: 90,
          warranty: '2 years manufacturer & installation warranty',
          depositAmount: 1000,
        ),
        QuotationItem(
          id: 'q3',
          reference: 'QT-2026-021',
          vendor: 'StoneCraft Bath',
          contactPerson: 'Manoj Rao',
          phone: '+91 97400 77821',
          email: 'projects@stonecraft.example',
          address: 'Whitefield Main Rd, Bengaluru',
          scope: 'Bathroom tiling & low-flow fixture pack',
          amount: 5100,
          status: QuotationStatus.pending,
          validUntil: 'Jan 25, 2027',
          validityDate: DateTime(2027, 1, 25),
          lineItems: const [
            'Anti-slip porcelain floor tiles — 1,500',
            'Low-flow rain shower & mixer — 1,200',
          ],
          workScopeItems: const [
            QuotationLineItem(
              description: 'Anti-slip porcelain floor tiles',
              quantity: 1,
              unit: 'lot',
              unitPrice: 1500,
            ),
            QuotationLineItem(
              description: 'Low-flow rain shower & mixer',
              quantity: 1,
              unit: 'set',
              unitPrice: 1200,
            ),
          ],
          labourCost: 1300,
          materialCost: 500,
          exclusions: const ['Concealed cistern relocation', 'Vanity mirror'],
          taxRatePercent: 10,
          additionalFees: 150,
          warranty: '3 years waterproofing warranty',
          depositAmount: 1500,
          optionalAddOns: const [
            QuotationAdjustmentItem(
              label: 'Heated towel rail install',
              amount: 280,
              included: false,
            ),
          ],
          allowances: const [
            QuotationAdjustmentItem(
              label: 'Tile wastage contingency (10%)',
              amount: 180,
            ),
          ],
        ),
        QuotationItem(
          id: 'q4',
          reference: 'QT-2026-011',
          vendor: 'Metro Paints Co.',
          contactPerson: 'Deepak Verma',
          phone: '+91 98860 33190',
          email: 'sales@metropaints.example',
          address: 'Koramangala 4th Block, Bengaluru',
          scope: 'Exterior weatherproof coating quote',
          amount: 2800,
          status: QuotationStatus.draft,
          validUntil: 'Feb 01, 2027',
          validityDate: DateTime(2027, 2, 1),
          lineItems: const [
            'Elastomeric primer & sealer — 900',
            'Weather-shield matte topcoat — 1,100',
          ],
          workScopeItems: const [
            QuotationLineItem(
              description: 'Elastomeric primer & sealer',
              quantity: 1,
              unit: 'lot',
              unitPrice: 900,
            ),
            QuotationLineItem(
              description: 'Weather-shield matte topcoat',
              quantity: 1,
              unit: 'lot',
              unitPrice: 1100,
            ),
          ],
          labourCost: 500,
          materialCost: 0,
          exclusions: const ['Exterior scaffolding rental above 2 floors'],
          taxRatePercent: 12,
          additionalFees: 0,
          warranty: '4 years anti-peel finish warranty',
          depositAmount: 700,
        ),
      ];

  static List<PaymentItem> _seedPayments() => const [
        PaymentItem(
          id: 'p1',
          title: 'Living Room Flooring & Trim',
          vendor: 'OakLine Interiors',
          category: 'Materials',
          amount: 8400,
          date: 'Dec 08',
          status: PaymentStatus.paid,
          method: 'Bank Transfer',
        ),
        PaymentItem(
          id: 'p2',
          title: 'Kitchen Cabinetry Milestone',
          vendor: 'ModKitchen Studio',
          category: 'Fixtures',
          amount: 9200,
          date: 'Dec 15',
          status: PaymentStatus.paid,
          method: 'Bank Transfer',
        ),
        PaymentItem(
          id: 'p3',
          title: 'Bedroom Painting & Lighting',
          vendor: 'Neha Decor Crew',
          category: 'Labor',
          amount: 6500,
          date: 'Dec 21',
          status: PaymentStatus.paid,
          method: 'UPI',
        ),
        PaymentItem(
          id: 'p4',
          title: 'Rainwater Tank Deposit',
          vendor: 'AquaFlow Systems',
          category: 'Materials',
          amount: 4500,
          date: 'Dec 27',
          status: PaymentStatus.paid,
          method: 'Card',
        ),
        PaymentItem(
          id: 'p5',
          title: 'Electrical Fixtures Balance',
          vendor: 'BrightLine Electrical',
          category: 'Labor',
          amount: 3800,
          date: 'Jan 05',
          status: PaymentStatus.pending,
          method: 'Bank Transfer',
        ),
        PaymentItem(
          id: 'p6',
          title: 'Municipal Harvest Permit',
          vendor: 'City Water Board',
          category: 'Permits',
          amount: 1400,
          date: 'Dec 20',
          status: PaymentStatus.overdue,
          method: 'Portal',
        ),
        PaymentItem(
          id: 'p7',
          title: 'Kitchen Countertop Sealing',
          vendor: 'StoneCraft Bath',
          category: 'Fixtures',
          amount: 2300,
          date: 'Jan 10',
          status: PaymentStatus.pending,
          method: 'Card',
        ),
      ];

  static List<ShoppingItem> _seedShoppingItems() => const [
        ShoppingItem(
          id: 's1',
          name: 'Stainless Gutter Mesh Roll',
          category: 'Roofing',
          roomName: 'Roof & Harvest Tank',
          quantity: 4,
          unit: 'rolls',
          unitPrice: 85,
          isPurchased: true,
        ),
        ShoppingItem(
          id: 's2',
          name: 'First-Flush Diverter Kit',
          category: 'Plumbing',
          roomName: 'Roof & Harvest Tank',
          quantity: 2,
          unit: 'kits',
          unitPrice: 140,
          isPurchased: false,
        ),
        ShoppingItem(
          id: 's3',
          name: 'Warm Recessed LED Downlights',
          category: 'Lighting',
          roomName: 'Living Room',
          quantity: 12,
          unit: 'pcs',
          unitPrice: 38,
          isPurchased: true,
        ),
        ShoppingItem(
          id: 's4',
          name: 'Low-VOC Matte Interior Paint',
          category: 'Paint',
          roomName: 'Primary Bedroom',
          quantity: 6,
          unit: 'gal',
          unitPrice: 62,
          isPurchased: true,
        ),
        ShoppingItem(
          id: 's5',
          name: 'Anti-Slip Porcelain Tile Box',
          category: 'Flooring',
          roomName: 'Bathroom',
          quantity: 14,
          unit: 'boxes',
          unitPrice: 54,
          isPurchased: false,
        ),
        ShoppingItem(
          id: 's6',
          name: 'Silicone Waterproof Sealant',
          category: 'Supplies',
          roomName: 'Kitchen',
          quantity: 5,
          unit: 'tubes',
          unitPrice: 18,
          isPurchased: false,
        ),
      ];

  static List<AwardRecord> _seedAwards() => [
        AwardRecord(
          id: 'awd_initial_q1',
          quotationId: 'q1',
          quotationReference: 'QT-2026-014',
          contractor: 'AquaFlow Systems',
          scope: 'Rainwater filtration & 5,000L tank setup',
          awardedAmount: 7200,
          awardedAt: DateTime(2026, 12, 18),
          notes: 'Approved contractor for primary rainwater harvesting package.',
        ),
      ];

  static List<ChangeOrder> _seedChangeOrders() => [
        ChangeOrder(
          id: 'co_initial_1',
          reference: 'CO-2026-001',
          awardId: 'awd_initial_q1',
          quotationReference: 'QT-2026-014',
          contractor: 'AquaFlow Systems',
          title: 'Stainless first-flush housing upgrade',
          reason: 'Upgraded from PVC to UV-resistant stainless steel housing.',
          amountDelta: 450,
          status: ChangeOrderStatus.approved,
          createdAt: DateTime(2026, 12, 22),
          decidedAt: DateTime(2026, 12, 23),
        ),
        ChangeOrder(
          id: 'co_initial_2',
          reference: 'CO-2026-002',
          awardId: 'awd_initial_q1',
          quotationReference: 'QT-2026-014',
          contractor: 'AquaFlow Systems',
          title: 'Smart tank level sensor wiring',
          reason: 'Add conduit and wall display inside utility room.',
          amountDelta: 320,
          status: ChangeOrderStatus.pending,
          createdAt: DateTime(2026, 12, 29),
        ),
      ];
}
