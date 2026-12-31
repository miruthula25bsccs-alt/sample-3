/// High-level authentication state observed by the app shell and route guards.
enum AuthStatus {
  initializing,
  unauthenticated,
  authenticating,
  authenticated,
}

/// Machine-readable failure reasons returned by [AuthService].
enum AuthErrorCode {
  validationFailed,
  invalidCredentials,
  accountLocked,
  sessionExpired,
  storageError,
}

/// Safe public profile for the signed-in user (never stores a password).
class AuthUser {
  const AuthUser({
    required this.username,
    required this.displayName,
    required this.role,
  });

  final String username;
  final String displayName;
  final String role;

  Map<String, dynamic> toJson() => {
        'username': username,
        'displayName': displayName,
        'role': role,
      };

  static AuthUser? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final username = raw['username'];
    final displayName = raw['displayName'];
    final role = raw['role'];
    if (username is! String ||
        username.isEmpty ||
        displayName is! String ||
        displayName.isEmpty ||
        role is! String ||
        role.isEmpty) {
      return null;
    }
    return AuthUser(
      username: username,
      displayName: displayName,
      role: role,
    );
  }
}

/// Active authenticated session metadata.
///
/// Only the SHA-256 hash of the session token is persisted to local storage;
/// the raw bearer token is never written to disk.
class AuthSession {
  const AuthSession({
    required this.user,
    required this.sessionId,
    required this.tokenHash,
    required this.issuedAt,
    required this.expiresAt,
    required this.rememberMe,
  });

  final AuthUser user;
  final String sessionId;
  final String tokenHash;
  final DateTime issuedAt;
  final DateTime expiresAt;
  final bool rememberMe;

  bool get isExpired => !DateTime.now().isBefore(expiresAt);

  Duration get remainingDuration {
    final diff = expiresAt.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Short non-sensitive session identifier safe for display in UI.
  String get maskedId {
    if (sessionId.length <= 8) return '****';
    return '${sessionId.substring(0, 4)}••••${sessionId.substring(sessionId.length - 4)}';
  }

  AuthSession copyWith({
    DateTime? expiresAt,
    bool? rememberMe,
  }) {
    return AuthSession(
      user: user,
      sessionId: sessionId,
      tokenHash: tokenHash,
      issuedAt: issuedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      rememberMe: rememberMe ?? this.rememberMe,
    );
  }

  Map<String, dynamic> toJson() => {
        'user': user.toJson(),
        'sessionId': sessionId,
        'tokenHash': tokenHash,
        'issuedAt': issuedAt.toUtc().toIso8601String(),
        'expiresAt': expiresAt.toUtc().toIso8601String(),
        'rememberMe': rememberMe,
      };

  static AuthSession? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final user = AuthUser.fromJson(raw['user']);
    final sessionId = raw['sessionId'];
    final tokenHash = raw['tokenHash'];
    final issuedAtRaw = raw['issuedAt'];
    final expiresAtRaw = raw['expiresAt'];
    final rememberMe = raw['rememberMe'];

    if (user == null ||
        sessionId is! String ||
        sessionId.isEmpty ||
        tokenHash is! String ||
        tokenHash.isEmpty ||
        issuedAtRaw is! String ||
        expiresAtRaw is! String ||
        rememberMe is! bool) {
      return null;
    }

    final issuedAt = DateTime.tryParse(issuedAtRaw)?.toLocal();
    final expiresAt = DateTime.tryParse(expiresAtRaw)?.toLocal();
    if (issuedAt == null || expiresAt == null) return null;

    return AuthSession(
      user: user,
      sessionId: sessionId,
      tokenHash: tokenHash,
      issuedAt: issuedAt,
      expiresAt: expiresAt,
      rememberMe: rememberMe,
    );
  }
}

/// Persisted Remember Me preference (username only, never a password).
class RememberedCredentials {
  const RememberedCredentials({
    required this.username,
    required this.rememberMe,
  });

  final String username;
  final bool rememberMe;
}

/// Local account record storing only a salted, key-stretched password hash.
class StoredAccount {
  const StoredAccount({
    required this.user,
    required this.passwordRecord,
  });

  final AuthUser user;
  final String passwordRecord;

  Map<String, dynamic> toJson() => {
        'user': user.toJson(),
        'passwordRecord': passwordRecord,
      };

  static StoredAccount? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final user = AuthUser.fromJson(raw['user']);
    final passwordRecord = raw['passwordRecord'];
    if (user == null || passwordRecord is! String || passwordRecord.isEmpty) {
      return null;
    }
    return StoredAccount(user: user, passwordRecord: passwordRecord);
  }
}

/// Result returned by authentication operations.
class AuthResult {
  const AuthResult._({
    required this.isSuccess,
    this.session,
    this.errorCode,
    this.errorMessage,
    this.lockoutDuration,
  });

  const AuthResult.success(AuthSession session)
      : this._(isSuccess: true, session: session);

  const AuthResult.failure({
    required AuthErrorCode errorCode,
    required String errorMessage,
    Duration? lockoutDuration,
  }) : this._(
          isSuccess: false,
          errorCode: errorCode,
          errorMessage: errorMessage,
          lockoutDuration: lockoutDuration,
        );

  final bool isSuccess;
  final AuthSession? session;
  final AuthErrorCode? errorCode;
  final String? errorMessage;
  final Duration? lockoutDuration;

  /// Convenience getter for the authenticated username when [isSuccess] is true.
  String? get username => session?.user.username;
}
