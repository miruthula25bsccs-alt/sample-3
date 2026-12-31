import 'dart:convert';

import '../models/project_models.dart';
import 'local_storage_service.dart';

/// Offline-first repository handling workspace persistence, legacy key
/// migration, and validated JSON backup export/import.
class ProjectRepository {
  ProjectRepository({LocalStorageService? storage})
      : _storage = storage ?? const LocalStorageService();

  static const String workspaceKey = 'workspace_snapshot_v1';

  // Legacy keys from earlier builds — read during migration so existing user
  // projects and active selection are always preserved.
  static const String legacyProjectsKey = 'managed_projects_v1';
  static const String legacyActiveProjectKey = 'managed_active_project_id_v1';

  final LocalStorageService _storage;

  /// Loads the saved workspace snapshot, falling back to legacy project keys
  /// if no v1 snapshot exists yet. Returns `null` value if storage is empty.
  Future<StorageResult<ProjectWorkspaceSnapshot?>> loadWorkspace({
    required ProjectWorkspaceSnapshot fallbackDefaults,
  }) async {
    final snapshotResult = await _storage.readJsonMap(workspaceKey);
    if (!snapshotResult.isSuccess) {
      return StorageResult.failure(snapshotResult.errorMessage);
    }

    final rawSnapshot = snapshotResult.value;
    if (rawSnapshot != null) {
      final parsed = ProjectWorkspaceSnapshot.fromJson(rawSnapshot);
      if (parsed != null) {
        return StorageResult.ok(parsed);
      }
      // Snapshot exists but is invalid; try preserving legacy project records
      // instead of silently throwing away user data.
      final migrated = await _tryMigrateLegacyProjects(fallbackDefaults);
      if (migrated != null) {
        return StorageResult.ok(migrated);
      }
      return const StorageResult.failure(
        'Saved workspace snapshot could not be parsed. Using current data safely.',
      );
    }

    // No v1 snapshot yet: check if legacy project keys exist and migrate them.
    final migrated = await _tryMigrateLegacyProjects(fallbackDefaults);
    if (migrated != null) {
      await saveWorkspace(migrated);
      return StorageResult.ok(migrated);
    }

    return const StorageResult.ok(null);
  }

  /// Persists the complete versioned workspace snapshot locally.
  Future<StorageResult<bool>> saveWorkspace(
    ProjectWorkspaceSnapshot snapshot,
  ) {
    return _storage.writeJson(workspaceKey, snapshot.toJson());
  }

  /// Produces a pretty-printed JSON backup of [snapshot].
  String exportBackupJson(ProjectWorkspaceSnapshot snapshot) {
    return const JsonEncoder.withIndent('  ').convert(snapshot.toJson());
  }

  /// Validates and decodes a JSON backup string without modifying storage.
  StorageResult<ProjectWorkspaceSnapshot> parseBackupJson(String rawJson) {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      return const StorageResult.failure('Please paste a JSON backup first.');
    }

    try {
      final decoded = jsonDecode(trimmed);
      final snapshot = ProjectWorkspaceSnapshot.fromJson(decoded);
      if (snapshot == null) {
        return const StorageResult.failure(
          'Backup JSON does not match a valid RainWater workspace schema (v1).',
        );
      }
      return StorageResult.ok(snapshot);
    } on FormatException {
      return const StorageResult.failure(
        'Invalid JSON syntax. Please check the backup text and try again.',
      );
    } catch (_) {
      return const StorageResult.failure(
        'Unable to import this backup payload.',
      );
    }
  }

  Future<ProjectWorkspaceSnapshot?> _tryMigrateLegacyProjects(
    ProjectWorkspaceSnapshot fallbackDefaults,
  ) async {
    final legacyListResult = await _storage.readJsonList(legacyProjectsKey);
    if (!legacyListResult.isSuccess || legacyListResult.value == null) {
      return null;
    }

    final projects = <ProjectItem>[];
    for (final entry in legacyListResult.value!) {
      final item = ProjectItem.fromJson(entry);
      if (item != null) {
        projects.add(item);
      }
    }
    if (projects.isEmpty) return null;

    final activeResult = await _storage.readString(legacyActiveProjectKey);
    final candidateId = activeResult.value;
    final activeProjectId = candidateId != null &&
            projects.any((p) => p.id == candidateId)
        ? candidateId
        : projects.first.id;

    return ProjectWorkspaceSnapshot(
      savedAt: DateTime.now(),
      activeProjectId: activeProjectId,
      projects: projects,
      rooms: fallbackDefaults.rooms,
      jobs: fallbackDefaults.jobs,
      milestones: fallbackDefaults.milestones,
      quotations: fallbackDefaults.quotations,
      payments: fallbackDefaults.payments,
      shoppingItems: fallbackDefaults.shoppingItems,
      settings: fallbackDefaults.settings,
      pendingChanges: const <OfflineChangeRecord>[],
    );
  }
}
