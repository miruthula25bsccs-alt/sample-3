import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/project_controller.dart';
import '../widgets/summary_ui.dart';

/// Directory screen opened from the compact bottom navigation "More" tab.
class MoreScreen extends StatelessWidget {
  const MoreScreen({
    super.key,
    required this.projectController,
    required this.onNavigate,
    required this.onOpenCalculator,
    required this.onOpenHistory,
    required this.onOpenGuide,
    required this.onOpenAccount,
  });

  final ProjectController projectController;
  final ValueChanged<AppSection> onNavigate;
  final VoidCallback onOpenCalculator;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenGuide;
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final summary = projectController.summary;

    const sections = <AppSection>[
      AppSection.projects,
      AppSection.quotation,
      AppSection.payments,
      AppSection.shopping,
      AppSection.reports,
      AppSection.settings,
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        const SectionHeader(title: 'Planning & Finance'),
        const SizedBox(height: 8),
        SectionCard(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(
            children: [
              for (var i = 0; i < sections.length; i++) ...[
                ListTile(
                  key: ValueKey('more_nav_${sections[i].name}'),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(sections[i].icon, color: colors.primary),
                  ),
                  title: Text(
                    sections[i].label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    sections[i] == AppSection.projects
                        ? '${projectController.projects.length} project(s)'
                        : sections[i] == AppSection.quotation
                            ? '${summary.pendingQuotations} pending approval'
                            : sections[i] == AppSection.shopping
                                ? '${summary.purchasedShoppingCount}/${summary.totalShoppingCount} items purchased'
                                : sections[i].subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => onNavigate(sections[i]),
                ),
                if (i < sections.length - 1) const Divider(height: 1),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        const SectionHeader(title: 'RainWater Tools'),
        const SizedBox(height: 8),
        SectionCard(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.calculate_outlined),
                title: const Text('Rainwater Calculator'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: onOpenCalculator,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.history_outlined),
                title: const Text('Calculation History'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: onOpenHistory,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('Harvesting Guide'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: onOpenGuide,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: const Text('Account & Session'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: onOpenAccount,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
