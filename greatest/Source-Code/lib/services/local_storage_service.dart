import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Result wrapper for local storage operations that never throws uncaught errors.
class StorageResult<T> {
  const StorageResult.ok(this.value)
      : isSuccess = true,
        errorMessage = null;

  const StorageResult.failure(this.errorMessage)
      : isSuccess = false,
        value = null;

  final bool isSuccess;
  final T? value;
  final String? errorMessage;
}

/// Fault-tolerant JSON persistence wrapper backed by [SharedPreferences].
class LocalStorageService {
  const LocalStorageService();

  Future<StorageResult<Map<String, dynamic>?>> readJsonMap(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) {
        return const StorageResult.ok(null);
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return StorageResult.ok(Map<String, dynamic>.from(decoded));
      }
      return const StorageResult.failure(
        'Stored data is corrupted or has an unexpected format.',
      );
    } catch (_) {
      return const StorageResult.failure(
        'Unable to read local storage data.',
      );
    }
  }

  Future<StorageResult<List<dynamic>?>> readJsonList(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) {
        return const StorageResult.ok(null);
      }
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return StorageResult.ok(decoded);
      }
      return const StorageResult.failure(
        'Stored list is corrupted or has an unexpected format.',
      );
    } catch (_) {
      return const StorageResult.failure(
        'Unable to read local list data.',
      );
    }
  }

  Future<StorageResult<String?>> readString(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return StorageResult.ok(prefs.getString(key));
    } catch (_) {
      return const StorageResult.failure(
        'Unable to read local storage key.',
      );
    }
  }

  Future<StorageResult<bool>> writeJson(
    String key,
    Object value,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(value);
      final saved = await prefs.setString(key, encoded);
      if (!saved) {
        return const StorageResult.failure(
          'Local storage refused to save the updated data.',
        );
      }
      return const StorageResult.ok(true);
    } catch (_) {
      return const StorageResult.failure(
        'Unable to save data locally on this device.',
      );
    }
  }

  Future<StorageResult<bool>> writeString(String key, String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setString(key, value);
      if (!saved) {
        return const StorageResult.failure(
          'Local storage refused to save the value.',
        );
      }
      return const StorageResult.ok(true);
    } catch (_) {
      return const StorageResult.failure(
        'Unable to write string value to local storage.',
      );
    }
  }

  Future<StorageResult<bool>> remove(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(key);
      return const StorageResult.ok(true);
    } catch (_) {
      return const StorageResult.failure(
        'Unable to remove local storage entry.',
      );
    }
  }
}
