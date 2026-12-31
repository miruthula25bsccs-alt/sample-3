import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';
import 'room_form_screen.dart';

/// Displays complete room details with quick status toggle, edit, and delete.
class RoomDetailScreen extends StatelessWidget {
  const RoomDetailScreen({
    super.key,
    required this.projectController,
    required this.roomId,
    required this.onOpenJobs,
  });

  final ProjectController projectController;
  final String roomId;
  final VoidCallback onOpenJobs;

  Future<void> _editRoom(BuildContext context, RoomItem room) async {
    final updated = await Navigator.of(context).push<RoomItem>(
      MaterialPageRoute<RoomItem>(
        builder: (_) => RoomFormScreen(
          projectController: projectController,
          existingRoom: room,
        ),
      ),
    );
    if (updated != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Updated "${updated.name}".'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDelete(BuildContext context, RoomItem room) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete room?'),
        content: Text(
          'Are you sure you want to delete "${room.name}"? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('room_confirm_delete_button'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    await projectController.deleteRoom(room.id);
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Deleted "${room.name}".'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: projectController,
      builder: (context, _) {
        final room = projectController.getRoomById(roomId);
        if (room == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Room Details')),
            body: const Center(
              child: Text('This room is no longer available.'),
            ),
          );
        }

        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final jobCount = projectController.jobCountForRoom(room.name);
        final isCompleted = room.status == RoomStatus.completed;
        final (bg, fg) = switch (room.status) {
          RoomStatus.completed => (
              const Color(0xFF15803D).withValues(alpha: 0.14),
              const Color(0xFF15803D),
            ),
          RoomStatus.inProgress => (
              colors.primaryContainer,
              colors.onPrimaryContainer,
            ),
          RoomStatus.planned => (
              colors.surfaceContainerHighest,
              colors.onSurfaceVariant,
            ),
        };

        return Scaffold(
          appBar: AppBar(
            title: const Text('Room Details'),
            actions: [
              IconButton(
                key: const ValueKey('room_detail_edit_button'),
                tooltip: 'Edit room',
                onPressed: () => _editRoom(context, room),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                key: const ValueKey('room_detail_delete_button'),
                tooltip: 'Delete room',
                onPressed: () => _confirmDelete(context, room),
                icon: Icon(Icons.delete_outline_rounded, color: colors.error),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            children: [
              SectionCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(room.icon, color: colors.primary, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              StatusPill(
                                label: room.status.label,
                                backgroundColor: bg,
                                foregroundColor: fg,
                              ),
                              StatusPill(
                                label: room.category,
                                backgroundColor: colors.surfaceContainerHighest,
                                foregroundColor: colors.onSurfaceVariant,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            room.name,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (room.areaSqFt > 0) ...[
                            const SizedBox(height: 4),
                            Text(
                              '${room.areaSqFt} sq ft',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Description',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      room.description.isEmpty
                          ? 'No description added yet.'
                          : room.description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: KpiTile(
                      label: 'Budget',
                      value: projectController.formatMoney(room.allocatedBudget),
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: KpiTile(
                      label: 'Remaining',
                      value: projectController.formatMoney(room.remaining),
                      subtitle:
                          '${projectController.formatMoney(room.spentAmount)} spent',
                      icon: Icons.savings_outlined,
                      accentColor: room.remaining >= 0
                          ? const Color(0xFF15803D)
                          : colors.error,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Completion progress',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${(room.progress * 100).round()}%',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    RoundedProgressBar(
                      value: room.progress,
                      height: 10,
                      color: isCompleted
                          ? const Color(0xFF15803D)
                          : colors.primary,
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.handyman_outlined),
                      title: Text('$jobCount linked job${jobCount == 1 ? '' : 's'}'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenJobs();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () => projectController.setRoomStatus(
                    room.id,
                    isCompleted ? RoomStatus.inProgress : RoomStatus.completed,
                  ),
                  icon: Icon(
                    isCompleted
                        ? Icons.replay_rounded
                        : Icons.check_circle_outline_rounded,
                  ),
                  label: Text(
                    isCompleted ? 'Mark in progress' : 'Mark completed',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: () => _editRoom(context, room),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit room'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () => _confirmDelete(context, room),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.error,
                    side: BorderSide(color: colors.error.withValues(alpha: 0.5)),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Delete room'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
