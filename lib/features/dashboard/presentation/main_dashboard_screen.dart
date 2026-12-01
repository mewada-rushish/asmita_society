import 'package:flutter/material.dart';

import '../../../core/widgets/asmita_bottom_nav_bar.dart'; 
import '../../../core/widgets/asmita_animated_indexed_stack.dart';
import '../widgets/asmita_walkthrough_sheet.dart';
import '../../menu/presentation/screens/menu_screen.dart'; 
import '../../community/presentation/screens/community_screen.dart';
import '../../community/presentation/screens/all_notices_screen.dart';
import '../../visitor_management/presentation/screens/visitor_history_screen.dart';
import '../../services/presentation/screens/services_screen.dart';
import 'screens/view_more_screen.dart';
import 'views/owner_dashboard_view.dart';
import 'views/tenant_dashboard_view.dart';
import 'views/guard_dashboard_view.dart';
import 'views/director_dashboard_view.dart';
import 'views/employee_dashboard_view.dart';
import 'views/receptionist_dashboard_view.dart';
import 'views/facility_staff_dashboard_view.dart';
import 'screens/guard_history_screen.dart';
import 'screens/guard_checked_in_screen.dart';
import 'screens/industrial_visits_screen.dart';
import 'screens/industrial_directory_screen.dart';
import '../../visitor_management/presentation/screens/guard_qr_scanner_screen.dart';
import '../../visitor_management/presentation/screens/department_delegation_screen.dart';
import 'package:asmita_society/features/services/presentation/screens/daily_help_screen.dart';
import 'screens/search_screen.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/property_role_resolver.dart';
import 'package:asmita_society/features/auth/bloc/auth_bloc.dart';
import 'package:asmita_society/features/auth/bloc/auth_state.dart';
import 'package:asmita_society/features/auth/bloc/auth_event.dart';
import 'package:asmita_society/features/services/bloc/daily_help_bloc.dart';
import 'package:asmita_society/features/services/bloc/daily_help_event.dart';
import 'package:asmita_society/features/services/data/repositories/daily_help_repository.dart';
import '../../../core/di/injection_container.dart' as di;
import '../../visitor_management/bloc/industrial_visit_bloc.dart';
import '../../visitor_management/data/repositories/industrial_visit_repository.dart';
import '../../../core/services/property_config_service.dart';
import 'package:asmita_society/core/services/permission_manager_service.dart';

class MainDashboardScreen extends StatefulWidget {
  final String userRole;

  const MainDashboardScreen({super.key, required this.userRole});

  @override
  State<MainDashboardScreen> createState() => _MainDashboardScreenState();
}

