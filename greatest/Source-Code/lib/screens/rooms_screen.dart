import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../utils/csv_exporter.dart';
import '../widgets/summary_ui.dart';
import 'room_detail_screen.dart';
import 'room_form_screen.dart';

enum _RoomSort {
  nameAsc(label: 'Name (A–Z)'),
  budgetDesc(label: 'Budget (High–Low)'),
  progressDesc(label: 'Progress (High–Low)'),
  remainingDesc(label: 'Remaining (High–Low)');

  const _RoomSort({required this.label});
  final String label;
}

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
  final _searchController = TextEditingController();
  String _searchQuery = '';
  RoomStatus? _filter;
  String? _categoryFilter;
  _RoomSort _sort = _RoomSort.nameAsc;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreateForm() async {
    final created = await Navigator.of(context).push<RoomItem>(
      MaterialPageRoute<RoomItem>(
        builder: (_) => RoomFormScreen(
          projectController: widget.projectController,
        ),
      ),
    );
    if (created != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Created "${created.name}".'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openEditForm(RoomItem room) async {
    final updated = await Navigator.of(context).push<RoomItem>(
      MaterialPageRoute<RoomItem>(
        builder: (_) => RoomFormScreen(
          projectController: widget.projectController,
          existingRoom: room,
        ),
      ),
    );
    if (updated != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Updated "${updated.name}".'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openDetails(RoomItem room) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RoomDetailScreen(
          projectController: widget.projectController,
          roomId: room.id,
          onOpenJobs: widget.onOpenJobs,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(RoomItem room) async {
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

    if (confirmed != true || !mounted) return;
    await widget.projectController.deleteRoom(room.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Deleted "${room.name}".'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = widget.projectController;
    final allRooms = controller.rooms;
    final query = _searchQuery.trim().toLowerCase();

    final rooms = allRooms.where((r) {
      if (_filter != null && r.status != _filter) return false;
      if (_categoryFilter != null && r.category != _categoryFilter) return false;
      if (query.isEmpty) return true;
      return r.name.toLowerCase().contains(query) ||
          r.category.toLowerCase().contains(query) ||
          r.description.toLowerCase().contains(query);
    }).toList();

    switch (_sort) {
      case _RoomSort.nameAsc:
        rooms.sort((a, b) => a.name.compareTo(b.name));
      case _RoomSort.budgetDesc:
        rooms.sort((a, b) => b.allocatedBudget.compareTo(a.allocatedBudget));
      case _RoomSort.progressDesc:
        rooms.sort((a, b) => b.progress.compareTo(a.progress));
      case _RoomSort.remainingDesc:
        rooms.sort((a, b) => b.remaining.compareTo(a.remaining));
    }

    final categories = allRooms.map((r) => r.category).toSet().toList()..sort();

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
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('rooms_search_field'),
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Search rooms, category, or scope',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                  isDense: true,
                  filled: true,
                  fillColor:
                      colors.surfaceContainerHighest.withValues(alpha: 0.45),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.outlineVariant),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.outlineVariant),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 46,
              child: FilledButton.icon(
                key: const ValueKey('rooms_create_button'),
                onPressed: _openCreateForm,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('New'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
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
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PopupMenuButton<String?>(
              onSelected: (value) => setState(() => _categoryFilter = value),
              itemBuilder: (context) => [
                const PopupMenuItem(value: null, child: Text('All categories')),
                for (final cat in categories)
                  PopupMenuItem(value: cat, child: Text(cat)),
              ],
              child: Chip(
                avatar: const Icon(Icons.category_outlined, size: 16),
                label: Text(_categoryFilter ?? 'Category'),
              ),
            ),
            PopupMenuButton<_RoomSort>(
              key: const ValueKey('rooms_sort_button'),
              onSelected: (value) => setState(() => _sort = value),
              itemBuilder: (context) => [
                for (final s in _RoomSort.values)
                  PopupMenuItem(value: s, child: Text(s.label)),
              ],
              child: Chip(
                avatar: const Icon(Icons.sort_rounded, size: 16),
                label: Text(_sort.label),
              ),
            ),
            ActionChip(
              key: const ValueKey('rooms_export_csv_button'),
              avatar: const Icon(Icons.download_outlined, size: 16),
              label: const Text('Export CSV'),
              onPressed: () => CsvExporter.showExportDialog(
                context,
                title: 'Export Rooms CSV',
                filename: 'rooms.csv',
                csvContent: CsvExporter.exportRooms(rooms),
                recordCount: rooms.length,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        for (final room in rooms) ...[
          _RoomCard(
            room: room,
            jobCount: controller.jobCountForRoom(room.name),
            formatMoney: controller.formatMoney,
            onTap: () => _openDetails(room),
            onEdit: () => _openEditForm(room),
            onToggleComplete: () => controller.setRoomStatus(
              room.id,
              room.status == RoomStatus.completed
                  ? RoomStatus.inProgress
                  : RoomStatus.completed,
            ),
            onDelete: () => _confirmDelete(room),
          ),
          const SizedBox(height: 12),
        ],
        if (rooms.isEmpty)
          SectionCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Column(
                children: [
                  Icon(
                    Icons.meeting_room_outlined,
                    size: 40,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    allRooms.isEmpty
                        ? 'No rooms added yet'
                        : 'No rooms match your search or filter',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    allRooms.isEmpty
                        ? 'Add your first room to track its budget and progress.'
                        : 'Try clearing the search query or switching status filter.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _openCreateForm,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add room'),
                  ),
                ],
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
    required this.onEdit,
    required this.onToggleComplete,
    required this.onDelete,
  });

  final RoomItem room;
  final int jobCount;
  final String Function(double) formatMoney;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onToggleComplete;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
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
                      room.areaSqFt > 0
                          ? '${room.category}  •  ${room.areaSqFt} sq ft  •  $jobCount job${jobCount == 1 ? '' : 's'}'
                          : '${room.category}  •  $jobCount job${jobCount == 1 ? '' : 's'}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: room.status.label,
                backgroundColor: bg,
                foregroundColor: fg,
              ),
              PopupMenuButton<String>(
                tooltip: 'Room actions',
                onSelected: (value) {
                  switch (value) {
                    case 'view':
                      onTap();
                    case 'edit':
                      onEdit();
                    case 'toggle':
                      onToggleComplete();
                    case 'delete':
                      onDelete();
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'view',
                    child: Text('View details'),
                  ),
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Edit'),
                  ),
                  PopupMenuItem(
                    value: 'toggle',
                    child: Text(
                      isCompleted ? 'Mark in progress' : 'Mark completed',
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Delete',
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (room.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              room.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 12),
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
                  color: isCompleted ? const Color(0xFF15803D) : colors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          RoundedProgressBar(
            value: room.progress,
            height: 8,
            color: isCompleted ? const Color(0xFF15803D) : colors.primary,
          ),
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
