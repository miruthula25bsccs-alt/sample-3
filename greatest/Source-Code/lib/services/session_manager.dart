import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/auth_models.dart';
import '../utils/credential_hasher.dart';

/// Manages active session lifecycle, expiration, and local persistence.
///
/// Remembered sessions are persisted with a longer TTL (`rememberedTtl`).
/// Non-remembered sessions are kept in memory with a shorter TTL (`sessionTtl`)
/// so closing the app requires signing in again. Only the SHA-256 hash of the
/// session token is stored—never the raw bearer token.
class SessionManager {
  SessionManager({
    this.sessionTtl = const Duration(minutes: 30),
    this.rememberedTtl = const Duration(days: 7),
  });

  static const String _sessionKey = 'auth_active_session';
  static const String _rememberMeKey = 'auth_remember_me';
  static const String _rememberedUsernameKey = 'auth_remembered_username';

  final Duration sessionTtl;
  final Duration rememberedTtl;

  AuthSession? _memorySession;

  AuthSession? get currentSession => _memorySession;

  /// Creates and stores a new session for [user].
  Future<AuthSession> createSession({
    required AuthUser user,
    required bool rememberMe,
  }) async {
    final now = DateTime.now();
    final ttl = rememberMe ? rememberedTtl : sessionTtl;
    final rawToken = CredentialHasher.generateSessionToken();
    final tokenHash = CredentialHasher.sha256Hex(rawToken);
    final sessionId = CredentialHasher.generateRandomHex(12);

    final session = AuthSession(
      user: user,
      sessionId: sessionId,
      tokenHash: tokenHash,
      issuedAt: now,
      expiresAt: now.add(ttl),
      rememberMe: rememberMe,
    );

    _memorySession = session;
    await _persistRememberedPreference(
      username: user.username,
      rememberMe: rememberMe,
    );

    if (rememberMe) {
      await _persistSession(session);
    } else {
      await _removePersistedSession();
    }

    return session;
  }

  /// Restores a persisted session if present and unexpired.
  ///
  /// Returns `(session, expired)` where `expired == true` signals that a
  /// previously persisted session was found past its expiration and cleared.
  Future<({AuthSession? session, bool expired})> restoreSession() async {
    if (_memorySession != null) {
      if (_memorySession!.isExpired) {
        await clearSession();
        return (session: null, expired: true);
      }
      return (session: _memorySession, expired: false);
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_sessionKey);
      if (raw == null || raw.isEmpty) {
        return (session: null, expired: false);
      }

      final decoded = jsonDecode(raw);
      final session = AuthSession.fromJson(decoded);
      if (session == null) {
        await prefs.remove(_sessionKey);
        return (session: null, expired: false);
      }

      if (session.isExpired) {
        await prefs.remove(_sessionKey);
        return (session: null, expired: true);
      }

      _memorySession = session;
      return (session: session, expired: false);
    } catch (_) {
      return (session: null, expired: false);
    }
  }

  /// Extends the active session expiration window if it is still valid.
  Future<AuthSession?> refreshSession() async {
    final active = _memorySession;
    if (active == null || active.isExpired) {
      await clearSession();
      return null;
    }

    final ttl = active.rememberMe ? rememberedTtl : sessionTtl;
    final refreshed = active.copyWith(expiresAt: DateTime.now().add(ttl));
    _memorySession = refreshed;

    if (refreshed.rememberMe) {
      await _persistSession(refreshed);
    }

    return refreshed;
  }

  /// Clears the active session while keeping the remembered username if enabled.
  Future<void> clearSession() async {
    _memorySession = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionKey);
      final rememberMe = prefs.getBool(_rememberMeKey) ?? false;
      if (!rememberMe) {
        await prefs.remove(_rememberedUsernameKey);
      }
    } catch (_) {
      // Non-fatal: in-memory session is already cleared.
    }
  }

  /// Loads any saved username when the user previously chose "Remember me".
  Future<RememberedCredentials> loadRememberedCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rememberMe = prefs.getBool(_rememberMeKey) ?? false;
      final username =
          rememberMe ? (prefs.getString(_rememberedUsernameKey) ?? '') : '';
      return RememberedCredentials(
        username: username,
        rememberMe: rememberMe,
      );
    } catch (_) {
      return const RememberedCredentials(username: '', rememberMe: false);
    }
  }

  Future<void> _persistSession(AuthSession session) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sessionKey, jsonEncode(session.toJson()));
    } catch (_) {
      // Keep active in-memory session even if disk write fails.
    }
  }

  Future<void> _removePersistedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionKey);
    } catch (_) {
      // Ignore storage errors when clearing stale session.
    }
  }

  Future<void> _persistRememberedPreference({
    required String username,
    required bool rememberMe,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_rememberMeKey, rememberMe);
      if (rememberMe) {
        await prefs.setString(_rememberedUsernameKey, username);
      } else {
        await prefs.remove(_rememberedUsernameKey);
      }
    } catch (_) {
      // Non-fatal: authentication succeeds even if preference write fails.
    }
  }
}
