import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/auth_models.dart';
import '../utils/credential_hasher.dart';
import '../utils/validators.dart';
import 'session_manager.dart';

/// Local authentication service with salted SHA-256 credential storage,
/// login validation, brute-force lockout protection, and session management.
///
/// NOTE: Because this project has no backend, credentials are verified locally.
/// For production apps with a backend, replace this service with server-side
/// authentication and store secrets via platform-encrypted storage (e.g.
/// `flutter_secure_storage` / Android Keystore / iOS Keychain).
class AuthService {
  AuthService({
    Duration? latency,
    SessionManager? sessionManager,
    this.maxFailedAttempts = 5,
    this.lockoutDuration = const Duration(seconds: 30),
    this.hashIterations = CredentialHasher.defaultIterations,
  })  : _latency = latency ?? const Duration(milliseconds: 900),
        _sessionManager = sessionManager ?? SessionManager();

  static const String demoUsername = 'admin';
  static const String demoPassword = 'password123';
  static const String demoDisplayName = 'Administrator';
  static const String demoRole = 'Planner';

  static const String _accountsKey = 'auth_local_accounts';
  static const String _attemptsKey = 'auth_failed_attempts';

  final Duration _latency;
  final SessionManager _sessionManager;
  final int maxFailedAttempts;
  final Duration lockoutDuration;
  final int hashIterations;

  /// Loads any saved username when the user previously chose "Remember me".
  Future<RememberedCredentials> loadRememberedCredentials() {
    return _sessionManager.loadRememberedCredentials();
  }

  /// Restores an unexpired session if one exists.
  Future<({AuthSession? session, bool expired})> restoreSession() {
    return _sessionManager.restoreSession();
  }

  /// Extends the active session expiration window.
  Future<AuthSession?> refreshSession() {
    return _sessionManager.refreshSession();
  }

  /// Ends the active session while keeping the remembered username if enabled.
  Future<void> signOut() {
    return _sessionManager.clearSession();
  }

