import 'package:material_ui/material_ui.dart';

/// Top-level sections exposed through the dashboard navigation shell.
enum AppSection {
  dashboard(
    label: 'Dashboard',
    title: 'RainWater',
    subtitle: 'Budget, expenses & progress',
    icon: Icons.dashboard_outlined,
    selectedIcon: Icons.dashboard_rounded,
  ),
  projects(
    label: 'Projects',
    title: 'Projects',
    subtitle: 'Create, view, edit & delete',
    icon: Icons.folder_outlined,
    selectedIcon: Icons.folder_rounded,
  ),
  rooms(
    label: 'Rooms',
    title: 'Rooms',
    subtitle: 'Spaces & allocated budgets',
    icon: Icons.meeting_room_outlined,
    selectedIcon: Icons.meeting_room_rounded,
  ),
  jobs(
    label: 'Jobs',
    title: 'Jobs',
    subtitle: 'Tasks, priorities & assignees',
    icon: Icons.handyman_outlined,
    selectedIcon: Icons.handyman_rounded,
  ),
  timeline(
    label: 'Timeline',
    title: 'Timeline',
    subtitle: 'Phases & project milestones',
    icon: Icons.timeline_outlined,
    selectedIcon: Icons.timeline_rounded,
  ),
  quotation(
    label: 'Quotation',
    title: 'Quotation',
    subtitle: 'Vendor quotes & approvals',
    icon: Icons.request_quote_outlined,
    selectedIcon: Icons.request_quote_rounded,
  ),
  payments(
    label: 'Payments',
    title: 'Payments',
    subtitle: 'Expenses & payment ledger',
    icon: Icons.payments_outlined,
    selectedIcon: Icons.payments_rounded,
  ),
  shopping(
    label: 'Shopping',
    title: 'Shopping',
    subtitle: 'Materials & purchase checklist',
    icon: Icons.shopping_cart_outlined,
    selectedIcon: Icons.shopping_cart_rounded,
  ),
  reports(
    label: 'Reports',
    title: 'Reports',
    subtitle: 'Budget & progress analytics',
    icon: Icons.bar_chart_outlined,
    selectedIcon: Icons.bar_chart_rounded,
  ),
  settings(
    label: 'Settings',
    title: 'Settings',
    subtitle: 'Theme, currency & preferences',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings_rounded,
  );