class _MainDashboardScreenState extends State<MainDashboardScreen> {
  int _currentIndex = 0;
  String _visitsInitialFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    _loadPropertyConfig();
    try {
      context.read<AuthBloc>().add(const AuthRefreshProfileRequested());
    } catch (_) {}
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final authState = context.read<AuthBloc>().state;
      await PermissionManagerService.showPermissionSetupDialog(context);
      if (!mounted) return;
      final activeRole = widget.userRole.isNotEmpty
          ? widget.userRole
          : (authState is AuthAuthenticated ? authState.sessionRole : 'resident');
      if (!activeRole.toLowerCase().contains('receptionist')) {
        await AsmitaWalkthrough.showIfFirstTime(context, role: activeRole);
      }
    });
  }

  Future<void> _loadPropertyConfig() async {
    final authState = context.read<AuthBloc>().state;
    int societyId = 1;
    if (authState is AuthAuthenticated) {
      societyId = authState.user.societyId ?? 1;
    }
    try {
      await di.sl<PropertyConfigService>().loadConfigForSociety(societyId);
    } catch (_) {}
  }

  void _navigateToSearch() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AsmitaSearchScreen(
          onBack: () => Navigator.pop(context),
          onQuickRedirect: (targetIndex) {
            Navigator.pop(context);
            setState(() {
              _currentIndex = targetIndex;
            });
          },
        ),
      ),
    );
  }

  void _navigateToDailyHelp() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider(
          create: (context) => DailyHelpBloc(
            repository: DailyHelpRepository(),
            authBloc: context.read<AuthBloc>(),
          )..add(const FetchDailyHelp()),
          child: DailyHelpScreen(
            onNavigateToSearch: () {
              Navigator.pop(context);
              _navigateToSearch();
            },
            onNavigateToCommunity: () {
              Navigator.pop(context);
              setState(() => _currentIndex = 2);
            },
            onNavigateToTab: (index) {
              Navigator.pop(context);
              setState(() => _currentIndex = index);
            },
          ),
        ),
      ),
    );
  }

  void _navigateToAllNotices() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AllNoticesScreen(
          onNavigateToSearch: () {
            Navigator.pop(context);
            _navigateToSearch();
          },
          onNavigateToCommunity: () {
            Navigator.pop(context);
            setState(() => _currentIndex = 2);
          },
          onNavigateToTab: (index) {
            Navigator.pop(context);
            setState(() => _currentIndex = index);
          },
        ),
      ),
    );
  }

  // Dynamically builds the view list cleanly to keep callback bindings alive on state mutations
  List<Widget> _buildScreens([String? activeRole]) {
    final role = activeRole ?? widget.userRole;
    final authState = context.read<AuthBloc>().state;
    final currentUser = authState is AuthAuthenticated ? authState.user : null;
    final isIndustrial = PropertyRoleResolver.isIndustrialContext(currentUser, propertyType: currentUser?.propertyType);
    final normalized = PropertyRoleResolver.normalizeRole(
      role,
      scope: currentUser?.roleScope,
      power: currentUser?.rolePower,
      isIndustrial: isIndustrial,
    );
    final isResidential = !isIndustrial && (normalized == 'owner' || normalized == 'tenant');
    return [
      _resolveRoleBasedHomeView(role, isIndustrial: isIndustrial), // Index 0: Home view
      isResidential
          ? ServicesScreen( // Index 1: Services Grid
              onNavigateToSearch: _navigateToSearch,
              onNavigateToCommunity: () => setState(() => _currentIndex = 2),
            )
          : _wrapWithIndustrialBloc(
              context,
              IndustrialVisitsScreen(
                key: ValueKey('visits_$_visitsInitialFilter'),
                initialFilter: _visitsInitialFilter,
                isActive: _currentIndex == 1,
                onBack: () => setState(() => _currentIndex = 0),
              ),
            ),
      isResidential
          ? CommunityScreen( // Index 2: Society Chat
              onNavigateToSearch: _navigateToSearch,
              onNavigateToCommunity: () => setState(() => _currentIndex = 2),
            )
          : IndustrialDirectoryScreen(
              isActive: _currentIndex == 2,
              onBack: () => setState(() => _currentIndex = 0),
            ),
      _resolveRoleBasedHistoryView(role, isIndustrial: isIndustrial), // Index 3: Gate Records (History)
      MenuScreen(
        userRole: role,
        onNavigateToTab: (index) {
          setState(() => _currentIndex = index);
        },
      ),      // Index 4: Profile Settings
      _resolveRoleBasedQrScanner(role, isIndustrial: isIndustrial), // Index 5: QR Scanner
      _resolveRoleBasedCheckedInView(role, isIndustrial: isIndustrial), // Index 6: Checked In (Guard/Receptionist only)
    ];
  }

  Widget _resolveRoleBasedCheckedInView(String role, {bool isIndustrial = false}) {
    final authState = context.read<AuthBloc>().state;
    final currentUser = authState is AuthAuthenticated ? authState.user : null;
    final normalized = PropertyRoleResolver.normalizeRole(
      role,
      scope: currentUser?.roleScope,
      power: currentUser?.rolePower,
      isIndustrial: isIndustrial,
    );
    if (normalized == 'guard') {
      return const GuardCheckedInScreen();
    }
    return const SizedBox.shrink();
  }

  Widget _resolveRoleBasedHomeView(String role, {bool isIndustrial = false}) {
    final authState = context.read<AuthBloc>().state;
    final currentUser = authState is AuthAuthenticated ? authState.user : null;
    final normalized = PropertyRoleResolver.normalizeRole(
      role,
      scope: currentUser?.roleScope,
      power: currentUser?.rolePower,
      isIndustrial: isIndustrial,
    );
    switch (normalized) {
      case 'owner':
        return OwnerDashboardView(
          onNavigateToTab: (index) => setState(() => _currentIndex = index),
          onNavigateToCommunity: () {
            setState(() {
              _currentIndex = 2; // Society Chat
            });
          },
          onNavigateToHistory: () {
            setState(() {
              _currentIndex = 3; // Gate Records
            });
          },
          onNavigateToViewMore: () {
            showViewMoreSheet(context, onNavigationItemSelected: (index) {
              setState(() => _currentIndex = index);
            }, onNavigateToPosts: _navigateToAllNotices);
          },
          onNavigateToServices: () {
            setState(() {
              _currentIndex = 1; // FIXED: Natively switches view canvas to Services (Index 1)
            });
          },
          onNavigateToDailyHelp: _navigateToDailyHelp,
          onNavigateToAllNotices: _navigateToAllNotices,
          onNavigateToSearch: _navigateToSearch,
        );
      case 'tenant':
        return TenantDashboardView(
          onNavigateToTab: (index) => setState(() => _currentIndex = index),
          onNavigateToCommunity: () {
            setState(() {
              _currentIndex = 2; // Society Chat
            });
          },
          onNavigateToHistory: () {
            setState(() {
              _currentIndex = 3; // Gate Records
            });
          },
          onNavigateToViewMore: () {
            setState(() {
              _currentIndex = 4; // View More/Menu
            });
          },
          onNavigateToServices: () => setState(() => _currentIndex = 1),
          onNavigateToDailyHelp: _navigateToDailyHelp,
          onNavigateToAllNotices: _navigateToAllNotices,
          onNavigateToSearch: _navigateToSearch,
        );
      case 'guard':
        return _wrapWithIndustrialBloc(
          context,
          GuardDashboardView(
            onNavigateToMenu: () => setState(() => _currentIndex = 4),
            onNavigateToHistory: () => setState(() => _currentIndex = 3),
            onNavigateToScanner: () => setState(() => _currentIndex = 5),
          ),
        );
      case 'director':
        final directorAuthState = context.watch<AuthBloc>().state;
        final directorUser = directorAuthState is AuthAuthenticated ? directorAuthState.user : null;
        return _wrapWithIndustrialBloc(
          context,
          DirectorDashboardView(
            directorName: (directorUser != null && directorUser.fullName.isNotEmpty) ? directorUser.fullName : null,
            departmentName: directorUser?.departmentName,
            cabinNumber: (directorUser?.cabinCode != null && directorUser!.cabinCode.isNotEmpty) ? directorUser.cabinCode : null,
            deskNumber: (directorUser?.deskCode != null && directorUser!.deskCode.isNotEmpty) ? directorUser.deskCode : null,
            designation: directorUser?.designation,
            onNavigateToTab: (index) => setState(() => _currentIndex = index),
            onNavigateToVisitsWithFilter: (filter) {
              setState(() {
                _visitsInitialFilter = filter;
                _currentIndex = 1; // Switches to Visits & Passes tab
              });
            },
            onOpenDelegation: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DepartmentDelegationScreen(
                    departmentId: directorUser?.departmentId ?? 1,
                    departmentName: directorUser?.departmentName ?? 'Executive Suite',
                    initialIsDelegationEnabled: true,
                  ),
                ),
              );
            },
          ),
        );
      case 'employee':
        final authState = context.watch<AuthBloc>().state;
        final user = authState is AuthAuthenticated ? authState.user : null;
        final canDelegate = PropertyRoleResolver.canDelegate(
          user,
          designation: user?.designation,
        );
        return _wrapWithIndustrialBloc(
          context,
          EmployeeDashboardView(
            employeeName: (user != null && user.fullName.isNotEmpty) ? user.fullName : 'IT HOD',
            departmentName: user?.departmentName ?? '201 (IT)',
            cabinNumber: (user?.cabinCode != null && user!.cabinCode.isNotEmpty) ? user.cabinCode : 'CAB-IT-01',
            deskNumber: (user?.deskCode != null && user!.deskCode.isNotEmpty) ? user.deskCode : 'IT-DSK-01',
            designation: user?.designation ?? 'Head of Department (HOD)',
            isActive: user?.isActive ?? true,
            canDelegate: canDelegate,
            onNavigateToTab: (index) => setState(() => _currentIndex = index),
            onOpenDelegation: () async {
              bool? isInitiallyActive;
              try {
                if (Hive.isBoxOpen('app_cache')) {
                  final cached = Hive.box('app_cache').get('active_delegation_cache');
                  if (cached is Map) {
                    isInitiallyActive = cached['is_enabled'] == true;
                  }
                }
              } catch (_) {}
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DepartmentDelegationScreen(
                    departmentId: user?.departmentId,
                    departmentName: user?.departmentName,
                    initialIsDelegationEnabled: isInitiallyActive,
                  ),
                ),
              );
            },
          ),
        );
      case 'receptionist':
        return _wrapWithIndustrialBloc(context, ReceptionistDashboardView(onNavigateToTab: (index) => setState(() => _currentIndex = index)));
      case 'facility':
        return _wrapWithIndustrialBloc(context, const FacilityStaffDashboardView());
      default:
        return Center(child: Text('Role Architecture: $role'));
    }
  }

  Widget _wrapWithIndustrialBloc(BuildContext context, Widget child) {
    di.registerIndustrialDependencies();
    try {
      context.read<IndustrialVisitBloc>();
      return child;
    } catch (_) {
      return BlocProvider<IndustrialVisitBloc>(
        create: (_) => IndustrialVisitBloc(
          repository: di.sl<IndustrialVisitRepository>(),
        ),
        child: child,
      );
    }
  }


  Widget _resolveRoleBasedQrScanner(String role, {bool isIndustrial = false}) {
    final authState = context.read<AuthBloc>().state;
    final currentUser = authState is AuthAuthenticated ? authState.user : null;
    final normalized = PropertyRoleResolver.normalizeRole(
      role,
      scope: currentUser?.roleScope,
      power: currentUser?.rolePower,
      isIndustrial: isIndustrial,
    );
    if (normalized == 'guard') {
      return GuardQrScannerScreen(
        isActive: _currentIndex == 5,
        onScanComplete: () => setState(() => _currentIndex = 0),
        onBack: () => setState(() => _currentIndex = 0),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _resolveRoleBasedHistoryView(String role, {bool isIndustrial = false}) {
    final authState = context.read<AuthBloc>().state;
    final currentUser = authState is AuthAuthenticated ? authState.user : null;
    final normalized = PropertyRoleResolver.normalizeRole(
      role,
      scope: currentUser?.roleScope,
      power: currentUser?.rolePower,
      isIndustrial: isIndustrial,
    );
    if (normalized == 'guard') {
      return const GuardHistoryScreen();
    }
    return VisitorHistoryScreen(onBack: () => setState(() => _currentIndex = 0));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        String activeRole = widget.userRole.isNotEmpty
            ? widget.userRole
            : (state is AuthAuthenticated ? state.sessionRole : 'resident');

        return Scaffold(
          extendBody: true,
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: AsmitaAnimatedIndexedStack(
            index: _currentIndex,
            children: _buildScreens(activeRole),
          ),
          bottomNavigationBar: AsmitaBottomNavBar(
            currentIndex: _currentIndex,
            userRole: activeRole,
            onTap: (index) {
              setState(() => _currentIndex = index);
            },
          ),
        );
      }
    );
  }
}