import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../utils/validators.dart';
import '../widgets/summary_ui.dart';

/// Create or edit a contractor quotation with full itemized work scope,
/// labour & material costs, exclusions, taxes, additional fees, warranty,
/// deposit, and validity date.
class QuotationFormScreen extends StatefulWidget {
  const QuotationFormScreen({
    super.key,
    required this.projectController,
    this.existingQuotation,
  });

  final ProjectController projectController;
  final QuotationItem? existingQuotation;

  bool get isEditing => existingQuotation != null;

  @override
  State<QuotationFormScreen> createState() => _QuotationFormScreenState();
}

class _QuotationFormScreenState extends State<QuotationFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _referenceController;
  late final TextEditingController _vendorController;
  late final TextEditingController _contactController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _addressController;
  late final TextEditingController _scopeController;
  late final TextEditingController _labourController;
  late final TextEditingController _materialController;
  late final TextEditingController _taxRateController;
  late final TextEditingController _feesController;
  late final TextEditingController _depositController;
  late final TextEditingController _exclusionsController;
  late final TextEditingController _warrantyController;

  late List<QuotationLineItem> _workItems;
  late List<QuotationAdjustmentItem> _optionalAddOns;
  late List<QuotationAdjustmentItem> _allowances;
  late DateTime _validityDate;
  late QuotationStatus _status;
  bool _autoValidate = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingQuotation;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    _referenceController = TextEditingController(
      text: existing?.reference ??
          widget.projectController.generateQuotationReference(),
    );
    _vendorController = TextEditingController(text: existing?.vendor ?? '');
    _contactController =
        TextEditingController(text: existing?.contactPerson ?? '');
    _phoneController = TextEditingController(text: existing?.phone ?? '');
    _emailController = TextEditingController(text: existing?.email ?? '');
    _addressController = TextEditingController(text: existing?.address ?? '');
    _scopeController = TextEditingController(text: existing?.scope ?? '');
    _labourController = TextEditingController(
      text: _formatInputAmount(existing?.labourCost ?? 0),
    );
    _materialController = TextEditingController(
      text: _formatInputAmount(existing?.materialCost ?? 0),
    );
    _taxRateController = TextEditingController(
      text: _formatInputAmount(existing?.taxRatePercent ?? 0),
    );
    _feesController = TextEditingController(
      text: _formatInputAmount(existing?.additionalFees ?? 0),
    );
    _depositController = TextEditingController(
      text: _formatInputAmount(existing?.depositAmount ?? 0),
    );
    _exclusionsController = TextEditingController(
      text: existing?.exclusions.join('\n') ?? '',
    );
    _warrantyController = TextEditingController(text: existing?.warranty ?? '');

    _workItems = existing != null
        ? List<QuotationLineItem>.from(existing.workScopeItems)
        : <QuotationLineItem>[];
    _optionalAddOns = existing != null
        ? List<QuotationAdjustmentItem>.from(existing.optionalAddOns)
        : <QuotationAdjustmentItem>[];
    _allowances = existing != null
        ? List<QuotationAdjustmentItem>.from(existing.allowances)
        : <QuotationAdjustmentItem>[];
    _validityDate = existing?.validityDate ?? today.add(const Duration(days: 30));
    _status = existing?.status ?? QuotationStatus.pending;

    for (final ctrl in [
      _labourController,
      _materialController,
      _taxRateController,
      _feesController,
      _depositController,
    ]) {
      ctrl.addListener(_refreshTotals);
    }
  }

  String _formatInputAmount(double value) {
    if (value == 0) return '0';
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
  }

  void _refreshTotals() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final ctrl in [
      _referenceController,
      _vendorController,
      _contactController,
      _phoneController,
      _emailController,
      _addressController,
      _scopeController,
      _labourController,
      _materialController,
      _taxRateController,
      _feesController,
      _depositController,
      _exclusionsController,
      _warrantyController,
    ]) {
      ctrl.dispose();
    }
    super.dispose();
  }

  double _parseAmount(TextEditingController ctrl) {
    final clean = ctrl.text.trim().replaceAll(',', '').replaceAll('%', '');
    final parsed = double.tryParse(clean);
    if (parsed == null || !parsed.isFinite || parsed < 0) return 0;
    return parsed;
  }

  double get _scopeItemsTotal =>
      _workItems.fold<double>(0, (sum, item) => sum + item.total);

  double get _labourCost => _parseAmount(_labourController);
  double get _materialCost => _parseAmount(_materialController);
  double get _taxRate => _parseAmount(_taxRateController).clamp(0.0, 100.0);
  double get _additionalFees => _parseAmount(_feesController);
  double get _depositAmount => _parseAmount(_depositController);
  double get _subtotal => _scopeItemsTotal + _labourCost + _materialCost;
  double get _taxAmount => _subtotal * (_taxRate / 100);
  double get _grandTotal => _subtotal + _taxAmount + _additionalFees;
  double get _balanceDue {
    final diff = _grandTotal - _depositAmount;
    return diff < 0 ? 0 : diff;
  }

  Future<void> _pickValidityDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _validityDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
      helpText: 'Select quote validity date',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _validityDate = DateTime(picked.year, picked.month, picked.day);
    });
  }

  Future<void> _showAddLineItemDialog() async {
    final descCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final unitCtrl = TextEditingController(text: 'unit');
    final priceCtrl = TextEditingController();
    final itemFormKey = GlobalKey<FormState>();

    final created = await showDialog<QuotationLineItem>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add work scope item'),
        content: Form(
          key: itemFormKey,
          child: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    key: const ValueKey('quote_item_desc_field'),
                    controller: descCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Enter description' : null,
                    decoration: const InputDecoration(
                      labelText: 'Item description',
                      hintText: 'e.g. Copper pipe fitting',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('quote_item_qty_field'),
                          controller: qtyCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (v) {
                            final parsed = double.tryParse((v ?? '').trim());
                            if (parsed == null || parsed <= 0) {
                              return 'Invalid qty';
                            }
                            return null;
                          },
                          decoration: const InputDecoration(
                            labelText: 'Qty',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('quote_item_unit_field'),
                          controller: unitCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Unit',
                            hintText: 'lot / pcs',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('quote_item_price_field'),
                    controller: priceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (v) {
                      final clean = (v ?? '').trim().replaceAll(',', '');
                      final parsed = double.tryParse(clean);
                      if (parsed == null || parsed < 0) {
                        return 'Enter unit price';
                      }
                      return null;
                    },
                    decoration: InputDecoration(
                      labelText:
                          'Unit price (${widget.projectController.currency.code})',
                      prefixText: '${widget.projectController.currency.symbol} ',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('quote_item_add_confirm_button'),
            onPressed: () {
              if (!(itemFormKey.currentState?.validate() ?? false)) return;
              final qty = double.parse(qtyCtrl.text.trim());
              final price =
                  double.parse(priceCtrl.text.trim().replaceAll(',', ''));
              final unit =
                  unitCtrl.text.trim().isEmpty ? 'unit' : unitCtrl.text.trim();
              Navigator.of(context).pop(
                QuotationLineItem(
                  description: descCtrl.text.trim(),
                  quantity: qty,
                  unit: unit,
                  unitPrice: price,
                ),
              );
            },
            child: const Text('Add item'),
          ),
        ],
      ),
    );

    descCtrl.dispose();
    qtyCtrl.dispose();
    unitCtrl.dispose();
    priceCtrl.dispose();

    if (created != null && mounted) {
      setState(() => _workItems.add(created));
    }
  }

  Future<void> _showAddAdjustmentDialog({required bool isAddOn}) async {
    final labelCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final key = GlobalKey<FormState>();

    final created = await showDialog<QuotationAdjustmentItem>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isAddOn ? 'Add optional add-on' : 'Add allowance'),
        content: Form(
          key: key,
          child: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: labelCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Enter label' : null,
                  decoration: InputDecoration(
                    labelText: isAddOn ? 'Add-on name' : 'Allowance name',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) {
                    final parsed = double.tryParse(
                      (v ?? '').trim().replaceAll(',', ''),
                    );
                    if (parsed == null || parsed < 0) return 'Enter amount';
                    return null;
                  },
                  decoration: InputDecoration(
                    labelText:
                        'Amount (${widget.projectController.currency.code})',
                    prefixText: '${widget.projectController.currency.symbol} ',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!(key.currentState?.validate() ?? false)) return;
              Navigator.of(context).pop(
                QuotationAdjustmentItem(
                  label: labelCtrl.text.trim(),
                  amount: double.parse(
                    amountCtrl.text.trim().replaceAll(',', ''),
                  ),
                  included: !isAddOn,
                ),
              );
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );

    labelCtrl.dispose();
    amountCtrl.dispose();

    if (created != null && mounted) {
      setState(() {
        if (isAddOn) {
          _optionalAddOns.add(created);
        } else {
          _allowances.add(created);
        }
      });
    }
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() => _autoValidate = true);
      return;
    }

    final exclusions = _exclusionsController.text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    setState(() => _isSaving = true);

    QuotationItem? saved;
    if (widget.isEditing) {
      saved = await widget.projectController.updateQuotation(
        widget.existingQuotation!.copyWith(
          reference: _referenceController.text,
          vendor: _vendorController.text,
          contactPerson: _contactController.text,
          phone: _phoneController.text,
          email: _emailController.text,
          address: _addressController.text,
          scope: _scopeController.text,
          workScopeItems: _workItems,
          labourCost: _labourCost,
          materialCost: _materialCost,
          exclusions: exclusions,
          taxRatePercent: _taxRate,
          additionalFees: _additionalFees,
          warranty: _warrantyController.text,
          depositAmount: _depositAmount,
          validityDate: _validityDate,
          status: _status,
          optionalAddOns: _optionalAddOns,
          allowances: _allowances,
        ),
      );
    } else {
      saved = await widget.projectController.createQuotation(
        reference: _referenceController.text,
        vendor: _vendorController.text,
        contactPerson: _contactController.text,
        phone: _phoneController.text,
        email: _emailController.text,
        address: _addressController.text,
        scope: _scopeController.text,
        workScopeItems: _workItems,
        labourCost: _labourCost,
        materialCost: _materialCost,
        exclusions: exclusions,
        taxRatePercent: _taxRate,
        additionalFees: _additionalFees,
        warranty: _warrantyController.text,
        depositAmount: _depositAmount,
        validityDate: _validityDate,
        optionalAddOns: _optionalAddOns,
        allowances: _allowances,
        status: _status,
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
    final formatMoney = widget.projectController.formatMoney;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Quotation' : 'Add Quotation'),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: _autoValidate
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            // Contractor details
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Contractor Details',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('quote_reference_field'),
                    controller: _referenceController,
                    enabled: !_isSaving,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Quotation reference',
                      prefixIcon: Icon(Icons.tag_rounded),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('quote_vendor_field'),
                    controller: _vendorController,
                    enabled: !_isSaving,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: Validators.quotationVendor,
                    decoration: const InputDecoration(
                      labelText: 'Contractor / Company name',
                      hintText: 'e.g. AquaFlow Systems',
                      prefixIcon: Icon(Icons.business_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('quote_contact_field'),
                    controller: _contactController,
                    enabled: !_isSaving,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Contact person',
                      hintText: 'e.g. Suresh Menon',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('quote_phone_field'),
                          controller: _phoneController,
                          enabled: !_isSaving,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          validator: Validators.quotationPhone,
                          decoration: const InputDecoration(
                            labelText: 'Phone',
                            prefixIcon: Icon(Icons.phone_outlined),
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('quote_email_field'),
                          controller: _emailController,
                          enabled: !_isSaving,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          validator: Validators.quotationEmail,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            prefixIcon: Icon(Icons.email_outlined),
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('quote_address_field'),
                    controller: _addressController,
                    enabled: !_isSaving,
                    maxLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Address (optional)',
                      prefixIcon: Icon(Icons.location_on_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Itemized work scope
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Itemized Work Scope',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        key: const ValueKey('quote_add_item_button'),
                        onPressed: _isSaving ? null : _showAddLineItemDialog,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add item'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    key: const ValueKey('quote_scope_field'),
                    controller: _scopeController,
                    enabled: !_isSaving,
                    textCapitalization: TextCapitalization.sentences,
                    validator: Validators.quotationScope,
                    decoration: const InputDecoration(
                      labelText: 'Scope summary',
                      hintText: 'e.g. Rainwater tank & roof filtration install',
                      prefixIcon: Icon(Icons.assignment_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_workItems.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest
                            .withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'No line items added yet. Tap "Add item" to itemize materials or tasks.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    for (var i = 0; i < _workItems.length; i++) ...[
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        title: Text(
                          _workItems[i].description,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${_workItems[i].quantity} ${_workItems[i].unit} × ${formatMoney(_workItems[i].unitPrice)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              formatMoney(_workItems[i].total),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colors.primary,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove item',
                              onPressed: _isSaving
                                  ? null
                                  : () => setState(() => _workItems.removeAt(i)),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: colors.error,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (i < _workItems.length - 1) const Divider(height: 1),
                    ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Cost breakdown
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Costs, Taxes & Deposit',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('quote_labour_field'),
                          controller: _labourController,
                          enabled: !_isSaving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (v) =>
                              Validators.nonNegativeAmount(v, label: 'labour'),
                          decoration: InputDecoration(
                            labelText: 'Labour cost',
                            prefixText: '${currency.symbol} ',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('quote_material_field'),
                          controller: _materialController,
                          enabled: !_isSaving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (v) =>
                              Validators.nonNegativeAmount(v, label: 'material'),
                          decoration: InputDecoration(
                            labelText: 'Material cost',
                            prefixText: '${currency.symbol} ',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('quote_tax_field'),
                          controller: _taxRateController,
                          enabled: !_isSaving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: Validators.taxRate,
                          decoration: const InputDecoration(
                            labelText: 'Taxes (%)',
                            suffixText: '%',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          key: const ValueKey('quote_fees_field'),
                          controller: _feesController,
                          enabled: !_isSaving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (v) =>
                              Validators.nonNegativeAmount(v, label: 'fees'),
                          decoration: InputDecoration(
                            labelText: 'Additional fees',
                            prefixText: '${currency.symbol} ',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('quote_deposit_field'),
                    controller: _depositController,
                    enabled: !_isSaving,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (v) =>
                        Validators.nonNegativeAmount(v, label: 'deposit'),
                    decoration: InputDecoration(
                      labelText: 'Deposit required (${currency.code})',
                      prefixText: '${currency.symbol} ',
                      prefixIcon: const Icon(Icons.savings_outlined),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const Divider(height: 24),
                  _TotalRow(
                    label: 'Scope items',
                    value: formatMoney(_scopeItemsTotal),
                  ),
                  _TotalRow(
                    label: 'Labour + Material',
                    value: formatMoney(_labourCost + _materialCost),
                  ),
                  _TotalRow(
                    label: 'Subtotal',
                    value: formatMoney(_subtotal),
                  ),
                  _TotalRow(
                    label: 'Tax (${_taxRate.toStringAsFixed(_taxRate == _taxRate.roundToDouble() ? 0 : 1)}%)',
                    value: formatMoney(_taxAmount),
                  ),
                  _TotalRow(
                    label: 'Additional fees',
                    value: formatMoney(_additionalFees),
                  ),
                  const Divider(height: 18),
                  _TotalRow(
                    label: 'Grand total',
                    value: formatMoney(_grandTotal),
                    emphasize: true,
                  ),
                  _TotalRow(
                    label: 'Balance after deposit',
                    value: formatMoney(_balanceDue),
                  ),
                  const Divider(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Optional Add-ons',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _isSaving
                            ? null
                            : () => _showAddAdjustmentDialog(isAddOn: true),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Add'),
                      ),
                    ],
                  ),
                  if (_optionalAddOns.isNotEmpty)
                    for (var i = 0; i < _optionalAddOns.length; i++)
                      Row(
                        children: [
                          Checkbox(
                            value: _optionalAddOns[i].included,
                            onChanged: _isSaving
                                ? null
                                : (v) => setState(() {
                                      _optionalAddOns[i] = _optionalAddOns[i]
                                          .copyWith(included: v ?? false);
                                    }),
                          ),
                          Expanded(child: Text(_optionalAddOns[i].label)),
                          Text(formatMoney(_optionalAddOns[i].amount)),
                          IconButton(
                            icon: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: colors.error,
                            ),
                            onPressed: _isSaving
                                ? null
                                : () => setState(
                                      () => _optionalAddOns.removeAt(i),
                                    ),
                          ),
                        ],
                      ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Allowances',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _isSaving
                            ? null
                            : () => _showAddAdjustmentDialog(isAddOn: false),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Add'),
                      ),
                    ],
                  ),
                  if (_allowances.isNotEmpty)
                    for (var i = 0; i < _allowances.length; i++)
                      Row(
                        children: [
                          const SizedBox(width: 12),
                          Expanded(child: Text(_allowances[i].label)),
                          Text(formatMoney(_allowances[i].amount)),
                          IconButton(
                            icon: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: colors.error,
                            ),
                            onPressed: _isSaving
                                ? null
                                : () => setState(() => _allowances.removeAt(i)),
                          ),
                        ],
                      ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Terms, exclusions, warranty, validity date
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Terms & Validity',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('quote_exclusions_field'),
                    controller: _exclusionsController,
                    enabled: !_isSaving,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Exclusions (one per line)',
                      hintText: 'e.g. Municipal permit fees\nRoof repainting',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('quote_warranty_field'),
                    controller: _warrantyController,
                    enabled: !_isSaving,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Warranty terms',
                      hintText: 'e.g. 2 years workmanship & 5 years parts',
                      prefixIcon: Icon(Icons.verified_user_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    key: const ValueKey('quote_validity_date_button'),
                    onTap: _isSaving ? null : _pickValidityDate,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Validity date',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  ProjectController.formatDate(_validityDate),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Text('Change'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<QuotationStatus>(
                    key: ValueKey('quote_status_${_status.name}'),
                    initialValue: _status,
                    decoration: const InputDecoration(
                      labelText: 'Status',
                      prefixIcon: Icon(Icons.flag_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final status in QuotationStatus.values)
                        DropdownMenuItem(
                          value: status,
                          child: Text(status.label),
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
                ],
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                key: const ValueKey('quote_save_button'),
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
                          : 'Create quotation',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: emphasize ? colors.onSurface : colors.onSurfaceVariant,
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: (emphasize
                    ? theme.textTheme.titleMedium
                    : theme.textTheme.bodySmall)
                ?.copyWith(
              color: emphasize ? colors.primary : colors.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
