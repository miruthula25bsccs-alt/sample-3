/// Result of validating the login form at the UI or service layer.
class LoginValidationResult {
  const LoginValidationResult({
    this.usernameError,
    this.passwordError,
  });

  final String? usernameError;
  final String? passwordError;

  bool get isValid => usernameError == null && passwordError == null;

  String? get firstError => usernameError ?? passwordError;
}

/// Input validation helpers for authentication forms and services.
abstract final class Validators {
  static const int minUsernameLength = 3;
  static const int maxUsernameLength = 32;
  static const int minPasswordLength = 6;
  static const int maxPasswordLength = 128;

  static final RegExp _usernamePattern = RegExp(r'^[a-zA-Z0-9._-]+$');

  static String? username(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter your username';
    }
    if (RegExp(r'\s').hasMatch(trimmed)) {
      return 'Username cannot contain spaces';
    }
    if (trimmed.length < minUsernameLength) {
      return 'Username must be at least $minUsernameLength characters';
    }
    if (trimmed.length > maxUsernameLength) {
      return 'Username must be at most $maxUsernameLength characters';
    }
    if (!_usernamePattern.hasMatch(trimmed)) {
      return 'Username can only use letters, numbers, dots, underscores, or hyphens';
    }
    return null;
  }

  static String? password(String? value) {
    final raw = value ?? '';
    if (raw.isEmpty) {
      return 'Please enter your password';
    }
    if (raw.length < minPasswordLength) {
      return 'Password must be at least $minPasswordLength characters';
    }
    if (raw.length > maxPasswordLength) {
      return 'Password must be at most $maxPasswordLength characters';
    }
    return null;
  }

  /// Validates both login fields together (used by both UI and [AuthService]).
  static LoginValidationResult validateLoginForm({
    required String username,
    required String password,
  }) {
    return LoginValidationResult(
      usernameError: Validators.username(username),
      passwordError: Validators.password(password),
    );
  }

  static String? projectName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter a project name';
    }
    if (trimmed.length < 3) {
      return 'Project name must be at least 3 characters';
    }
    if (trimmed.length > 80) {
      return 'Project name must be at most 80 characters';
    }
    return null;
  }

  static String? projectDescription(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter a project description';
    }
    if (trimmed.length > 500) {
      return 'Description must be at most 500 characters';
    }
    return null;
  }

  static String? projectLocation(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter a project location';
    }
    if (trimmed.length < 2) {
      return 'Location must be at least 2 characters';
    }
    if (trimmed.length > 120) {
      return 'Location must be at most 120 characters';
    }
    return null;
  }

  static String? projectBudget(String? value) {
    final sanitized = (value ?? '').trim().replaceAll(',', '');
    if (sanitized.isEmpty) {
      return 'Please enter a project budget';
    }
    final parsed = double.tryParse(sanitized);
    if (parsed == null || !parsed.isFinite) {
      return 'Please enter a valid number';
    }
    if (parsed <= 0) {
      return 'Budget must be greater than zero';
    }
    return null;
  }

  static String? dateRange({
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    if (end.isBefore(start)) {
      return 'End date cannot be before start date';
    }
    return null;
  }

  static String? roomName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter a room name';
    }
    if (trimmed.length < 2) {
      return 'Room name must be at least 2 characters';
    }
    if (trimmed.length > 60) {
      return 'Room name must be at most 60 characters';
    }
    return null;
  }

  static String? roomDescription(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length > 350) {
      return 'Description must be at most 350 characters';
    }
    return null;
  }

  static String? roomBudget(String? value) {
    final sanitized = (value ?? '').trim().replaceAll(',', '');
    if (sanitized.isEmpty) {
      return 'Please enter a room budget';
    }
    final parsed = double.tryParse(sanitized);
    if (parsed == null || !parsed.isFinite) {
      return 'Please enter a valid number';
    }
    if (parsed <= 0) {
      return 'Budget must be greater than zero';
    }
    return null;
  }

  static String? roomArea(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return null;
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 0) {
      return 'Enter a valid area in sq ft';
    }
    return null;
  }

  static String? jobName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter a job name';
    }
    if (trimmed.length < 3) {
      return 'Job name must be at least 3 characters';
    }
    if (trimmed.length > 80) {
      return 'Job name must be at most 80 characters';
    }
    return null;
  }

  static String? jobDescription(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length > 400) {
      return 'Description must be at most 400 characters';
    }
    return null;
  }

  static String? jobContractor(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter a contractor name';
    }
    if (trimmed.length < 2) {
      return 'Contractor name must be at least 2 characters';
    }
    if (trimmed.length > 60) {
      return 'Contractor name must be at most 60 characters';
    }
    return null;
  }

  static String? jobBudget(String? value) {
    final sanitized = (value ?? '').trim().replaceAll(',', '');
    if (sanitized.isEmpty) {
      return 'Please enter a job budget';
    }
    final parsed = double.tryParse(sanitized);
    if (parsed == null || !parsed.isFinite) {
      return 'Please enter a valid number';
    }
    if (parsed <= 0) {
      return 'Budget must be greater than zero';
    }
    return null;
  }

  static String? quotationVendor(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter the contractor name';
    }
    if (trimmed.length < 2) {
      return 'Contractor name must be at least 2 characters';
    }
    if (trimmed.length > 80) {
      return 'Contractor name must be at most 80 characters';
    }
    return null;
  }

  static String? quotationScope(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Please enter the quotation work scope';
    }
    if (trimmed.length < 3) {
      return 'Scope must be at least 3 characters';
    }
    if (trimmed.length > 200) {
      return 'Scope must be at most 200 characters';
    }
    return null;
  }

  static String? quotationEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed)) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  static String? quotationPhone(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    if (trimmed.length < 7 || !RegExp(r'^[0-9+\-\s()]+$').hasMatch(trimmed)) {
      return 'Please enter a valid phone number';
    }
    return null;
  }

  static String? nonNegativeAmount(String? value, {String label = 'amount'}) {
    final sanitized = (value ?? '').trim().replaceAll(',', '');
    if (sanitized.isEmpty) return null;
    final parsed = double.tryParse(sanitized);
    if (parsed == null || !parsed.isFinite) {
      return 'Enter a valid $label';
    }
    if (parsed < 0) {
      return 'Cannot be negative';
    }
    return null;
  }

  static String? taxRate(String? value) {
    final sanitized = (value ?? '').trim().replaceAll('%', '');
    if (sanitized.isEmpty) return null;
    final parsed = double.tryParse(sanitized);
    if (parsed == null || !parsed.isFinite) {
      return 'Enter a valid tax %';
    }
    if (parsed < 0 || parsed > 100) {
      return 'Must be 0–100%';
    }
    return null;
  }
}
