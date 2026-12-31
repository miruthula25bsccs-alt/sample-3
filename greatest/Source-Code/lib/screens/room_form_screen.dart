import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../utils/validators.dart';
import '../widgets/summary_ui.dart';

/// Create or edit a [RoomItem] with full validation and completion tracking.
class RoomFormScreen extends StatefulWidget {
  const RoomFormScreen({
    super.key,
    required this.projectController,
    this.existingRoom,
  });

  final ProjectController projectController;
  final RoomItem? existingRoom;

  bool get isEditing => existingRoom != null;

  @override
  State<RoomFormScreen> createState() => _RoomFormScreenState();
}

class _RoomFormScreenState extends State<RoomFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _budgetController;
  late final TextEditingController _spentController;
  late final TextEditingController _areaController;

  late String _category;
  late RoomStatus _status;
  late double _progress;
  late IconData _icon;
  bool _autoValidate = false;
  bool _isSaving = false;

  static const List<({String label, IconData icon})> _iconOptions = [
    (label: 'Living', icon: Icons.chair_outlined),
    (label: 'Kitchen', icon: Icons.kitchen_outlined),
    (label: 'Bedroom', icon: Icons.bed_outlined),
    (label: 'Water', icon: Icons.water_drop_outlined),
    (label: 'Bath', icon: Icons.bathtub_outlined),
    (label: 'General', icon: Icons.home_outlined),
  ];

  @override
  void initState() {
    super.initState();
    final existing = widget.existingRoom;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _descriptionController =
        TextEditingController(text: existing?.description ?? '');
    _budgetController = TextEditingController(
      text: existing != null
          ? (existing.allocatedBudget == existing.allocatedBudget.roundToDouble()
              ? existing.allocatedBudget.toStringAsFixed(0)
              : existing.allocatedBudget.toStringAsFixed(2))
          : '',
    );
    _spentController = TextEditingController(
      text: existing != null && existing.spentAmount > 0
          ? (existing.spentAmount == existing.spentAmount.roundToDouble()
              ? existing.spentAmount.toStringAsFixed(0)
              : existing.spentAmount.toStringAsFixed(2))
          : '0',
    );
    _areaController = TextEditingController(
      text: existing != null && existing.areaSqFt > 0
          ? '${existing.areaSqFt}'
          : '',
    );

    _category = existing?.category ?? RoomItem.defaultCategories.first;
    _status = existing?.status ?? RoomStatus.planned;
    _progress = existing?.progress ?? 0.0;
    _icon = existing?.icon ?? Icons.home_outlined;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _budgetController.dispose();
    _spentController.dispose();
    _areaController.dispose();
    super.dispose();
  }

  void _onStatusChanged(RoomStatus? next) {
    if (next == null) return;
    setState(() {
      _status = next;
      if (next == RoomStatus.completed) {
        _progress = 1.0;
      } else if (next == RoomStatus.planned && _progress == 1.0) {
        _progress = 0.0;
      } else if (next == RoomStatus.inProgress &&
          (_progress == 0.0 || _progress == 1.0)) {
        _progress = 0.5;
      }
    });
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() => _autoValidate = true);
      return;
    }

    final budget = double.parse(
      _budgetController.text.trim().replaceAll(',', ''),
    );
    final spentRaw = _spentController.text.trim().replaceAll(',', '');
    final spent = spentRaw.isEmpty ? 0.0 : (double.tryParse(spentRaw) ?? 0.0);
    final areaRaw = _areaController.text.trim();
    final area = areaRaw.isEmpty ? 0 : (int.tryParse(areaRaw) ?? 0);

    setState(() => _isSaving = true);

    RoomItem? saved;
    if (widget.isEditing) {
      saved = await widget.projectController.updateRoom(
        widget.existingRoom!.copyWith(
          name: _nameController.text,
          category: _category,
          description: _descriptionController.text,
          allocatedBudget: budget,
          spentAmount: spent,
          areaSqFt: area,
          status: _status,
          progress: _progress,
          icon: _icon,
        ),
      );
    } else {
      saved = await widget.projectController.createRoom(
        name: _nameController.text,
        category: _category,
        description: _descriptionController.text,
        allocatedBudget: budget,
        spentAmount: spent,
        areaSqFt: area,
        status: _status,
        progress: _progress,
        icon: _icon,
      );
    }

    if (!mounted) return;
    setState(() => _isSaving = false);
    Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final currency = widget.projectController.currency;

    final categories = <String>{
      ...RoomItem.defaultCategories,
      _category,
    }.toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Room' : 'Add Room'),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: _autoValidate
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Room Details',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('room_name_field'),
                    controller: _nameController,
                    enabled: !_isSaving,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: Validators.roomName,
                    decoration: const InputDecoration(
                      labelText: 'Room name',
                      hintText: 'e.g. Guest Bedroom',
                      prefixIcon: Icon(Icons.meeting_room_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    key: ValueKey('room_category_$_category'),
                    initialValue: _category,
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      prefixIcon: Icon(Icons.category_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final cat in categories)
                        DropdownMenuItem(value: cat, child: Text(cat)),
                    ],
                    onChanged: _isSaving
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _category = value);
                            }
                          },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('room_description_field'),
                    controller: _descriptionController,
                    enabled: !_isSaving,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    validator: Validators.roomDescription,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      hintText: 'Work scope, finishes, or water fixtures',
                      alignLabelWithHint: true,
                      prefixIcon: Padding(
                        padding: EdgeInsets.only(bottom: 40),
                        child: Icon(Icons.notes_rounded),
                      ),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Room icon',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in _iconOptions)
                        ChoiceChip(
                          avatar: Icon(option.icon, size: 18),
                          label: Text(option.label),
                          selected: _icon == option.icon,
                          onSelected: _isSaving
                              ? null
                              : (_) => setState(() => _icon = option.icon),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Budget & Completion Status',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('room_budget_field'),
                          controller: _budgetController,
                          enabled: !_isSaving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          validator: Validators.roomBudget,
                          decoration: InputDecoration(
                            labelText: 'Budget (${currency.code})',
                            prefixText: '${currency.symbol} ',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('room_spent_field'),
                          controller: _spentController,
                          enabled: !_isSaving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          validator: (value) {
                            final raw = (value ?? '').trim().replaceAll(',', '');
                            if (raw.isEmpty) return null;
                            final parsed = double.tryParse(raw);
                            if (parsed == null || parsed < 0) {
                              return 'Invalid amount';
                            }
                            return null;
                          },
                          decoration: InputDecoration(
                            labelText: 'Spent (${currency.code})',
                            prefixText: '${currency.symbol} ',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('room_area_field'),
                    controller: _areaController,
                    enabled: !_isSaving,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    validator: Validators.roomArea,
                    decoration: const InputDecoration(
                      labelText: 'Area (sq ft, optional)',
                      hintText: 'e.g. 220',
                      prefixIcon: Icon(Icons.square_foot_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<RoomStatus>(
                    key: ValueKey('room_status_${_status.name}'),
                    initialValue: _status,
                    decoration: const InputDecoration(
                      labelText: 'Completion status',
                      prefixIcon: Icon(Icons.flag_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final status in RoomStatus.values)
                        DropdownMenuItem(
                          value: status,
                          child: Text(status.label),
                        ),
                    ],
                    onChanged: _isSaving ? null : _onStatusChanged,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(
                        'Completion progress',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${(_progress * 100).round()}%',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _progress,
                    divisions: 20,
                    label: '${(_progress * 100).round()}%',
                    onChanged: _isSaving || _status == RoomStatus.completed
                        ? null
                        : (value) => setState(() => _progress = value),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                key: const ValueKey('room_save_button'),
                onPressed: _isSaving ? null : _handleSave,
                icon: _isSaving
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: colors.onPrimary,
                        ),
                      )
                    : Icon(
                        widget.isEditing
                            ? Icons.save_outlined
                            : Icons.add_rounded,
                      ),
                label: Text(
                  _isSaving
                      ? 'Saving...'
                      : widget.isEditing
                          ? 'Save changes'
                          : 'Create room',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
