import 'package:material_ui/material_ui.dart';

import '../providers/auth_controller.dart';
import '../utils/credential_hasher.dart';
import '../widgets/auth_guard.dart';

/// Protected account and session overview screen.
class AccountScreen extends StatelessWidget {
  const AccountScreen({
    super.key,
    required this.authController,
    required this.onSignedOut,
  });

  final AuthController authController;
  final VoidCallback onSignedOut;

  @override
  Widget build(BuildContext context) {
    return AuthGuard(
      authController: authController,
      child: _AccountContent(
        authController: authController,
        onSignedOut: onSignedOut,
      ),
    );
  }
}

class _AccountContent extends StatefulWidget {
  const _AccountContent({
    required this.authController,
    required this.onSignedOut,
  });

  final AuthController authController;
  final VoidCallback onSignedOut;

  @override
  State<_AccountContent> createState() => _AccountContentState();
}

class _AccountContentState extends State<_AccountContent> {
  bool _isRefreshing = false;

  String _formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.year}-$month-$day $hour:$minute';
  }

  String _formatRemaining(Duration duration) {
    if (duration <= Duration.zero) return 'Expired';
    if (duration.inDays >= 1) {
      final hours = duration.inHours % 24;
      return '${duration.inDays}d ${hours}h';
    }
    if (duration.inHours >= 1) {
      final mins = duration.inMinutes % 60;
      return '${duration.inHours}h ${mins}m';
    }
    if (duration.inMinutes >= 1) {
      return '${duration.inMinutes}m';
    }
    return '${duration.inSeconds}s';
  }

  Future<void> _handleRefresh() async {
    setState(() => _isRefreshing = true);
    final ok = await widget.authController.refreshSession();
    if (!mounted) return;
    setState(() => _isRefreshing = false);

    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Session refreshed successfully.'
              : 'Your session has expired. Please sign in again.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmAndLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: Text(
          widget.authController.rememberMe
              ? 'Your active session will end. Your username will stay filled in for next time.'
              : 'Your active session will end and you will need to sign in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('account_confirm_logout_button'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await widget.authController.logout(notice: 'You have been signed out.');
    if (!mounted) return;
    widget.onSignedOut();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final session = widget.authController.currentSession;
    final user = widget.authController.currentUser;

    if (session == null || user == null) {
      return const SizedBox.shrink();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account & Session'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.onPrimaryContainer,
                  child: Text(
                    user.displayName.substring(0, 1).toUpperCase(),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.displayName,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '@${user.username}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          user.role,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      color: colors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Active session',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _DetailRow(
                  label: 'Session ID',
                  value: session.maskedId,
                ),
                _DetailRow(
                  label: 'Signed in',
                  value: _formatDateTime(session.issuedAt),
                ),
                _DetailRow(
                  label: 'Expires',
                  value: _formatDateTime(session.expiresAt),
                ),
                _DetailRow(
                  label: 'Time remaining',
                  value: _formatRemaining(session.remainingDuration),
                ),
                _DetailRow(
                  label: 'Remember me',
                  value: session.rememberMe
                      ? 'Enabled (7-day session)'
                      : 'Disabled (memory only)',
                ),
                const Divider(height: 24),
                _DetailRow(
                  label: 'Password hash',
                  value: 'Salted SHA-256 (${CredentialHasher.defaultIterations} rounds)',
                ),
                const _DetailRow(
                  label: 'Auth mode',
                  value: 'Local offline verification',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              key: const ValueKey('account_refresh_session_button'),
              onPressed: _isRefreshing ? null : _handleRefresh,
              icon: _isRefreshing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded),
              label: Text(
                _isRefreshing ? 'Refreshing...' : 'Refresh session',
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              key: const ValueKey('account_logout_button'),
              onPressed: _confirmAndLogout,
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Sign out'),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