  /// Returns the remaining lockout duration for [username], if locked.
  Future<Duration?> getLockoutRemaining(String username) async {
    final normalized = username.trim().toLowerCase();
    if (normalized.isEmpty) return null;

    final state = await _loadAttemptState(normalized);
    final lockedUntil = state.lockedUntil;
    if (lockedUntil == null) return null;

    final remaining = lockedUntil.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      await _clearAttemptState(normalized);
      return null;
    }
    return remaining;
  }

  /// Validates input, checks lockout, verifies salted hash, and creates a session.
  Future<AuthResult> signIn({
    required String username,
    required String password,
    required bool rememberMe,
  }) async {
    final validation = Validators.validateLoginForm(
      username: username,
      password: password,
    );
    if (!validation.isValid) {
      return AuthResult.failure(
        errorCode: AuthErrorCode.validationFailed,
        errorMessage:
            validation.firstError ?? 'Please enter valid sign-in credentials.',
      );
    }

    if (_latency > Duration.zero) {
      await Future<void>.delayed(_latency);
    }

    final normalizedKey = username.trim().toLowerCase();

    final remainingLock = await getLockoutRemaining(normalizedKey);
    if (remainingLock != null) {
      final seconds = remainingLock.inSeconds.clamp(1, 3600);
      return AuthResult.failure(
        errorCode: AuthErrorCode.accountLocked,
        errorMessage:
            'Too many failed attempts. Please wait $seconds seconds before trying again.',
        lockoutDuration: remainingLock,
      );
    }

    try {
      final accounts = await _ensureAccountsLoaded();
      final account = accounts[normalizedKey];

      // Always run a hash comparison even for unknown accounts to minimize
      // timing differences and avoid leaking whether a username exists.
      final validPassword = account != null
          ? CredentialHasher.verifyPassword(password, account.passwordRecord)
          : _dummyVerify(password);

      if (account == null || !validPassword) {
        return _recordFailedAttempt(normalizedKey);
      }

      await _clearAttemptState(normalizedKey);

      final session = await _sessionManager.createSession(
        user: account.user,
        rememberMe: rememberMe,
      );

      return AuthResult.success(session);
    } catch (_) {
      return const AuthResult.failure(
        errorCode: AuthErrorCode.storageError,
        errorMessage:
            'Unable to verify credentials right now. Please try again.',
      );
    }
  }

  bool _dummyVerify(String password) {
    final dummyRecord = CredentialHasher.hashPassword(
      '__invalid_account_sentinel__',
      iterations: hashIterations,
    );
    CredentialHasher.verifyPassword(password, dummyRecord);
    return false;
  }

  Future<AuthResult> _recordFailedAttempt(String normalizedKey) async {
    final state = await _loadAttemptState(normalizedKey);
    final nextCount = state.count + 1;

    if (nextCount >= maxFailedAttempts) {
      final lockedUntil = DateTime.now().add(lockoutDuration);
      await _saveAttemptState(
        normalizedKey,
        _AttemptState(count: nextCount, lockedUntil: lockedUntil),
      );
      final seconds = lockoutDuration.inSeconds.clamp(1, 3600);
      return AuthResult.failure(
        errorCode: AuthErrorCode.accountLocked,
        errorMessage:
            'Too many failed attempts. Account locked for $seconds seconds.',
        lockoutDuration: lockoutDuration,
      );
    }

    await _saveAttemptState(
      normalizedKey,
      _AttemptState(count: nextCount, lockedUntil: null),
    );
    final remaining = maxFailedAttempts - nextCount;
    return AuthResult.failure(
      errorCode: AuthErrorCode.invalidCredentials,
      errorMessage:
          'Invalid username or password. $remaining attempt${remaining == 1 ? '' : 's'} remaining before temporary lockout.',
    );
  }

  Future<Map<String, StoredAccount>> _ensureAccountsLoaded() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_accountsKey);
    final parsed = <String, StoredAccount>{};

    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (key is String) {
              final account = StoredAccount.fromJson(value);
              if (account != null) {
                parsed[key.toLowerCase()] = account;
              }
            }
          });
        }
      } catch (_) {
        // Corrupted store falls through to re-seeding the default account.
      }
    }

    if (parsed.isEmpty) {
      final seeded = StoredAccount(
        user: const AuthUser(
          username: demoUsername,
          displayName: demoDisplayName,
          role: demoRole,
        ),
        passwordRecord: CredentialHasher.hashPassword(
          demoPassword,
          iterations: hashIterations,
        ),
      );
      parsed[demoUsername] = seeded;

      final encoded = <String, dynamic>{};
      parsed.forEach((k, v) => encoded[k] = v.toJson());
      await prefs.setString(_accountsKey, jsonEncode(encoded));
    }

    return parsed;
  }

  Future<_AttemptState> _loadAttemptState(String normalizedKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_attemptsKey);
      if (raw == null || raw.isEmpty) return const _AttemptState();

      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const _AttemptState();
      final entry = decoded[normalizedKey];
      if (entry is! Map) return const _AttemptState();

      final count = entry['count'];
      final lockedUntilMs = entry['lockedUntilMs'];
      return _AttemptState(
        count: count is int ? count : 0,
        lockedUntil: lockedUntilMs is int
            ? DateTime.fromMillisecondsSinceEpoch(lockedUntilMs)
            : null,
      );
    } catch (_) {
      return const _AttemptState();
    }
  }

  Future<void> _saveAttemptState(
    String normalizedKey,
    _AttemptState state,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = _readAllAttempts(prefs.getString(_attemptsKey));
      map[normalizedKey] = {
        'count': state.count,
        if (state.lockedUntil != null)
          'lockedUntilMs': state.lockedUntil!.millisecondsSinceEpoch,
      };
      await prefs.setString(_attemptsKey, jsonEncode(map));
    } catch (_) {
      // Ignore storage failure for rate-limit bookkeeping.
    }
  }

  Future<void> _clearAttemptState(String normalizedKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = _readAllAttempts(prefs.getString(_attemptsKey));
      if (map.remove(normalizedKey) != null) {
        await prefs.setString(_attemptsKey, jsonEncode(map));
      }
    } catch (_) {
      // Ignore storage errors when resetting attempt counter.
    }
  }

  Map<String, dynamic> _readAllAttempts(String? raw) {
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      // Treat corrupted attempt records as empty.
    }
    return <String, dynamic>{};
  }
}

class _AttemptState {
  const _AttemptState({
    this.count = 0,
    this.lockedUntil,
  });

  final int count;
  final DateTime? lockedUntil;
}
