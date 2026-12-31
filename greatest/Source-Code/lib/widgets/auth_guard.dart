import 'package:material_ui/material_ui.dart';

import '../providers/auth_controller.dart';
import '../screens/login_screen.dart';

/// Protects any screen or widget subtree behind active authentication.
///
/// Displays a branded loading state while restoring session state, blocks
/// access and renders [LoginScreen] when unauthenticated or expired, and only
/// mounts [child] when [authController.isAuthenticated] is true.
class AuthGuard extends StatelessWidget {
  const AuthGuard({
    super.key,
    required this.authController,
    required this.child,
    this.unauthenticatedBuilder,
  });

  final AuthController authController;
  final Widget child;
  final WidgetBuilder? unauthenticatedBuilder;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: authController,
      builder: (context, _) {
        if (authController.isInitializing) {
          return const _AuthInitializingScreen(
            key: ValueKey('auth_initializing_screen'),
          );
        }

        final isAllowed = authController.isAuthenticated;

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          child: isAllowed
              ? KeyedSubtree(
                  key: const ValueKey('auth_protected_content'),
                  child: child,
                )
              : (unauthenticatedBuilder?.call(context) ??
                  LoginScreen(
                    key: const ValueKey('login_screen'),
                    authController: authController,
                  )),
        );
      },
    );
  }
}

class _AuthInitializingScreen extends StatelessWidget {
  const _AuthInitializingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
              ),
              child: const Icon(
                Icons.water_drop_rounded,
                color: Colors.white,
                size: 36,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'RainWater',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Checking session...',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
