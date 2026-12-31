import 'package:material_ui/material_ui.dart';

import 'providers/auth_controller.dart';
import 'providers/project_controller.dart';
import 'screens/account_screen.dart';
import 'services/auth_service.dart';
import 'theme/app_theme.dart';
import 'widgets/app_shell.dart';
import 'widgets/auth_guard.dart';

class RainWaterApp extends StatefulWidget {
  const RainWaterApp({
    super.key,
    this.authService,
    this.authController,
    this.projectController,
  });

  final AuthService? authService;
  final AuthController? authController;
  final ProjectController? projectController;

  @override
  State<RainWaterApp> createState() => _RainWaterAppState();
}

class _RainWaterAppState extends State<RainWaterApp>
    with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();

  late final AuthController _authController;
  late final ProjectController _projectController;
  late final bool _ownsAuthController;
  late final bool _ownsProjectController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsAuthController = widget.authController == null;
    _ownsProjectController = widget.projectController == null;
    _authController = widget.authController ??
        AuthController(authService: widget.authService);
    _projectController = widget.projectController ?? ProjectController();
    _authController.initialize();
    _projectController.initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsAuthController) {
      _authController.dispose();
    }
    if (_ownsProjectController) {
      _projectController.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _revalidateSession();
    }
  }

  Future<void> _revalidateSession() async {
    final valid = await _authController.validateSession();
    if (!valid && mounted) {
      _resetToRootShell();
    }
  }

  void _resetToRootShell() {
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  Future<void> _handleLogout() async {
    await _authController.logout(notice: 'You have been signed out.');
    if (!mounted) return;
    _resetToRootShell();
  }

  void _openAccountScreen() {
    _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => AccountScreen(
          authController: _authController,
          onSignedOut: _resetToRootShell,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _projectController,
      builder: (context, _) {
        return MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'RainWater Calculator',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: _projectController.themeMode,
          home: AuthGuard(
            authController: _authController,
            child: AppShell(
              authController: _authController,
              projectController: _projectController,
              onOpenAccount: _openAccountScreen,
              onLogout: _handleLogout,
            ),
          ),
        );
      },
    );
  }
}