  const AppSection({
    required this.label,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final String title;
  final String subtitle;
  final IconData icon;
  final IconData selectedIcon;
}

/// Supported display currencies configured in Settings.
enum AppCurrency {
  usd(symbol: r'$', code: 'USD', label: 'US Dollar (USD)'),
  inr(symbol: '₹', code: 'INR', label: 'Indian Rupee (INR)'),
  eur(symbol: '€', code: 'EUR', label: 'Euro (EUR)'),
  gbp(symbol: '£', code: 'GBP', label: 'British Pound (GBP)');

  const AppCurrency({
    required this.symbol,
    required this.code,
    required this.label,
  });

  final String symbol;
  final String code;
  final String label;

  /// Formats [amount] with grouping commas (e.g. `$12,450`).
  String format(double amount, {int decimals = 0}) {
    final negative = amount < 0;
    final fixed = amount.abs().toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final grouped = intPart.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    final suffix = decimals > 0 ? '.${parts[1]}' : '';
    return '${negative ? '-' : ''}$symbol$grouped$suffix';
  }

  static AppCurrency fromCode(Object? raw) {
    if (raw is String) {
      for (final currency in AppCurrency.values) {
        if (currency.code == raw || currency.name == raw) return currency;
      }
    }
    return AppCurrency.usd;
  }
}

/// Safe string-keyed lookup for room icons (compatible with `--tree-shake-icons`).
abstract final class RoomIcons {
  static const Map<String, IconData> _byKey = <String, IconData>{
    'chair': Icons.chair_outlined,
    'kitchen': Icons.kitchen_outlined,
    'bed': Icons.bed_outlined,
    'water_drop': Icons.water_drop_outlined,
    'bathtub': Icons.bathtub_outlined,
    'home': Icons.home_outlined,
  };

  static IconData fromKey(Object? key) {
    if (key is String) {
      return _byKey[key] ?? Icons.home_outlined;
    }
    return Icons.home_outlined;
  }

  static String keyFor(IconData icon) {
    for (final entry in _byKey.entries) {
      if (entry.value == icon) return entry.key;
    }
    return 'home';
  }
}

enum RoomStatus {
  planned(label: 'Planned'),
  inProgress(label: 'In progress'),
  completed(label: 'Completed');

  const RoomStatus({required this.label});

  final String label;
}

class RoomItem {
  const RoomItem({
    required this.id,
    required this.name,
    required this.category,
    this.description = '',
    required this.areaSqFt,
    required this.status,
    required this.progress,
    required this.allocatedBudget,
    required this.spentAmount,
    required this.icon,
  });

  static const List<String> defaultCategories = <String>[
    'Interior',
    'Exterior',
    'Utility',
    'Outdoor',
    'Storage',
  ];

  final String id;
  final String name;
  final String category;
  final String description;
  final int areaSqFt;
  final RoomStatus status;
  final double progress;
  final double allocatedBudget;
  final double spentAmount;
  final IconData icon;

  double get remaining => allocatedBudget - spentAmount;
  double get budgetRatio =>
      allocatedBudget <= 0 ? 0 : (spentAmount / allocatedBudget).clamp(0, 1.5);

  RoomItem copyWith({
    String? name,
    String? category,
    String? description,
    int? areaSqFt,
    RoomStatus? status,
    double? progress,
    double? allocatedBudget,
    double? spentAmount,
    IconData? icon,
  }) {
    return RoomItem(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      description: description ?? this.description,
      areaSqFt: areaSqFt ?? this.areaSqFt,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      allocatedBudget: allocatedBudget ?? this.allocatedBudget,
      spentAmount: spentAmount ?? this.spentAmount,
      icon: icon ?? this.icon,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'description': description,
        'areaSqFt': areaSqFt,
        'status': status.name,
        'progress': progress,
        'allocatedBudget': allocatedBudget,
        'spentAmount': spentAmount,
        'iconKey': RoomIcons.keyFor(icon),
      };

  static RoomItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final category = raw['category'];
    final descriptionRaw = raw['description'];
    final areaRaw = raw['areaSqFt'];
    final statusRaw = raw['status'];
    final progressRaw = raw['progress'];
    final budgetRaw = raw['allocatedBudget'];
    final spentRaw = raw['spentAmount'];

    if (id is! String ||
        id.isEmpty ||
        name is! String ||
        category is! String ||
        areaRaw is! num ||
        progressRaw is! num ||
        budgetRaw is! num ||
        spentRaw is! num) {
      return null;
    }

    final status = RoomStatus.values.firstWhere(
      (s) => s.name == statusRaw,
      orElse: () => RoomStatus.planned,
    );

    return RoomItem(
      id: id,
      name: name,
      category: category,
      description: descriptionRaw is String ? descriptionRaw : '',
      areaSqFt: areaRaw.toInt(),
      status: status,
      progress: progressRaw.toDouble().clamp(0.0, 1.0),
      allocatedBudget: budgetRaw.toDouble(),
      spentAmount: spentRaw.toDouble(),
      icon: RoomIcons.fromKey(raw['iconKey']),
    );
  }
}

enum JobStatus {
  planned(label: 'Planned', icon: Icons.edit_calendar_outlined),
  quoted(label: 'Quoted', icon: Icons.request_quote_outlined),
  inProgress(label: 'In progress', icon: Icons.autorenew_rounded),
  blocked(label: 'Blocked', icon: Icons.block_rounded),
  done(label: 'Done', icon: Icons.check_circle_outline_rounded);

  const JobStatus({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;

  /// Parses current and legacy status names (`pending` -> `planned`,
  /// `completed` -> `done`) so older saved snapshots remain readable.
  static JobStatus fromString(Object? raw) {
    if (raw == 'pending') return JobStatus.planned;
    if (raw == 'completed') return JobStatus.done;
    for (final status in JobStatus.values) {
      if (status.name == raw) return status;
    }
    return JobStatus.planned;
  }
}

enum JobPriority { low, medium, high }

class JobItem {
  const JobItem({
    required this.id,
    required this.title,
    required this.roomName,
    this.category = 'General',
    this.description = '',
    required this.assignee,
    required this.priority,
    required this.status,
    required this.dueDate,
    this.startDate,
    this.deadline,
    required this.estimatedCost,
    required this.actualCost,
    this.dependsOn = const <String>[],
    this.progressPercent,
  });

  static const List<String> defaultCategories = <String>[
    'Plumbing',
    'Electrical',
    'Painting',
    'Roofing',
    'Flooring',
    'Waterproofing',
    'Carpentry',
    'General',
  ];

  final String id;
  final String title;
  final String roomName;
  final String category;
  final String description;
  final String assignee;
  final JobPriority priority;
  final JobStatus status;
  final String dueDate;
  final DateTime? startDate;
  final DateTime? deadline;
  final double estimatedCost;
  final double actualCost;
  final List<String> dependsOn;
  final int? progressPercent;

  String get jobName => title;
  String get contractor => assignee;
  double get budget => estimatedCost;
  bool get isDone => status == JobStatus.done;

  /// Effective 0–100% completion derived from explicit progress or status.
  int get effectiveProgressPercent {
    if (status == JobStatus.done) return 100;
    if (progressPercent != null) return progressPercent!.clamp(0, 100);
    return switch (status) {
      JobStatus.done => 100,
      JobStatus.inProgress => 55,
      JobStatus.blocked => 40,
      JobStatus.quoted => 20,
      JobStatus.planned => 0,
    };
  }

  double get progressFraction => effectiveProgressPercent / 100.0;

  bool get isOverdue {
    if (isDone || deadline == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(deadline!.year, deadline!.month, deadline!.day);
    return due.isBefore(today);
  }

  String get deadlineDisplay {
    if (deadline == null) return dueDate;
    final y = deadline!.year.toString().padLeft(4, '0');
    final m = deadline!.month.toString().padLeft(2, '0');
    final d = deadline!.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  JobItem copyWith({
    String? title,
    String? roomName,
    String? category,
    String? description,
    String? assignee,
    JobPriority? priority,
    JobStatus? status,
    String? dueDate,
    DateTime? startDate,
    DateTime? deadline,
    double? estimatedCost,
    double? actualCost,
    List<String>? dependsOn,
    int? progressPercent,
  }) {
    return JobItem(
      id: id,
      title: title ?? this.title,
      roomName: roomName ?? this.roomName,
      category: category ?? this.category,
      description: description ?? this.description,
      assignee: assignee ?? this.assignee,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      dueDate: dueDate ?? this.dueDate,
      startDate: startDate ?? this.startDate,
      deadline: deadline ?? this.deadline,
      estimatedCost: estimatedCost ?? this.estimatedCost,
      actualCost: actualCost ?? this.actualCost,
      dependsOn: dependsOn ?? this.dependsOn,
      progressPercent: progressPercent ?? this.progressPercent,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'roomName': roomName,
        'category': category,
        'description': description,
        'assignee': assignee,
        'priority': priority.name,
        'status': status.name,
        'dueDate': dueDate,
        if (startDate != null) 'startDate': startDate!.toIso8601String(),
        if (deadline != null) 'deadline': deadline!.toIso8601String(),
        'estimatedCost': estimatedCost,
        'actualCost': actualCost,
        'dependsOn': dependsOn,
        if (progressPercent != null) 'progressPercent': progressPercent,
      };

  static JobItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final title = raw['title'];
    final roomName = raw['roomName'];
    final categoryRaw = raw['category'];
    final descriptionRaw = raw['description'];
    final assignee = raw['assignee'];
    final dueDate = raw['dueDate'];
    final startRaw = raw['startDate'];
    final deadlineRaw = raw['deadline'];
    final estRaw = raw['estimatedCost'];
    final actRaw = raw['actualCost'];
    final dependsRaw = raw['dependsOn'];
    final progressPctRaw = raw['progressPercent'];

    if (id is! String ||
        id.isEmpty ||
        title is! String ||
        roomName is! String ||
        assignee is! String ||
        dueDate is! String ||
        estRaw is! num ||
        actRaw is! num) {
      return null;
    }

    final priority = JobPriority.values.firstWhere(
      (p) => p.name == raw['priority'],
      orElse: () => JobPriority.medium,
    );
    final status = JobStatus.fromString(raw['status']);
    final dependsOn = dependsRaw is List
        ? dependsRaw.whereType<String>().where((s) => s.isNotEmpty).toList()
        : const <String>[];

    return JobItem(
      id: id,
      title: title,
      roomName: roomName,
      category: categoryRaw is String && categoryRaw.isNotEmpty
          ? categoryRaw
          : 'General',
      description: descriptionRaw is String ? descriptionRaw : '',
      assignee: assignee,
      priority: priority,
      status: status,
      dueDate: dueDate,
      startDate: startRaw is String ? DateTime.tryParse(startRaw) : null,
      deadline: deadlineRaw is String ? DateTime.tryParse(deadlineRaw) : null,
      estimatedCost: estRaw.toDouble(),
      actualCost: actRaw.toDouble(),
      dependsOn: dependsOn,
      progressPercent:
          progressPctRaw is num ? progressPctRaw.toInt().clamp(0, 100) : null,
    );
  }
}

enum MilestoneStatus { upcoming, active, completed }

/// Checkable sub-step belonging to a [TimelineMilestone].
class MilestoneCheckpoint {
  const MilestoneCheckpoint({
    required this.label,
    this.completed = false,
  });

  final String label;
  final bool completed;

  MilestoneCheckpoint copyWith({bool? completed}) {
    return MilestoneCheckpoint(
      label: label,
      completed: completed ?? this.completed,
    );
  }

  Map<String, dynamic> toJson() => {
        'label': label,
        'completed': completed,
      };

  static MilestoneCheckpoint? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final label = raw['label'];
    final completed = raw['completed'];
    if (label is! String || label.trim().isEmpty) return null;
    return MilestoneCheckpoint(
      label: label.trim(),
      completed: completed is bool ? completed : false,
    );
  }
}

class TimelineMilestone {
  const TimelineMilestone({
    required this.id,
    required this.title,
    required this.phase,
    required this.dateRange,
    required this.owner,
    required this.status,
    required this.progress,
    required this.summary,
    this.checkpoints = const <MilestoneCheckpoint>[],
  });

  final String id;
  final String title;
  final String phase;
  final String dateRange;
  final String owner;
  final MilestoneStatus status;
  final double progress;
  final String summary;
  final List<MilestoneCheckpoint> checkpoints;

  int get completedCheckpointsCount =>
      checkpoints.where((c) => c.completed).length;

  TimelineMilestone copyWith({
    MilestoneStatus? status,
    double? progress,
    List<MilestoneCheckpoint>? checkpoints,
  }) {
    return TimelineMilestone(
      id: id,
      title: title,
      phase: phase,
      dateRange: dateRange,
      owner: owner,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      summary: summary,
      checkpoints: checkpoints ?? this.checkpoints,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'phase': phase,
        'dateRange': dateRange,
        'owner': owner,
        'status': status.name,
        'progress': progress,
        'summary': summary,
        'checkpoints': checkpoints.map((c) => c.toJson()).toList(),
      };

  static TimelineMilestone? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final title = raw['title'];
    final phase = raw['phase'];
    final dateRange = raw['dateRange'];
    final owner = raw['owner'];
    final progressRaw = raw['progress'];
    final summary = raw['summary'];

    if (id is! String ||
        id.isEmpty ||
        title is! String ||
        phase is! String ||
        dateRange is! String ||
        owner is! String ||
        progressRaw is! num ||
        summary is! String) {
      return null;
    }

    final status = MilestoneStatus.values.firstWhere(
      (s) => s.name == raw['status'],
      orElse: () => MilestoneStatus.upcoming,
    );
    final checkpointsRaw = raw['checkpoints'];
    final checkpoints = <MilestoneCheckpoint>[];
    if (checkpointsRaw is List) {
      for (final entry in checkpointsRaw) {
        final cp = MilestoneCheckpoint.fromJson(entry);
        if (cp != null) checkpoints.add(cp);
      }
    }

    return TimelineMilestone(
      id: id,
      title: title,
      phase: phase,
      dateRange: dateRange,
      owner: owner,
      status: status,
      progress: progressRaw.toDouble().clamp(0.0, 1.0),
      summary: summary,
      checkpoints: checkpoints,
    );
  }
}

enum QuotationStatus {
  draft(label: 'Draft'),
  pending(label: 'Pending'),
  approved(label: 'Approved'),
  declined(label: 'Declined');

  const QuotationStatus({required this.label});

  final String label;
}

/// Structured itemized scope entry inside a contractor [QuotationItem].
class QuotationLineItem {
  const QuotationLineItem({
    required this.description,
    this.quantity = 1,
    this.unit = 'item',
    required this.unitPrice,
  });

  final String description;
  final double quantity;
  final String unit;
  final double unitPrice;

  double get total => quantity * unitPrice;

  String toSummaryString() {
    final qtyText = quantity == quantity.roundToDouble()
        ? quantity.toStringAsFixed(0)
        : quantity.toStringAsFixed(1);
    final priceText = total == total.roundToDouble()
        ? total.toStringAsFixed(0)
        : total.toStringAsFixed(2);
    return '$description ($qtyText $unit) — $priceText';
  }

  QuotationLineItem copyWith({
    String? description,
    double? quantity,
    String? unit,
    double? unitPrice,
  }) {
    return QuotationLineItem(
      description: description ?? this.description,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      unitPrice: unitPrice ?? this.unitPrice,
    );
  }

  Map<String, dynamic> toJson() => {
        'description': description,
        'quantity': quantity,
        'unit': unit,
        'unitPrice': unitPrice,
      };

  static QuotationLineItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final description = raw['description'];
    final quantityRaw = raw['quantity'];
    final unitRaw = raw['unit'];
    final unitPriceRaw = raw['unitPrice'];

    if (description is! String ||
        description.trim().isEmpty ||
        unitPriceRaw is! num) {
      return null;
    }

    final qty = quantityRaw is num ? quantityRaw.toDouble() : 1.0;
    return QuotationLineItem(
      description: description.trim(),
      quantity: qty <= 0 ? 1.0 : qty,
      unit: unitRaw is String && unitRaw.trim().isNotEmpty
          ? unitRaw.trim()
          : 'item',
      unitPrice: unitPriceRaw.toDouble(),
    );
  }
}

/// Reusable entry for quotation optional add-ons and provisional allowances.
class QuotationAdjustmentItem {
  const QuotationAdjustmentItem({
    required this.label,
    required this.amount,
    this.included = false,
  });

  final String label;
  final double amount;
  final bool included;

  QuotationAdjustmentItem copyWith({
    String? label,
    double? amount,
    bool? included,
  }) {
    return QuotationAdjustmentItem(
      label: label ?? this.label,
      amount: amount ?? this.amount,
      included: included ?? this.included,
    );
  }

  Map<String, dynamic> toJson() => {
        'label': label,
        'amount': amount,
        'included': included,
      };

  static QuotationAdjustmentItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final label = raw['label'];
    final amountRaw = raw['amount'];
    final includedRaw = raw['included'];
    if (label is! String || label.trim().isEmpty || amountRaw is! num) {
      return null;
    }
    return QuotationAdjustmentItem(
      label: label.trim(),
      amount: amountRaw.toDouble(),
      included: includedRaw is bool ? includedRaw : false,
    );
  }
}

class QuotationItem {
  const QuotationItem({
    required this.id,
    required this.reference,
    required this.vendor,
    this.contactPerson = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    required this.scope,
    required this.amount,
    required this.status,
    required this.validUntil,
    this.validityDate,
    required this.lineItems,
    this.workScopeItems = const <QuotationLineItem>[],
    this.labourCost = 0,
    this.materialCost = 0,
    this.exclusions = const <String>[],
    this.taxRatePercent = 0,
    this.additionalFees = 0,
    this.warranty = '',
    this.depositAmount = 0,
    this.optionalAddOns = const <QuotationAdjustmentItem>[],
    this.allowances = const <QuotationAdjustmentItem>[],
  });

  final String id;
  final String reference;
  final String vendor;
  final String contactPerson;
  final String phone;
  final String email;
  final String address;
  final String scope;
  final double amount;
  final QuotationStatus status;
  final String validUntil;
  final DateTime? validityDate;
  final List<String> lineItems;
  final List<QuotationLineItem> workScopeItems;
  final double labourCost;
  final double materialCost;
  final List<String> exclusions;
  final double taxRatePercent;
  final double additionalFees;
  final String warranty;
  final double depositAmount;
  final List<QuotationAdjustmentItem> optionalAddOns;
  final List<QuotationAdjustmentItem> allowances;

  double get selectedAddOnsTotal => optionalAddOns
      .where((a) => a.included)
      .fold<double>(0, (sum, a) => sum + a.amount);

  double get allAddOnsTotal =>
      optionalAddOns.fold<double>(0, (sum, a) => sum + a.amount);

  double get allowancesTotal =>
      allowances.fold<double>(0, (sum, a) => sum + a.amount);

  double get scopeItemsTotal =>
      workScopeItems.fold<double>(0, (sum, item) => sum + item.total);

  bool get hasDetailedPricing =>
      workScopeItems.isNotEmpty ||
      labourCost > 0 ||
      materialCost > 0 ||
      taxRatePercent > 0 ||
      additionalFees > 0;

  double get subtotal => hasDetailedPricing
      ? scopeItemsTotal + labourCost + materialCost
      : amount;

  double get taxAmount => subtotal * (taxRatePercent / 100);

  double get grandTotal => hasDetailedPricing
      ? subtotal + taxAmount + additionalFees
      : amount;

  double get balanceAfterDeposit {
    final diff = grandTotal - depositAmount;
    return diff < 0 ? 0 : diff;
  }

  bool get isExpired {
    if (validityDate == null ||
        status == QuotationStatus.approved ||
        status == QuotationStatus.declined) {
      return false;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final validDay =
        DateTime(validityDate!.year, validityDate!.month, validityDate!.day);
    return validDay.isBefore(today);
  }

  /// Displays structured work scope lines when available, otherwise falls back
  /// to legacy plain-string [lineItems].
  List<String> get displayLineItems => workScopeItems.isNotEmpty
      ? workScopeItems.map((e) => e.toSummaryString()).toList()
      : lineItems;

  QuotationItem copyWith({
    String? reference,
    String? vendor,
    String? contactPerson,
    String? phone,
    String? email,
    String? address,
    String? scope,
    double? amount,
    QuotationStatus? status,
    String? validUntil,
    DateTime? validityDate,
    List<String>? lineItems,
    List<QuotationLineItem>? workScopeItems,
    double? labourCost,
    double? materialCost,
    List<String>? exclusions,
    double? taxRatePercent,
    double? additionalFees,
    String? warranty,
    double? depositAmount,
    List<QuotationAdjustmentItem>? optionalAddOns,
    List<QuotationAdjustmentItem>? allowances,
  }) {
    return QuotationItem(
      id: id,
      reference: reference ?? this.reference,
      vendor: vendor ?? this.vendor,
      contactPerson: contactPerson ?? this.contactPerson,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      scope: scope ?? this.scope,
      amount: amount ?? this.amount,
      status: status ?? this.status,
      validUntil: validUntil ?? this.validUntil,
      validityDate: validityDate ?? this.validityDate,
      lineItems: lineItems ?? this.lineItems,
      workScopeItems: workScopeItems ?? this.workScopeItems,
      labourCost: labourCost ?? this.labourCost,
      materialCost: materialCost ?? this.materialCost,
      exclusions: exclusions ?? this.exclusions,
      taxRatePercent: taxRatePercent ?? this.taxRatePercent,
      additionalFees: additionalFees ?? this.additionalFees,
      warranty: warranty ?? this.warranty,
      depositAmount: depositAmount ?? this.depositAmount,
      optionalAddOns: optionalAddOns ?? this.optionalAddOns,
      allowances: allowances ?? this.allowances,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'reference': reference,
        'vendor': vendor,
        'contactPerson': contactPerson,
        'phone': phone,
        'email': email,
        'address': address,
        'scope': scope,
        'amount': amount,
        'status': status.name,
        'validUntil': validUntil,
        if (validityDate != null)
          'validityDate': validityDate!.toIso8601String(),
        'lineItems': lineItems,
        'workScopeItems': workScopeItems.map((e) => e.toJson()).toList(),
        'labourCost': labourCost,
        'materialCost': materialCost,
        'exclusions': exclusions,
        'taxRatePercent': taxRatePercent,
        'additionalFees': additionalFees,
        'warranty': warranty,
        'depositAmount': depositAmount,
        'optionalAddOns': optionalAddOns.map((e) => e.toJson()).toList(),
        'allowances': allowances.map((e) => e.toJson()).toList(),
      };

  static QuotationItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final reference = raw['reference'];
    final vendor = raw['vendor'];
    final scope = raw['scope'];
    final amountRaw = raw['amount'];
    final validUntil = raw['validUntil'];
    final lineItemsRaw = raw['lineItems'];

    if (id is! String ||
        id.isEmpty ||
        reference is! String ||
        vendor is! String ||
        scope is! String ||
        amountRaw is! num ||
        validUntil is! String ||
        lineItemsRaw is! List) {
      return null;
    }

    final status = QuotationStatus.values.firstWhere(
      (s) => s.name == raw['status'],
      orElse: () => QuotationStatus.draft,
    );
    final lineItems = lineItemsRaw.whereType<String>().toList();

    final workScopeRaw = raw['workScopeItems'];
    final workScopeItems = <QuotationLineItem>[];
    if (workScopeRaw is List) {
      for (final entry in workScopeRaw) {
        final item = QuotationLineItem.fromJson(entry);
        if (item != null) workScopeItems.add(item);
      }
    }

    final exclusionsRaw = raw['exclusions'];
    final exclusions = exclusionsRaw is List
        ? exclusionsRaw.whereType<String>().where((s) => s.trim().isNotEmpty).toList()
        : const <String>[];

    final contactPerson = raw['contactPerson'];
    final phone = raw['phone'];
    final email = raw['email'];
    final address = raw['address'];
    final validityRaw = raw['validityDate'];
    final labourRaw = raw['labourCost'];
    final materialRaw = raw['materialCost'];
    final taxRaw = raw['taxRatePercent'];
    final feesRaw = raw['additionalFees'];
    final warrantyRaw = raw['warranty'];
    final depositRaw = raw['depositAmount'];
    final addOnsRaw = raw['optionalAddOns'];
    final allowancesRaw = raw['allowances'];

    final optionalAddOns = <QuotationAdjustmentItem>[];
    if (addOnsRaw is List) {
      for (final entry in addOnsRaw) {
        final item = QuotationAdjustmentItem.fromJson(entry);
        if (item != null) optionalAddOns.add(item);
      }
    }

    final allowances = <QuotationAdjustmentItem>[];
    if (allowancesRaw is List) {
      for (final entry in allowancesRaw) {
        final item = QuotationAdjustmentItem.fromJson(entry);
        if (item != null) allowances.add(item);
      }
    }

    return QuotationItem(
      id: id,
      reference: reference,
      vendor: vendor,
      contactPerson: contactPerson is String ? contactPerson : '',
      phone: phone is String ? phone : '',
      email: email is String ? email : '',
      address: address is String ? address : '',
      scope: scope,
      amount: amountRaw.toDouble(),
      status: status,
      validUntil: validUntil,
      validityDate:
          validityRaw is String ? DateTime.tryParse(validityRaw) : null,
      lineItems: lineItems,
      workScopeItems: workScopeItems,
      labourCost: labourRaw is num ? labourRaw.toDouble() : 0,
      materialCost: materialRaw is num ? materialRaw.toDouble() : 0,
      exclusions: exclusions,
      taxRatePercent: taxRaw is num ? taxRaw.toDouble() : 0,
      additionalFees: feesRaw is num ? feesRaw.toDouble() : 0,
      warranty: warrantyRaw is String ? warrantyRaw : '',
      depositAmount: depositRaw is num ? depositRaw.toDouble() : 0,
      optionalAddOns: optionalAddOns,
      allowances: allowances,
    );
  }
}

enum PaymentStatus { paid, pending, overdue }

class PaymentItem {
  const PaymentItem({
    required this.id,
    required this.title,
    required this.vendor,
    required this.category,
    required this.amount,
    required this.date,
    required this.status,
    required this.method,
  });

  final String id;
  final String title;
  final String vendor;
  final String category;
  final double amount;
  final String date;
  final PaymentStatus status;
  final String method;

  PaymentItem copyWith({PaymentStatus? status}) {
    return PaymentItem(
      id: id,
      title: title,
      vendor: vendor,
      category: category,
      amount: amount,
      date: date,
      status: status ?? this.status,
      method: method,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'vendor': vendor,
        'category': category,
        'amount': amount,
        'date': date,
        'status': status.name,
        'method': method,
      };

  static PaymentItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final title = raw['title'];
    final vendor = raw['vendor'];
    final category = raw['category'];
    final amountRaw = raw['amount'];
    final date = raw['date'];
    final method = raw['method'];

    if (id is! String ||
        id.isEmpty ||
        title is! String ||
        vendor is! String ||
        category is! String ||
        amountRaw is! num ||
        date is! String ||
        method is! String) {
      return null;
    }

    final status = PaymentStatus.values.firstWhere(
      (s) => s.name == raw['status'],
      orElse: () => PaymentStatus.pending,
    );

    return PaymentItem(
      id: id,
      title: title,
      vendor: vendor,
      category: category,
      amount: amountRaw.toDouble(),
      date: date,
      status: status,
      method: method,
    );
  }
}

class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.name,
    required this.category,
    required this.roomName,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
    required this.isPurchased,
  });

  final String id;
  final String name;
  final String category;
  final String roomName;
  final int quantity;
  final String unit;
  final double unitPrice;
  final bool isPurchased;

  double get totalPrice => quantity * unitPrice;

  ShoppingItem copyWith({
    bool? isPurchased,
    int? quantity,
    double? unitPrice,
  }) {
    return ShoppingItem(
      id: id,
      name: name,
      category: category,
      roomName: roomName,
      quantity: quantity ?? this.quantity,
      unit: unit,
      unitPrice: unitPrice ?? this.unitPrice,
      isPurchased: isPurchased ?? this.isPurchased,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'roomName': roomName,
        'quantity': quantity,
        'unit': unit,
        'unitPrice': unitPrice,
        'isPurchased': isPurchased,
      };

  static ShoppingItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final category = raw['category'];
    final roomName = raw['roomName'];
    final qtyRaw = raw['quantity'];
    final unit = raw['unit'];
    final priceRaw = raw['unitPrice'];
    final purchased = raw['isPurchased'];

    if (id is! String ||
        id.isEmpty ||
        name is! String ||
        category is! String ||
        roomName is! String ||
        qtyRaw is! num ||
        unit is! String ||
        priceRaw is! num ||
        purchased is! bool) {
      return null;
    }

    return ShoppingItem(
      id: id,
      name: name,
      category: category,
      roomName: roomName,
      quantity: qtyRaw.toInt(),
      unit: unit,
      unitPrice: priceRaw.toDouble(),
      isPurchased: purchased,
    );
  }
}

/// Aggregated financial and progress metrics derived from live project state.
class ProjectSummary {
  const ProjectSummary({
    required this.totalBudget,
    required this.paidExpenses,
    required this.pendingExpenses,
    required this.overdueExpenses,
    required this.remainingBudget,
    required this.budgetUsageRatio,
    required this.overallProgress,
    required this.completedJobs,
    required this.totalJobs,
    required this.completedRooms,
    required this.totalRooms,
    required this.pendingQuotations,
    required this.purchasedShoppingCount,
    required this.totalShoppingCount,
    required this.shoppingTotal,
  });

