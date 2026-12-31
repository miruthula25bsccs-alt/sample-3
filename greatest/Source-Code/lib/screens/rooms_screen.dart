import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';

class RoomsScreen extends StatefulWidget {
  const RoomsScreen({
    super.key,
    required this.projectController,
    required this.onOpenJobs,
  });

  final ProjectController projectController;
  final VoidCallback onOpenJobs;

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  RoomStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = widget.projectController;
    final allRooms = controller.rooms;
    final rooms = _filter == null
        ? allRooms
        : allRooms.where((r) => r.status == _filter).toList();
    final totalAllocated =
        allRooms.fold<double>(0, (sum, r) => sum + r.allocatedBudget);
    final totalSpent =
        allRooms.fold<double>(0, (sum, r) => sum + r.spentAmount);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: KpiTile(
                label: 'Total rooms',
                value: '${allRooms.length}',
                subtitle:
                    '${allRooms.where((r) => r.status == RoomStatus.completed).length} completed',
                icon: Icons.meeting_room_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KpiTile(
                label: 'Allocated',
                value: controller.formatMoney(totalAllocated),
                subtitle: '${controller.formatMoney(totalSpent)} spent',
                icon: Icons.account_balance_wallet_outlined,
                accentColor: colors.tertiary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: 'All',
                selected: _filter == null,
                onSelected: () => setState(() => _filter = null),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: 'In progress',
                selected: _filter == RoomStatus.inProgress,
                onSelected: () =>
                    setState(() => _filter = RoomStatus.inProgress),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: 'Completed',
                selected: _filter == RoomStatus.completed,
                onSelected: () =>
                    setState(() => _filter = RoomStatus.completed),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: 'Planned',
                selected: _filter == RoomStatus.planned,
                onSelected: () => setState(() => _filter = RoomStatus.planned),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final room in rooms) ...[
          _RoomCard(
            room: room,
            jobCount: controller.jobCountForRoom(room.name),
            formatMoney: controller.formatMoney,
            onTap: widget.onOpenJobs,
          ),
          const SizedBox(height: 12),
        ],
        if (rooms.isEmpty)
          SectionCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No rooms match this status filter.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({
    required this.room,
    required this.jobCount,
    required this.formatMoney,
    required this.onTap,
  });

  final RoomItem room;
  final int jobCount;
  final String Function(double) formatMoney;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (label, bg, fg) = switch (room.status) {
      RoomStatus.completed => (
          'Completed',
          const Color(0xFF15803D).withValues(alpha: 0.14),
          const Color(0xFF15803D),
        ),
      RoomStatus.inProgress => (
          'In progress',
          colors.primaryContainer,
          colors.onPrimaryContainer,
        ),
      RoomStatus.planned => (
          'Planned',
          colors.surfaceContainerHighest,
          colors.onSurfaceVariant,
        ),
    };

    return SectionCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(room.icon, color: colors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      room.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${room.category}  •  ${room.areaSqFt} sq ft  •  $jobCount job${jobCount == 1 ? '' : 's'}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(label: label, backgroundColor: bg, foregroundColor: fg),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                'Progress',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                '${(room.progress * 100).round()}%',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          RoundedProgressBar(value: room.progress, height: 8),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  label: 'Budget',
                  value: formatMoney(room.allocatedBudget),
                ),
              ),
              Expanded(
                child: _MiniStat(
                  label: 'Spent',
                  value: formatMoney(room.spentAmount),
                ),
              ),
              Expanded(
                child: _MiniStat(
                  label: 'Remaining',
                  value: formatMoney(room.remaining),
                  alignEnd: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
    );
  }
}
