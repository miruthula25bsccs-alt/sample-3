import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/auth_models.dart';
import '../services/auth_service.dart';

/// App-wide authentication state controller.
///
/// Acts as the single source of truth for [AuthStatus], active [AuthSession],
/// remembered username, lockout countdowns, and session expiration handling.
class AuthController extends ChangeNotifier {
  AuthController({AuthService? authService})
      : _authService = authService ?? AuthService();

  final AuthService _authService;

  AuthStatus _status = AuthStatus.initializing;
  AuthSession? _session;
  String _rememberedUsername = '';
  bool _rememberMe = false;
  String? _errorMessage;
  String? _noticeMessage;
  Duration _lockoutRemaining = Duration.zero;
  Timer? _lockoutTimer;
  bool _disposed = false;

  AuthService get authService => _authService;
  AuthStatus get status => _status;
  AuthSession? get currentSession => _session;
  AuthUser? get currentUser => _session?.user;
  String get rememberedUsername => _rememberedUsername;
  bool get rememberMe => _rememberMe;
  String? get errorMessage => _errorMessage;
  String? get noticeMessage => _noticeMessage;
  Duration get lockoutRemaining => _lockoutRemaining;

  bool get isInitializing => _status == AuthStatus.initializing;
  bool get isLoading => _status == AuthStatus.authenticating;
  bool get isLockedOut => _lockoutRemaining > Duration.zero;
  bool get isAuthenticated =>
      _status == AuthStatus.authenticated &&
      _session != null &&
      !_session!.isExpired;

  /// Restores any valid persisted session and loads remembered preferences.
  Future<void> initialize() async {
    _status = AuthStatus.initializing;
    _safeNotify();

    final remembered = await _authService.loadRememberedCredentials();
    final restored = await _authService.restoreSession();

    if (_disposed) return;

    _rememberedUsername = remembered.username;
    _rememberMe = remembered.rememberMe;

    if (restored.session != null && !restored.session!.isExpired) {
      _session = restored.session;
      _status = AuthStatus.authenticated;
      _errorMessage = null;
      _noticeMessage = null;
    } else {
      _session = null;
      _status = AuthStatus.unauthenticated;
      if (restored.expired) {
        _noticeMessage = 'Your session has expired. Please sign in again.';
      }
    }

    _safeNotify();
  }

  /// Signs the user in and updates session state.
  Future<AuthResult> login({
    required String username,
    required String password,
    required bool rememberMe,
  }) async {
    if (_status == AuthStatus.authenticating) {
      return const AuthResult.failure(
        errorCode: AuthErrorCode.validationFailed,
        errorMessage: 'Sign-in is already in progress.',
      );
    }

    _status = AuthStatus.authenticating;
    _errorMessage = null;
    _noticeMessage = null;
    _safeNotify();

    final result = await _authService.signIn(
      username: username,
      password: password,
      rememberMe: rememberMe,
    );

    if (_disposed) return result;

    if (result.isSuccess && result.session != null) {
      _cancelLockoutTimer();
      _lockoutRemaining = Duration.zero;
      _session = result.session;
      _rememberMe = rememberMe;
      _rememberedUsername = rememberMe ? result.session!.user.username : '';
      _errorMessage = null;
      _noticeMessage = null;
      _status = AuthStatus.authenticated;
      _safeNotify();
      return result;
    }

    _session = null;
    _status = AuthStatus.unauthenticated;
    _errorMessage = result.errorMessage ?? 'Unable to sign in. Please try again.';

    if (result.errorCode == AuthErrorCode.accountLocked &&
        result.lockoutDuration != null) {
      _startLockoutCountdown(result.lockoutDuration!);
    }

    _safeNotify();
    return result;
  }

  /// Validates the active session and signs out if it has expired.
  Future<bool> validateSession() async {
    if (_status == AuthStatus.initializing) return false;
    if (_session == null || _session!.isExpired) {
      final wasAuthenticated = _status == AuthStatus.authenticated;
      await _authService.signOut();
      if (_disposed) return false;

      _session = null;
      _status = AuthStatus.unauthenticated;
      if (wasAuthenticated) {
        _noticeMessage = 'Your session has expired. Please sign in again.';
      }
      _safeNotify();
      return false;
    }
    return true;
  }

  /// Extends the active session TTL.
  Future<bool> refreshSession() async {
    final refreshed = await _authService.refreshSession();
    if (_disposed) return false;

    if (refreshed == null) {
      await logout(notice: 'Your session has expired. Please sign in again.');
      return false;
    }

    _session = refreshed;
    _safeNotify();
    return true;
  }

  /// Ends the active session and returns to the unauthenticated state.
  Future<void> logout({String? notice}) async {
    await _authService.signOut();
    final remembered = await _authService.loadRememberedCredentials();
    if (_disposed) return;

    _session = null;
    _errorMessage = null;
    _noticeMessage = notice;
    _rememberedUsername = remembered.username;
    _rememberMe = remembered.rememberMe;
    _status = AuthStatus.unauthenticated;
    _safeNotify();
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      _safeNotify();
    }
  }

  void clearNotice() {
    if (_noticeMessage != null) {
      _noticeMessage = null;
      _safeNotify();
    }
  }

  void _startLockoutCountdown(Duration duration) {
    _cancelLockoutTimer();
    final endTime = DateTime.now().add(duration);
    _lockoutRemaining = duration;

    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_disposed) {
        timer.cancel();
        return;
      }
      final left = endTime.difference(DateTime.now());
      if (left <= Duration.zero) {
        timer.cancel();
        _lockoutTimer = null;
        _lockoutRemaining = Duration.zero;
        _errorMessage = null;
      } else {
        _lockoutRemaining = left;
      }
      _safeNotify();
    });
  }

  void _cancelLockoutTimer() {
    _lockoutTimer?.cancel();
    _lockoutTimer = null;
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelLockoutTimer();
    super.dispose();
  }
}
