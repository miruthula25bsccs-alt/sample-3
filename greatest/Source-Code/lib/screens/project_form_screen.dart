import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../utils/validators.dart';
import '../widgets/summary_ui.dart';

/// Create or edit a [ProjectItem] with full field and date-range validation.
class ProjectFormScreen extends StatefulWidget {
  const ProjectFormScreen({
    super.key,
    required this.projectController,
    this.existingProject,
  });

  final ProjectController projectController;
  final ProjectItem? existingProject;

  bool get isEditing => existingProject != null;

  @override
  State<ProjectFormScreen> createState() => _ProjectFormScreenState();
}

class _ProjectFormScreenState extends State<ProjectFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _locationController;
  late final TextEditingController _budgetController;

  late DateTime _startDate;
  late DateTime _endDate;
  late ProjectStatus _status;
  bool _setAsActive = false;
  bool _autoValidate = false;
  bool _isSaving = false;
  String? _dateError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingProject;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    _nameController = TextEditingController(text: existing?.name ?? '');
    _descriptionController =
        TextEditingController(text: existing?.description ?? '');
    _locationController = TextEditingController(text: existing?.location ?? '');
    _budgetController = TextEditingController(
      text: existing != null
          ? (existing.budget == existing.budget.roundToDouble()
              ? existing.budget.toStringAsFixed(0)
              : existing.budget.toStringAsFixed(2))
          : '',
    );
    _startDate = existing?.startDate ?? today;
    _endDate = existing?.endDate ?? today.add(const Duration(days: 30));
    _status = existing?.status ?? ProjectStatus.planning;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
      helpText: isStart ? 'Select start date' : 'Select end date',
    );
    if (picked == null || !mounted) return;

    setState(() {
      if (isStart) {
        _startDate = DateTime(picked.year, picked.month, picked.day);
      } else {
        _endDate = DateTime(picked.year, picked.month, picked.day);
      }
      _dateError = Validators.dateRange(
        startDate: _startDate,
        endDate: _endDate,
      );
    });
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;
    FocusScope.of(context).unfocus();

    final formValid = _formKey.currentState?.validate() ?? false;
    final dateErr = Validators.dateRange(
      startDate: _startDate,
      endDate: _endDate,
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

    setState(() {
      _isSaving = true;
      _dateError = null;
    });

    ProjectItem? saved;
    if (widget.isEditing) {
      saved = await widget.projectController.updateProject(
        widget.existingProject!.copyWith(
          name: _nameController.text,
          description: _descriptionController.text,
          location: _locationController.text,
          budget: budget,
          startDate: _startDate,
          endDate: _endDate,
          status: _status,
        ),
      );
    } else {
      saved = await widget.projectController.createProject(
        name: _nameController.text,
        description: _descriptionController.text,
        location: _locationController.text,
        budget: budget,
        startDate: _startDate,
        endDate: _endDate,
        status: _status,
        setAsActive: _setAsActive,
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

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Project' : 'New Project'),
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
                    'Project Details',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('project_name_field'),
                    controller: _nameController,
                    enabled: !_isSaving,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: Validators.projectName,
                    decoration: const InputDecoration(
                      labelText: 'Project name',
                      hintText: 'e.g. Rooftop Tank Expansion',
                      prefixIcon: Icon(Icons.folder_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('project_description_field'),
                    controller: _descriptionController,
                    enabled: !_isSaving,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    validator: Validators.projectDescription,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      hintText: 'Describe project scope and goals',
                      alignLabelWithHint: true,
                      prefixIcon: Padding(
                        padding: EdgeInsets.only(bottom: 40),
                        child: Icon(Icons.notes_rounded),
                      ),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('project_location_field'),
                    controller: _locationController,
                    enabled: !_isSaving,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: Validators.projectLocation,
                    decoration: const InputDecoration(
                      labelText: 'Location',
                      hintText: 'e.g. Indiranagar, Bengaluru',
                      prefixIcon: Icon(Icons.location_on_outlined),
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
                    'Budget, Schedule & Status',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('project_budget_field'),
                    controller: _budgetController,
                    enabled: !_isSaving,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    validator: Validators.projectBudget,
                    decoration: InputDecoration(
                      labelText: 'Budget (${currency.code})',
                      hintText: 'e.g. 25000',
                      prefixText: '${currency.symbol} ',
                      prefixIcon:
                          const Icon(Icons.account_balance_wallet_outlined),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _DateTile(
                          key: const ValueKey('project_start_date_button'),
                          label: 'Start date',
                          value: ProjectController.formatDate(_startDate),
                          onTap: _isSaving ? null : () => _pickDate(isStart: true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DateTile(
                          key: const ValueKey('project_end_date_button'),
                          label: 'End date',
                          value: ProjectController.formatDate(_endDate),
                          hasError: _dateError != null,
                          onTap: _isSaving ? null : () => _pickDate(isStart: false),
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
                  DropdownButtonFormField<ProjectStatus>(
                    key: ValueKey('project_status_${_status.name}'),
                    initialValue: _status,
                    decoration: const InputDecoration(
                      labelText: 'Project status',
                      prefixIcon: Icon(Icons.flag_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final status in ProjectStatus.values)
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
                  if (!widget.isEditing) ...[
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Set as active dashboard project'),
                      subtitle: const Text(
                        'Show this project budget on the Dashboard overview',
                      ),
                      value: _setAsActive,
                      onChanged: _isSaving
                          ? null
                          : (value) => setState(() => _setAsActive = value),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                key: const ValueKey('project_save_button'),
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
                          : 'Create project',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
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
