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

  String get jobName => title;
  String get contractor => assignee;
  double get budget => estimatedCost;
  bool get isDone => status == JobStatus.done;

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
    );
  }
}

enum MilestoneStatus { upcoming, active, completed }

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
  });

  final String id;
  final String title;
  final String phase;
  final String dateRange;
  final String owner;
  final MilestoneStatus status;
  final double progress;
  final String summary;

  TimelineMilestone copyWith({
    MilestoneStatus? status,
    double? progress,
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

    return TimelineMilestone(
      id: id,
      title: title,
      phase: phase,
      dateRange: dateRange,
      owner: owner,
      status: status,
      progress: progressRaw.toDouble().clamp(0.0, 1.0),
      summary: summary,
    );
  }
}

enum QuotationStatus { draft, pending, approved, declined }

class QuotationItem {
  const QuotationItem({
    required this.id,
    required this.reference,
    required this.vendor,
    required this.scope,
    required this.amount,
    required this.status,
    required this.validUntil,
    required this.lineItems,
  });

  final String id;
  final String reference;
  final String vendor;
  final String scope;
  final double amount;
  final QuotationStatus status;
  final String validUntil;
  final List<String> lineItems;

  QuotationItem copyWith({QuotationStatus? status}) {
    return QuotationItem(
      id: id,
      reference: reference,
      vendor: vendor,
      scope: scope,
      amount: amount,
      status: status ?? this.status,
      validUntil: validUntil,
      lineItems: lineItems,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'reference': reference,
        'vendor': vendor,
        'scope': scope,
        'amount': amount,
        'status': status.name,
        'validUntil': validUntil,
        'lineItems': lineItems,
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

    return QuotationItem(
      id: id,
      reference: reference,
      vendor: vendor,
      scope: scope,
      amount: amountRaw.toDouble(),
      status: status,
      validUntil: validUntil,
      lineItems: lineItems,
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
