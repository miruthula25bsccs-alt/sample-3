import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../utils/validators.dart';
import '../widgets/summary_ui.dart';

/// Create or edit a [JobItem] with room, category, contractor, budget,
/// start date / deadline validation, and the 5-state job workflow.
class JobFormScreen extends StatefulWidget {
  const JobFormScreen({
    super.key,
    required this.projectController,
    this.existingJob,
  });

  final ProjectController projectController;
  final JobItem? existingJob;

  bool get isEditing => existingJob != null;

  @override
  State<JobFormScreen> createState() => _JobFormScreenState();
}

class _JobFormScreenState extends State<JobFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _contractorController;
  late final TextEditingController _budgetController;
  late final TextEditingController _actualCostController;

  late String _roomName;
  late String _category;
  late JobStatus _status;
  late JobPriority _priority;
  late DateTime _startDate;
  late DateTime _deadline;
  bool _autoValidate = false;
  bool _isSaving = false;
  String? _dateError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingJob;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final rooms = widget.projectController.rooms;

    _nameController = TextEditingController(text: existing?.title ?? '');
    _descriptionController =
        TextEditingController(text: existing?.description ?? '');
    _contractorController =
        TextEditingController(text: existing?.assignee ?? '');
    _budgetController = TextEditingController(
      text: existing != null
          ? (existing.estimatedCost == existing.estimatedCost.roundToDouble()
              ? existing.estimatedCost.toStringAsFixed(0)
              : existing.estimatedCost.toStringAsFixed(2))
          : '',
    );
    _actualCostController = TextEditingController(
      text: existing != null && existing.actualCost > 0
          ? (existing.actualCost == existing.actualCost.roundToDouble()
              ? existing.actualCost.toStringAsFixed(0)
              : existing.actualCost.toStringAsFixed(2))
          : '0',
    );

    _roomName = existing?.roomName ??
        (rooms.isNotEmpty ? rooms.first.name : 'General');
    _category = existing?.category ?? JobItem.defaultCategories.first;
    _status = existing?.status ?? JobStatus.planned;
    _priority = existing?.priority ?? JobPriority.medium;
    _startDate = existing?.startDate ?? today;
    _deadline = existing?.deadline ?? today.add(const Duration(days: 7));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _contractorController.dispose();
    _budgetController.dispose();
    _actualCostController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _deadline;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
      helpText: isStart ? 'Select start date' : 'Select deadline',
    );
    if (picked == null || !mounted) return;

    setState(() {
      if (isStart) {
        _startDate = DateTime(picked.year, picked.month, picked.day);
      } else {
        _deadline = DateTime(picked.year, picked.month, picked.day);
      }
      _dateError = Validators.dateRange(
        startDate: _startDate,
        endDate: _deadline,
      );
    });
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;
    FocusScope.of(context).unfocus();

    final formValid = _formKey.currentState?.validate() ?? false;
    final dateErr = Validators.dateRange(
      startDate: _startDate,
      endDate: _deadline,
    );

    if (!formValid || dateErr != null) {
      setState(() {
        _autoValidate = true;
        _dateError = dateErr;
      });
      return;
    }

    final budget = double.parse(
      _budgetController.text.trim().replaceAll(',', ''),
    );
    final actualRaw = _actualCostController.text.trim().replaceAll(',', '');
    final actual =
        actualRaw.isEmpty ? 0.0 : (double.tryParse(actualRaw) ?? 0.0);

    setState(() {
      _isSaving = true;
      _dateError = null;
    });

    JobItem? saved;
    if (widget.isEditing) {
      saved = await widget.projectController.updateJob(
        widget.existingJob!.copyWith(
          title: _nameController.text,
          roomName: _roomName,
          category: _category,
          description: _descriptionController.text,
          assignee: _contractorController.text,
          estimatedCost: budget,
          actualCost: actual,
          startDate: _startDate,
          deadline: _deadline,
          status: _status,
          priority: _priority,
        ),
      );
    } else {
      saved = await widget.projectController.createJob(
        title: _nameController.text,
        roomName: _roomName,
        category: _category,
        description: _descriptionController.text,
        contractor: _contractorController.text,
        budget: budget,
        actualCost: actual,
        startDate: _startDate,
        deadline: _deadline,
        status: _status,
        priority: _priority,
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

    final roomNames = <String>{
      ...widget.projectController.rooms.map((r) => r.name),
      _roomName,
      'General',
    }.toList();

    final categories = <String>{
      ...JobItem.defaultCategories,
      _category,
    }.toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Job' : 'New Job'),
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
                    'Job Details',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('job_name_field'),
                    controller: _nameController,
                    enabled: !_isSaving,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    validator: Validators.jobName,
                    decoration: const InputDecoration(
                      labelText: 'Job name',
                      hintText: 'e.g. Install booster pump',
                      prefixIcon: Icon(Icons.handyman_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    key: ValueKey('job_room_$_roomName'),
                    initialValue: _roomName,
                    decoration: const InputDecoration(
                      labelText: 'Room',
                      prefixIcon: Icon(Icons.meeting_room_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final name in roomNames)
                        DropdownMenuItem(value: name, child: Text(name)),
                    ],
                    onChanged: _isSaving
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _roomName = value);
                            }
                          },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    key: ValueKey('job_category_$_category'),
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
                    key: const ValueKey('job_description_field'),
                    controller: _descriptionController,
                    enabled: !_isSaving,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    validator: Validators.jobDescription,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      hintText: 'Describe scope, materials, or inspection notes',
                      alignLabelWithHint: true,
                      prefixIcon: Padding(
                        padding: EdgeInsets.only(bottom: 40),
                        child: Icon(Icons.notes_rounded),
                      ),
                      border: OutlineInputBorder(),
                    ),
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
                    'Contractor, Budget & Schedule',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('job_contractor_field'),
                    controller: _contractorController,
                    enabled: !_isSaving,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: Validators.jobContractor,
                    decoration: const InputDecoration(
                      labelText: 'Contractor',
                      hintText: 'e.g. Arjun M. or AquaFlow Crew',
                      prefixIcon: Icon(Icons.engineering_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('job_budget_field'),
                          controller: _budgetController,
                          enabled: !_isSaving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          validator: Validators.jobBudget,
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
                          key: const ValueKey('job_actual_cost_field'),
                          controller: _actualCostController,
                          enabled: !_isSaving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.done,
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
                            labelText: 'Actual (${currency.code})',
                            prefixText: '${currency.symbol} ',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _DateButton(
                          key: const ValueKey('job_start_date_button'),
                          label: 'Start date',
                          value: ProjectController.formatDate(_startDate),
                          onTap: _isSaving
                              ? null
                              : () => _pickDate(isStart: true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DateButton(
                          key: const ValueKey('job_deadline_button'),
                          label: 'Deadline',
                          value: ProjectController.formatDate(_deadline),
                          hasError: _dateError != null,
                          onTap: _isSaving
                              ? null
                              : () => _pickDate(isStart: false),
                        ),
                      ),
                    ],
                  ),
                  if (_dateError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _dateError!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  DropdownButtonFormField<JobStatus>(
                    key: ValueKey('job_status_${_status.name}'),
                    initialValue: _status,
                    decoration: const InputDecoration(
                      labelText: 'Status',
                      prefixIcon: Icon(Icons.flag_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final status in JobStatus.values)
                        DropdownMenuItem(
                          value: status,
                          child: Row(
                            children: [
                              Icon(status.icon, size: 18),
                              const SizedBox(width: 8),
                              Text(status.label),
                            ],
                          ),
                        ),
                    ],
                    onChanged: _isSaving
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _status = value);
                            }
                          },
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Priority',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<JobPriority>(
                    segments: const [
                      ButtonSegment(value: JobPriority.low, label: Text('Low')),
                      ButtonSegment(
                        value: JobPriority.medium,
                        label: Text('Medium'),
                      ),
                      ButtonSegment(
                        value: JobPriority.high,
                        label: Text('High'),
                      ),
                    ],
                    selected: {_priority},
                    onSelectionChanged: _isSaving
                        ? null
                        : (selection) =>
                            setState(() => _priority = selection.first),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                key: const ValueKey('job_save_button'),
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
                          : 'Create job',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.hasError = false,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final borderColor = hasError ? colors.error : colors.outlineVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor, width: hasError ? 1.5 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: hasError ? colors.error : colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 15,
                  color: hasError ? colors.error : colors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    value,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