  final double totalBudget;
  final double paidExpenses;
  final double pendingExpenses;
  final double overdueExpenses;
  final double remainingBudget;
  final double budgetUsageRatio;
  final double overallProgress;
  final int completedJobs;
  final int totalJobs;
  final int completedRooms;
  final int totalRooms;
  final int pendingQuotations;
  final int purchasedShoppingCount;
  final int totalShoppingCount;
  final double shoppingTotal;

  double get totalExpenses => paidExpenses + pendingExpenses + overdueExpenses;
}

/// Lifecycle status for a managed project record.
enum ProjectStatus {
  planning(label: 'Planning', icon: Icons.edit_calendar_outlined),
  inProgress(label: 'In progress', icon: Icons.autorenew_rounded),
  onHold(label: 'On hold', icon: Icons.pause_circle_outline_rounded),
  completed(label: 'Completed', icon: Icons.check_circle_outline_rounded),
  cancelled(label: 'Cancelled', icon: Icons.cancel_outlined);

  const ProjectStatus({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;
}

/// Full managed project record supporting create, view, edit, and delete.
class ProjectItem {
  const ProjectItem({
    required this.id,
    required this.name,
    required this.description,
    required this.location,
    required this.budget,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String description;
  final String location;
  final double budget;
  final DateTime startDate;
  final DateTime endDate;
  final ProjectStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Inclusive schedule duration in calendar days.
  int get durationDays {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    final diff = end.difference(start).inDays;
    return diff < 0 ? 0 : diff + 1;
  }

  /// True when end date has passed and the project is not closed.
  bool get isOverdue {
    if (status == ProjectStatus.completed || status == ProjectStatus.cancelled) {
      return false;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    return end.isBefore(today);
  }

  ProjectItem copyWith({
    String? name,
    String? description,
    String? location,
    double? budget,
    DateTime? startDate,
    DateTime? endDate,
    ProjectStatus? status,
    DateTime? updatedAt,
  }) {
    return ProjectItem(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      location: location ?? this.location,
      budget: budget ?? this.budget,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'location': location,
        'budget': budget,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  static ProjectItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final description = raw['description'];
    final location = raw['location'];
    final budgetRaw = raw['budget'];
    final startRaw = raw['startDate'];
    final endRaw = raw['endDate'];
    final statusRaw = raw['status'];
    final createdRaw = raw['createdAt'];
    final updatedRaw = raw['updatedAt'];

    if (id is! String ||
        id.isEmpty ||
        name is! String ||
        name.trim().isEmpty ||
        description is! String ||
        location is! String ||
        budgetRaw is! num ||
        startRaw is! String ||
        endRaw is! String ||
        statusRaw is! String) {
      return null;
    }

    final startDate = DateTime.tryParse(startRaw);
    final endDate = DateTime.tryParse(endRaw);
    if (startDate == null || endDate == null) return null;

    final status = ProjectStatus.values.firstWhere(
      (s) => s.name == statusRaw,
      orElse: () => ProjectStatus.planning,
    );
    final createdAt =
        (createdRaw is String ? DateTime.tryParse(createdRaw) : null) ??
            startDate;
    final updatedAt =
        (updatedRaw is String ? DateTime.tryParse(updatedRaw) : null) ??
            createdAt;

    return ProjectItem(
      id: id,
      name: name,
      description: description,
      location: location,
      budget: budgetRaw.toDouble(),
      startDate: startDate,
      endDate: endDate,
      status: status,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

/// Persisted user preferences for the workspace.
class ProjectSettings {
  const ProjectSettings({
    this.themeMode = ThemeMode.system,
    this.currency = AppCurrency.usd,
    this.budgetAlertsEnabled = true,
  });

  final ThemeMode themeMode;
  final AppCurrency currency;
  final bool budgetAlertsEnabled;

  ProjectSettings copyWith({
    ThemeMode? themeMode,
    AppCurrency? currency,
    bool? budgetAlertsEnabled,
  }) {
    return ProjectSettings(
      themeMode: themeMode ?? this.themeMode,
      currency: currency ?? this.currency,
      budgetAlertsEnabled: budgetAlertsEnabled ?? this.budgetAlertsEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.name,
        'currency': currency.code,
        'budgetAlertsEnabled': budgetAlertsEnabled,
      };

  static ProjectSettings fromJson(Object? raw) {
    if (raw is! Map) return const ProjectSettings();
    final themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == raw['themeMode'],
      orElse: () => ThemeMode.system,
    );
    final currency = AppCurrency.fromCode(raw['currency']);
    final alerts = raw['budgetAlertsEnabled'];
    return ProjectSettings(
      themeMode: themeMode,
      currency: currency,
      budgetAlertsEnabled: alerts is bool ? alerts : true,
    );
  }
}

/// Local mutation entry queued while operating offline.
class OfflineChangeRecord {
  const OfflineChangeRecord({
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.timestamp,
  });

  final String entityType;
  final String entityId;
  final String action;
  final DateTime timestamp;

  Map<String, dynamic> toJson() => {
        'entityType': entityType,
        'entityId': entityId,
        'action': action,
        'timestamp': timestamp.toUtc().toIso8601String(),
      };

  static OfflineChangeRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final entityType = raw['entityType'];
    final entityId = raw['entityId'];
    final action = raw['action'];
    final timestampRaw = raw['timestamp'];
    if (entityType is! String ||
        entityId is! String ||
        action is! String ||
        timestampRaw is! String) {
      return null;
    }
    final ts = DateTime.tryParse(timestampRaw)?.toLocal();
    if (ts == null) return null;
    return OfflineChangeRecord(
      entityType: entityType,
      entityId: entityId,
      action: action,
      timestamp: ts,
    );
  }
}

/// Snapshot record enabling change history inspection and exact Undo for
/// dependency and automatic schedule adjustments.
class ScheduleHistoryEntry {
  const ScheduleHistoryEntry({
    required this.id,
    required this.description,
    required this.timestamp,
    required this.previousJobs,
    this.adjustedNotes = const <String>[],
  });

  final String id;
  final String description;
  final DateTime timestamp;
  final List<JobItem> previousJobs;
  final List<String> adjustedNotes;

  Map<String, dynamic> toJson() => {
        'id': id,
        'description': description,
        'timestamp': timestamp.toUtc().toIso8601String(),
        'previousJobs': previousJobs.map((j) => j.toJson()).toList(),
        'adjustedNotes': adjustedNotes,
      };

  static ScheduleHistoryEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final description = raw['description'];
    final timestampRaw = raw['timestamp'];
    final prevJobsRaw = raw['previousJobs'];
    final notesRaw = raw['adjustedNotes'];

    if (id is! String ||
        id.isEmpty ||
        description is! String ||
        timestampRaw is! String ||
        prevJobsRaw is! List) {
      return null;
    }

    final timestamp = DateTime.tryParse(timestampRaw)?.toLocal();
    if (timestamp == null) return null;

    final prevJobs = <JobItem>[];
    for (final entry in prevJobsRaw) {
      final job = JobItem.fromJson(entry);
      if (job != null) prevJobs.add(job);
    }

    return ScheduleHistoryEntry(
      id: id,
      description: description,
      timestamp: timestamp,
      previousJobs: prevJobs,
      adjustedNotes: notesRaw is List
          ? notesRaw.whereType<String>().toList()
          : const <String>[],
    );
  }
}

/// Recorded quotation award to an approved contractor.
class AwardRecord {
  const AwardRecord({
    required this.id,
    required this.quotationId,
    required this.quotationReference,
    required this.contractor,
    required this.scope,
    required this.awardedAmount,
    required this.awardedAt,
    this.notes = '',
  });

  final String id;
  final String quotationId;
  final String quotationReference;
  final String contractor;
  final String scope;
  final double awardedAmount;
  final DateTime awardedAt;
  final String notes;

  Map<String, dynamic> toJson() => {
        'id': id,
        'quotationId': quotationId,
        'quotationReference': quotationReference,
        'contractor': contractor,
        'scope': scope,
        'awardedAmount': awardedAmount,
        'awardedAt': awardedAt.toUtc().toIso8601String(),
        'notes': notes,
      };

  static AwardRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final quotationId = raw['quotationId'];
    final ref = raw['quotationReference'];
    final contractor = raw['contractor'];
    final scope = raw['scope'];
    final amountRaw = raw['awardedAmount'];
    final awardedAtRaw = raw['awardedAt'];
    final notesRaw = raw['notes'];

    if (id is! String ||
        id.isEmpty ||
        quotationId is! String ||
        ref is! String ||
        contractor is! String ||
        scope is! String ||
        amountRaw is! num ||
        awardedAtRaw is! String) {
      return null;
    }

    final awardedAt = DateTime.tryParse(awardedAtRaw)?.toLocal();
    if (awardedAt == null) return null;

    return AwardRecord(
      id: id,
      quotationId: quotationId,
      quotationReference: ref,
      contractor: contractor,
      scope: scope,
      awardedAmount: amountRaw.toDouble(),
      awardedAt: awardedAt,
      notes: notesRaw is String ? notesRaw : '',
    );
  }
}

enum ChangeOrderStatus {
  pending(label: 'Pending'),
  approved(label: 'Approved'),
  rejected(label: 'Rejected');

  const ChangeOrderStatus({required this.label});
  final String label;
}

/// Post-award scope/cost modification tracked against committed budget.
class ChangeOrder {
  const ChangeOrder({
    required this.id,
    required this.reference,
    required this.awardId,
    required this.quotationReference,
    required this.contractor,
    required this.title,
    required this.reason,
    required this.amountDelta,
    required this.status,
    required this.createdAt,
    this.decidedAt,
  });

  final String id;
  final String reference;
  final String awardId;
  final String quotationReference;
  final String contractor;
  final String title;
  final String reason;

  /// Positive values increase committed cost; negative values are credits.
  final double amountDelta;
  final ChangeOrderStatus status;
  final DateTime createdAt;
  final DateTime? decidedAt;

  ChangeOrder copyWith({
    ChangeOrderStatus? status,
    DateTime? decidedAt,
    String? title,
    String? reason,
    double? amountDelta,
  }) {
    return ChangeOrder(
      id: id,
      reference: reference,
      awardId: awardId,
      quotationReference: quotationReference,
      contractor: contractor,
      title: title ?? this.title,
      reason: reason ?? this.reason,
      amountDelta: amountDelta ?? this.amountDelta,
      status: status ?? this.status,
      createdAt: createdAt,
      decidedAt: decidedAt ?? this.decidedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'reference': reference,
        'awardId': awardId,
        'quotationReference': quotationReference,
        'contractor': contractor,
        'title': title,
        'reason': reason,
        'amountDelta': amountDelta,
        'status': status.name,
        'createdAt': createdAt.toUtc().toIso8601String(),
        if (decidedAt != null) 'decidedAt': decidedAt!.toUtc().toIso8601String(),
      };

  static ChangeOrder? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final ref = raw['reference'];
    final awardId = raw['awardId'];
    final qRef = raw['quotationReference'];
    final contractor = raw['contractor'];
    final title = raw['title'];
    final reason = raw['reason'];
    final deltaRaw = raw['amountDelta'];
    final createdRaw = raw['createdAt'];
    final decidedRaw = raw['decidedAt'];

    if (id is! String ||
        id.isEmpty ||
        ref is! String ||
        awardId is! String ||
        qRef is! String ||
        contractor is! String ||
        title is! String ||
        reason is! String ||
        deltaRaw is! num ||
        createdRaw is! String) {
      return null;
    }

    final createdAt = DateTime.tryParse(createdRaw)?.toLocal();
    if (createdAt == null) return null;

    final status = ChangeOrderStatus.values.firstWhere(
      (s) => s.name == raw['status'],
      orElse: () => ChangeOrderStatus.pending,
    );

    return ChangeOrder(
      id: id,
      reference: ref,
      awardId: awardId,
      quotationReference: qRef,
      contractor: contractor,
      title: title,
      reason: reason,
      amountDelta: deltaRaw.toDouble(),
      status: status,
      createdAt: createdAt,
      decidedAt:
          decidedRaw is String ? DateTime.tryParse(decidedRaw)?.toLocal() : null,
    );
  }
}

/// Complete versioned JSON snapshot of all workspace data for local storage,
/// offline resilience, and backup export/import.
class ProjectWorkspaceSnapshot {
  const ProjectWorkspaceSnapshot({
    this.schemaVersion = currentSchemaVersion,
    required this.savedAt,
    required this.activeProjectId,
    required this.projects,
    required this.rooms,
    required this.jobs,
    required this.milestones,
    required this.quotations,
    required this.payments,
    required this.shoppingItems,
    required this.settings,
    this.pendingChanges = const <OfflineChangeRecord>[],
    this.scheduleHistory = const <ScheduleHistoryEntry>[],
    this.awards = const <AwardRecord>[],
    this.changeOrders = const <ChangeOrder>[],
  });

  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final DateTime savedAt;
  final String? activeProjectId;
  final List<ProjectItem> projects;
  final List<RoomItem> rooms;
  final List<JobItem> jobs;
  final List<TimelineMilestone> milestones;
  final List<QuotationItem> quotations;
  final List<PaymentItem> payments;
  final List<ShoppingItem> shoppingItems;
  final ProjectSettings settings;
  final List<OfflineChangeRecord> pendingChanges;
  final List<ScheduleHistoryEntry> scheduleHistory;
  final List<AwardRecord> awards;
  final List<ChangeOrder> changeOrders;

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'savedAt': savedAt.toUtc().toIso8601String(),
        'activeProjectId': activeProjectId,
        'projects': projects.map((e) => e.toJson()).toList(),
        'rooms': rooms.map((e) => e.toJson()).toList(),
        'jobs': jobs.map((e) => e.toJson()).toList(),
        'milestones': milestones.map((e) => e.toJson()).toList(),
        'quotations': quotations.map((e) => e.toJson()).toList(),
        'payments': payments.map((e) => e.toJson()).toList(),
        'shoppingItems': shoppingItems.map((e) => e.toJson()).toList(),
        'settings': settings.toJson(),
        'pendingChanges': pendingChanges.map((e) => e.toJson()).toList(),
        'scheduleHistory': scheduleHistory.map((e) => e.toJson()).toList(),
        'awards': awards.map((e) => e.toJson()).toList(),
        'changeOrders': changeOrders.map((e) => e.toJson()).toList(),
      };

  static ProjectWorkspaceSnapshot? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final versionRaw = raw['schemaVersion'];
    final version = versionRaw is int ? versionRaw : 0;
    if (version < 1 || version > currentSchemaVersion) return null;

    final savedAtRaw = raw['savedAt'];
    final savedAt =
        (savedAtRaw is String ? DateTime.tryParse(savedAtRaw)?.toLocal() : null) ??
            DateTime.now();

    final projectsRaw = raw['projects'];
    final roomsRaw = raw['rooms'];
    final jobsRaw = raw['jobs'];
    final milestonesRaw = raw['milestones'];
    final quotationsRaw = raw['quotations'];
    final paymentsRaw = raw['payments'];
    final shoppingRaw = raw['shoppingItems'];

    if (projectsRaw is! List ||
        roomsRaw is! List ||
        jobsRaw is! List ||
        milestonesRaw is! List ||
        quotationsRaw is! List ||
        paymentsRaw is! List ||
        shoppingRaw is! List) {
      return null;
    }

    final projects = _decodeList(projectsRaw, ProjectItem.fromJson);
    final rooms = _decodeList(roomsRaw, RoomItem.fromJson);
    final jobs = _decodeList(jobsRaw, JobItem.fromJson);
    final milestones = _decodeList(milestonesRaw, TimelineMilestone.fromJson);
    final quotations = _decodeList(quotationsRaw, QuotationItem.fromJson);
    final payments = _decodeList(paymentsRaw, PaymentItem.fromJson);
    final shoppingItems = _decodeList(shoppingRaw, ShoppingItem.fromJson);
    final pendingRaw = raw['pendingChanges'];
    final pendingChanges = pendingRaw is List
        ? _decodeList(pendingRaw, OfflineChangeRecord.fromJson)
        : <OfflineChangeRecord>[];
    final historyRaw = raw['scheduleHistory'];
    final scheduleHistory = historyRaw is List
        ? _decodeList(historyRaw, ScheduleHistoryEntry.fromJson)
        : <ScheduleHistoryEntry>[];
    final awardsRaw = raw['awards'];
    final awards = awardsRaw is List
        ? _decodeList(awardsRaw, AwardRecord.fromJson)
        : <AwardRecord>[];
    final changeOrdersRaw = raw['changeOrders'];
    final changeOrders = changeOrdersRaw is List
        ? _decodeList(changeOrdersRaw, ChangeOrder.fromJson)
        : <ChangeOrder>[];

    final activeRaw = raw['activeProjectId'];
    final activeProjectId = activeRaw is String &&
            projects.any((p) => p.id == activeRaw)
        ? activeRaw
        : (projects.isEmpty ? null : projects.first.id);

    return ProjectWorkspaceSnapshot(
      schemaVersion: version,
      savedAt: savedAt,
      activeProjectId: activeProjectId,
      projects: projects,
      rooms: rooms,
      jobs: jobs,
      milestones: milestones,
      quotations: quotations,
      payments: payments,
      shoppingItems: shoppingItems,
      settings: ProjectSettings.fromJson(raw['settings']),
      pendingChanges: pendingChanges,
      scheduleHistory: scheduleHistory,
      awards: awards,
      changeOrders: changeOrders,
    );
  }

  static List<T> _decodeList<T>(
    List<dynamic> rawList,
    T? Function(Object?) decoder,
  ) {
    final result = <T>[];
    for (final item in rawList) {
      final decoded = decoder(item);
      if (decoded != null) {
        result.add(decoded);
      }
    }
    return result;
  }
}
