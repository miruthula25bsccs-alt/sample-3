import 'package:material_ui/material_ui.dart';

import '../providers/auth_controller.dart';
import '../services/auth_service.dart';
import '../utils/validators.dart';

/// Professional Material 3 login screen matching the RainWater brand theme.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.authController,
  });

  final AuthController authController;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _autoValidate = false;
  bool _hasUsernameText = false;

  @override
  void initState() {
    super.initState();
    _rememberMe = widget.authController.rememberMe;
    final savedUsername = widget.authController.rememberedUsername;
    if (savedUsername.isNotEmpty) {
      _usernameController.text = savedUsername;
      _usernameController.selection = TextSelection.collapsed(
        offset: savedUsername.length,
      );
      _hasUsernameText = true;
    }
    _usernameController.addListener(_handleUsernameChanged);
  }

  @override
  void dispose() {
    _usernameController.removeListener(_handleUsernameChanged);
    _usernameController.dispose();
    _passwordController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _handleUsernameChanged() {
    final hasText = _usernameController.text.isNotEmpty;
    if (hasText != _hasUsernameText) {
      setState(() => _hasUsernameText = hasText);
    }
  }

  void _clearFeedback(String _) {
    if (!widget.authController.isLockedOut) {
      widget.authController.clearError();
    }
    widget.authController.clearNotice();
  }

  void _toggleRememberMe([bool? value]) {
    if (widget.authController.isLoading) return;
    setState(() => _rememberMe = value ?? !_rememberMe);
  }

  void _togglePasswordVisibility() {
    setState(() => _obscurePassword = !_obscurePassword);
  }

  Future<void> _handleLogin() async {
    if (widget.authController.isLoading || widget.authController.isLockedOut) {
      return;
    }

    FocusScope.of(context).unfocus();

    final form = _formKey.currentState;
    if (form == null) return;

    if (!form.validate()) {
      setState(() => _autoValidate = true);
      widget.authController.clearError();
      return;
    }

    await widget.authController.login(
      username: _usernameController.text,
      password: _passwordController.text,
      rememberMe: _rememberMe,
    );
  }

  InputDecoration _buildInputDecoration({
    required ColorScheme colors,
    required String labelText,
    required String hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    final borderRadius = BorderRadius.circular(14);
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixIcon: Icon(prefixIcon),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.42),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: colors.primary, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: colors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: colors.error, width: 1.8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: widget.authController,
      builder: (context, _) {
        final controller = widget.authController;
        final isBusy = controller.isLoading;
        final isLockedOut = controller.isLockedOut;
        final lockSeconds = controller.lockoutRemaining.inSeconds.clamp(1, 3600);
        final errorMessage = isLockedOut
            ? 'Too many failed attempts. Please wait ${lockSeconds}s before trying again.'
            : controller.errorMessage;
        final noticeMessage = errorMessage == null ? controller.noticeMessage : null;

        return Scaffold(
          body: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colors.primary.withValues(alpha: isDark ? 0.16 : 0.10),
                  theme.scaffoldBackgroundColor,
                  theme.scaffoldBackgroundColor,
                ],
                stops: const [0.0, 0.36, 1.0],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildBrandHeader(theme, colors),
                        const SizedBox(height: 28),
                        _buildLoginCard(
                          theme: theme,
                          colors: colors,
                          isDark: isDark,
                          isBusy: isBusy,
                          isLockedOut: isLockedOut,
                          lockSeconds: lockSeconds,
                          errorMessage: errorMessage,
                          noticeMessage: noticeMessage,
                        ),
                        const SizedBox(height: 16),
                        _buildDemoCredentialsCard(theme, colors),
                        const SizedBox(height: 20),
                        Text(
                          'Offline-first  •  Salted SHA-256 local auth',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBrandHeader(ThemeData theme, ColorScheme colors) {
    return Column(
      children: [
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [colors.primary, colors.tertiary],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: colors.primary.withValues(alpha: 0.28),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Icon(
            Icons.water_drop_rounded,
            color: Colors.white,
            size: 36,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'RainWater',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Collection planner',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildLoginCard({
    required ThemeData theme,
    required ColorScheme colors,
    required bool isDark,
    required bool isBusy,
    required bool isLockedOut,
    required int lockSeconds,
    required String? errorMessage,
    required String? noticeMessage,
  }) {
    final fieldsDisabled = isBusy || isLockedOut;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceContainerLow : colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: isDark ? 0.45 : 0.65),
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
      ),
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          autovalidateMode: _autoValidate
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Welcome back',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Sign in to continue to your dashboard',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: errorMessage != null
                    ? Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: _buildErrorBanner(
                          theme,
                          colors,
                          errorMessage,
                          dismissible: !isLockedOut,
                        ),
                      )
                    : noticeMessage != null
                        ? Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: _buildNoticeBanner(
                              theme,
                              colors,
                              noticeMessage,
                            ),
                          )
                        : const SizedBox.shrink(),
              ),
              const SizedBox(height: 22),
              TextFormField(
                key: const ValueKey('login_username_field'),
                controller: _usernameController,
                focusNode: _usernameFocus,
                enabled: !fieldsDisabled,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                validator: Validators.username,
                onChanged: _clearFeedback,
                onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                decoration: _buildInputDecoration(
                  colors: colors,
                  labelText: 'Username',
                  hintText: 'Enter your username',
                  prefixIcon: Icons.person_outline_rounded,
                  suffixIcon: (_hasUsernameText && !fieldsDisabled)
                      ? IconButton(
                          tooltip: 'Clear username',
                          onPressed: () {
                            _usernameController.clear();
                            _clearFeedback('');
                          },
                          icon: const Icon(Icons.close_rounded, size: 20),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('login_password_field'),
                controller: _passwordController,
                focusNode: _passwordFocus,
                enabled: !fieldsDisabled,
                obscureText: _obscurePassword,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                validator: Validators.password,
                onChanged: _clearFeedback,
                onFieldSubmitted: (_) => _handleLogin(),
                decoration: _buildInputDecoration(
                  colors: colors,
                  labelText: 'Password',
                  hintText: 'Enter your password',
                  prefixIcon: Icons.lock_outline_rounded,
                  suffixIcon: IconButton(
                    key: const ValueKey('login_password_visibility_toggle'),
                    tooltip:
                        _obscurePassword ? 'Show password' : 'Hide password',
                    onPressed: fieldsDisabled ? null : _togglePasswordVisibility,
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _buildRememberMeRow(theme, colors, disabled: fieldsDisabled),
              const SizedBox(height: 20),
              SizedBox(
                height: 52,
                child: FilledButton(
                  key: const ValueKey('login_submit_button'),
                  onPressed: fieldsDisabled ? null : _handleLogin,
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    disabledBackgroundColor: isLockedOut
                        ? colors.errorContainer
                        : colors.primary.withValues(alpha: 0.78),
                    disabledForegroundColor:
                        isLockedOut ? colors.onErrorContainer : colors.onPrimary,
                    textStyle: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: isBusy
                        ? Row(
                            key: const ValueKey('login_loading_content'),
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    colors.onPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Text('Signing in...'),
                            ],
                          )
                        : isLockedOut
                            ? Row(
                                key: const ValueKey('login_locked_content'),
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.lock_clock_outlined, size: 20),
                                  const SizedBox(width: 8),
                                  Text('Try again in ${lockSeconds}s'),
                                ],
                              )
                            : const Row(
                                key: ValueKey('login_idle_content'),
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.login_rounded, size: 20),
                                  SizedBox(width: 8),
                                  Text('Sign in'),
                                ],
                              ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(
    ThemeData theme,
    ColorScheme colors,
    String message, {
    required bool dismissible,
  }) {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('login_error_banner'),
        padding: EdgeInsets.fromLTRB(12, 10, dismissible ? 4 : 12, 10),
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.error.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: colors.onErrorContainer,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onErrorContainer,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (dismissible)
              IconButton(
                tooltip: 'Dismiss error',
                visualDensity: VisualDensity.compact,
                onPressed: widget.authController.clearError,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: colors.onErrorContainer,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoticeBanner(
    ThemeData theme,
    ColorScheme colors,
    String message,
  ) {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('login_notice_banner'),
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        decoration: BoxDecoration(
          color: colors.primaryContainer.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(
              Icons.info_outline_rounded,
              color: colors.onPrimaryContainer,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onPrimaryContainer,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Dismiss notice',
              visualDensity: VisualDensity.compact,
              onPressed: widget.authController.clearNotice,
              icon: Icon(
                Icons.close_rounded,
                size: 18,
                color: colors.onPrimaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRememberMeRow(
    ThemeData theme,
    ColorScheme colors, {
    required bool disabled,
  }) {
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: disabled ? null : _toggleRememberMe,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 36,
                height: 36,
                child: Checkbox(
                  key: const ValueKey('login_remember_me_checkbox'),
                  value: _rememberMe,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: disabled ? null : _toggleRememberMe,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                'Remember me',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: disabled
                      ? colors.onSurface.withValues(alpha: 0.5)
                      : colors.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDemoCredentialsCard(ThemeData theme, ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: colors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
                children: [
                  const TextSpan(
                    text: 'Demo account: ',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(
                    text: AuthService.demoUsername,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  const TextSpan(text: '  /  '),
                  TextSpan(
                    text: AuthService.demoPassword,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
