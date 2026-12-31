import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../providers/auth_controller.dart';
import '../providers/project_controller.dart';
import '../screens/calculator_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/global_search_screen.dart';
import '../screens/guide_screen.dart';
import '../screens/history_screen.dart';
import '../screens/jobs_screen.dart';
import '../screens/more_screen.dart';
import '../screens/payments_screen.dart';
import '../screens/projects_screen.dart';
import '../screens/quotation_screen.dart';
import '../screens/reports_screen.dart';
import '../screens/rooms_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/shopping_screen.dart';
import '../screens/timeline_screen.dart';

/// Adaptive Material 3 navigation shell hosting all 9 project sections plus
/// existing RainWater tools, account access, and logout.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.authController,
    required this.projectController,
    required this.onOpenAccount,
    required this.onLogout,
  });

  final AuthController authController;
  final ProjectController projectController;
  final VoidCallback onOpenAccount;
  final Future<void> Function() onLogout;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const double _wideBreakpoint = 960;

  AppSection _activeSection = AppSection.dashboard;
  bool _showingMore = false;

  void _selectSection(AppSection section) {
    setState(() {
      _activeSection = section;
      _showingMore = false;
    });
  }

  void _openMore() {
    setState(() => _showingMore = true);
  }

  void _pushTool(Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  int get _bottomBarIndex {
    if (_showingMore) return 4;
    return switch (_activeSection) {
      AppSection.dashboard => 0,
      AppSection.rooms => 1,
      AppSection.jobs => 2,
      AppSection.timeline => 3,
      _ => 4,
    };
  }

  void _onBottomNavSelected(int index) {
    switch (index) {
      case 0:
        _selectSection(AppSection.dashboard);
      case 1:
        _selectSection(AppSection.rooms);
      case 2:
        _selectSection(AppSection.jobs);
      case 3:
        _selectSection(AppSection.timeline);
      case 4:
        _openMore();
    }
  }

  Widget _buildActiveBody(BuildContext context) {
    final controller = widget.projectController;
    final username = widget.authController.currentUser?.username;

    if (_showingMore) {
      return MoreScreen(
        key: const ValueKey('section_more'),
        projectController: controller,
        onNavigate: _selectSection,
        onOpenCalculator: () => _pushTool(const CalculatorScreen()),
        onOpenHistory: () => _pushTool(const HistoryScreen()),
        onOpenGuide: () => _pushTool(const GuideScreen()),
        onOpenAccount: widget.onOpenAccount,
      );
    }

    return switch (_activeSection) {
      AppSection.dashboard => DashboardScreen(
          key: const ValueKey('section_dashboard'),
          showHeader: false,
          projectController: controller,
          username: username,
          onNavigate: _selectSection,
          onCalculate: () => _pushTool(const CalculatorScreen()),
          onOpenHistory: () => _pushTool(const HistoryScreen()),
          onOpenGuide: () => _pushTool(const GuideScreen()),
        ),
      AppSection.projects => ProjectsScreen(
          key: const ValueKey('section_projects'),
          projectController: controller,
        ),
      AppSection.rooms => RoomsScreen(
          key: const ValueKey('section_rooms'),
          projectController: controller,
          onOpenJobs: () => _selectSection(AppSection.jobs),
        ),
      AppSection.jobs => JobsScreen(
          key: const ValueKey('section_jobs'),
          projectController: controller,
        ),
      AppSection.timeline => TimelineScreen(
          key: const ValueKey('section_timeline'),
          projectController: controller,
        ),
      AppSection.quotation => QuotationScreen(
          key: const ValueKey('section_quotation'),
          projectController: controller,
        ),
      AppSection.payments => PaymentsScreen(
          key: const ValueKey('section_payments'),
          projectController: controller,
        ),
      AppSection.shopping => ShoppingScreen(
          key: const ValueKey('section_shopping'),
          projectController: controller,
        ),
      AppSection.reports => ReportsScreen(
          key: const ValueKey('section_reports'),
          projectController: controller,
        ),
      AppSection.settings => SettingsScreen(
          key: const ValueKey('section_settings'),
          projectController: controller,
          username: username,
          onOpenAccount: widget.onOpenAccount,
          onLogout: widget.onLogout,
          onOpenCalculator: () => _pushTool(const CalculatorScreen()),
          onOpenHistory: () => _pushTool(const HistoryScreen()),
          onOpenGuide: () => _pushTool(const GuideScreen()),
        ),
    };
  }

  Widget _buildDrawerContent(
    BuildContext context, {
    required bool closeOnSelect,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final username = widget.authController.currentUser?.username;
    final selectedIndex = _showingMore ? null : _activeSection.index;

    void handleSelect(int index) {
      final section = AppSection.values[index];
      _selectSection(section);
      if (closeOnSelect) {
        Navigator.of(context).pop();
      }
    }

    return NavigationDrawer(
      selectedIndex: selectedIndex,
      onDestinationSelected: handleSelect,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 16, 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [colors.primary, colors.tertiary],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.water_drop_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RainWater',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      username != null ? '@$username' : 'Project planner',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 16, 6),
          child: Text('Workspace'),
        ),
        for (final section in AppSection.values)
          NavigationDrawerDestination(
            icon: Icon(section.icon),
            selectedIcon: Icon(section.selectedIcon),
            label: Text(section.label),
          ),
        const Divider(indent: 16, endIndent: 16, height: 24),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 16, 6),
          child: Text(
            'RainWater Tools',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.calculate_outlined),
          title: const Text('Calculator'),
          onTap: () {
            if (closeOnSelect) Navigator.of(context).pop();
            _pushTool(const CalculatorScreen());
          },
        ),
        ListTile(
          leading: const Icon(Icons.history_outlined),
          title: const Text('History'),
          onTap: () {
            if (closeOnSelect) Navigator.of(context).pop();
            _pushTool(const HistoryScreen());
          },
        ),
        ListTile(
          leading: const Icon(Icons.menu_book_outlined),
          title: const Text('Guide'),
          onTap: () {
            if (closeOnSelect) Navigator.of(context).pop();
            _pushTool(const GuideScreen());
          },
        ),
        const Divider(indent: 16, endIndent: 16, height: 24),
        ListTile(
          leading: const Icon(Icons.account_circle_outlined),
          title: const Text('Account & Session'),
          onTap: () {
            if (closeOnSelect) Navigator.of(context).pop();
            widget.onOpenAccount();
          },
        ),
        ListTile(
          leading: Icon(Icons.logout_rounded, color: colors.error),
          title: Text('Sign out', style: TextStyle(color: colors.error)),
          onTap: () {
            if (closeOnSelect) Navigator.of(context).pop();
            widget.onLogout();
          },
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPop = _activeSection == AppSection.dashboard && !_showingMore;
    final title = _showingMore ? 'More Modules' : _activeSection.title;

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !canPop) {
          _selectSection(AppSection.dashboard);
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= _wideBreakpoint;

          return Scaffold(
            key: const ValueKey('dashboard_shell'),
            appBar: AppBar(
              title: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              actions: [
                IconButton(
                  key: const ValueKey('global_search_button'),
                  tooltip: 'Global search & export',
                  onPressed: () => _pushTool(
                    GlobalSearchScreen(
                      projectController: widget.projectController,
                      onNavigateSection: _selectSection,
                    ),
                  ),
                  icon: const Icon(Icons.search_rounded),
                ),
                IconButton(
                  key: const ValueKey('dashboard_account_button'),
                  tooltip: 'Account & session',
                  onPressed: widget.onOpenAccount,
                  icon: const Icon(Icons.account_circle_outlined),
                ),
                IconButton(
                  key: const ValueKey('dashboard_logout_button'),
                  tooltip: 'Sign out',
                  onPressed: widget.onLogout,
                  icon: const Icon(Icons.logout_rounded),
                ),
              ],
            ),
            drawer: isWide
                ? null
                : _buildDrawerContent(context, closeOnSelect: true),
            body: ListenableBuilder(
              listenable: widget.projectController,
              builder: (context, _) {
                final body = AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: _buildActiveBody(context),
                );

                if (!isWide) return body;

                return Row(
                  children: [
                    SizedBox(
                      width: 280,
                      child: _buildDrawerContent(context, closeOnSelect: false),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: body),
                  ],
                );
              },
            ),
            bottomNavigationBar: isWide
                ? null
                : NavigationBar(
                    key: const ValueKey('bottom_nav_bar'),
                    selectedIndex: _bottomBarIndex,
                    onDestinationSelected: _onBottomNavSelected,
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.dashboard_outlined),
                        selectedIcon: Icon(Icons.dashboard_rounded),
                        label: 'Dashboard',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.meeting_room_outlined),
                        selectedIcon: Icon(Icons.meeting_room_rounded),
                        label: 'Rooms',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.handyman_outlined),
                        selectedIcon: Icon(Icons.handyman_rounded),
                        label: 'Jobs',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.timeline_outlined),
                        selectedIcon: Icon(Icons.timeline_rounded),
                        label: 'Timeline',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.apps_outlined),
                        selectedIcon: Icon(Icons.apps_rounded),
                        label: 'More',
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}
