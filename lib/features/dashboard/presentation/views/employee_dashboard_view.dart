import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive/hive.dart';

import '../../../../core/constants/design_system.dart';
import '../../../../core/widgets/app_skeleton.dart';
import '../../../../core/widgets/app_refresh.dart';
import '../../../../core/widgets/asmita_bottom_sheet.dart';
import '../../../../core/widgets/asmita_primary_header.dart';
import '../../../../core/widgets/asmita_toast.dart';
import '../../../../core/widgets/asmita_visitor_card.dart';
import '../../../../core/widgets/asmita_employee_card.dart';
import '../../../../core/widgets/asmita_coach_mark.dart';
import '../../../auth/bloc/auth_bloc.dart';
import '../../../auth/bloc/auth_state.dart';
import '../../../auth/data/models/user_model.dart';
import '../../../services/presentation/widgets/asmita_facility_booking_wizard.dart';
import '../../../services/data/models/amenity_model.dart';
import '../../../visitor_management/bloc/visitor_bloc.dart';
import '../../../visitor_management/bloc/visitor_event.dart';
import '../../../visitor_management/bloc/industrial_visit_bloc.dart';
import '../../../visitor_management/bloc/industrial_visit_event.dart';
import '../../../visitor_management/bloc/industrial_visit_state.dart';
import '../../../visitor_management/data/models/industrial_visit_model.dart';
import '../../../visitor_management/presentation/widgets/delivery_action_sheet.dart';
import '../../../../core/config/env_config.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/security/secure_storage_service.dart';
import '../../widgets/asmita_pre_approve_wizard.dart';
import '../../widgets/bbps_bill_payments_sheet.dart';
import '../../widgets/asmita_hotline_sheet.dart';
import '../../../visitor_management/presentation/screens/employee_gate_attendance_scanner_screen.dart';
import '../../../hr/presentation/screens/hr_hub_screen.dart';
export '../../widgets/bbps_bill_payments_sheet.dart';

/// Team Lead & HOD Role Dashboard:
/// - Real-time approval feed for assigned / department visitors
/// - Dynamic Cabin, Desk, and Department location badges
/// - Executive Delegation management & active status indicator
/// - Live operational metrics (Pending, On-Site, Expected, All)
/// - Multi-tab visitor management with search and instant filter
/// - 1-tap Host Acknowledgment, Pass Generation & Decision actions
class EmployeeDashboardView extends StatefulWidget {
  final String employeeName;
  final String departmentName;
  final String cabinNumber;
  final String deskNumber;
  final String designation;
  final bool isActive;
  final bool? canDelegate;
  final List<IndustrialVisitModel>? visits;
  final FutureOr<void> Function()? onOpenDelegation;
  final Function(int visitId, String action)? onDecideVisit;
  final Function(int visitId)? onAcknowledgeVisit;
  final ValueChanged<int>? onNavigateToTab;

  const EmployeeDashboardView({
    super.key,
    this.employeeName = 'IT HOD',
    this.departmentName = 'IT',
    this.cabinNumber = 'CAB-IT-01',
    this.deskNumber = 'IT-DSK-01',
    this.designation = 'Head of Department (HOD)',
    this.isActive = true,
    this.canDelegate,
    this.visits,
    this.onOpenDelegation,
    this.onDecideVisit,
    this.onAcknowledgeVisit,
    this.onNavigateToTab,
  });

  @override
  State<EmployeeDashboardView> createState() => _EmployeeDashboardViewState();
}

class _EmployeeDashboardViewState extends State<EmployeeDashboardView> {
  int _selectedTab = 0; // 0: All, 1: Pending, 2: Expected, 3: On-Site
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _showSearchBar = false;
  String? _activeDelegateName;
  Timer? _autoSyncTimer;
  bool _isCheckedIn = false;
  bool _hasTriggeredTour = false;

  final GlobalKey _heroCardKey = GlobalKey();
  final GlobalKey _hrHubKey = GlobalKey();
  final GlobalKey _qaPreApproveKey = GlobalKey();
  final GlobalKey _qaMeetingsKey = GlobalKey();
  final GlobalKey _qaScannerKey = GlobalKey();
  final GlobalKey _qaPayBillsKey = GlobalKey();
  final GlobalKey _kpiRowKey = GlobalKey();
  final GlobalKey _firstVisitorCardKey = GlobalKey();
  bool _hasTriggeredVisitorCardTour = false;

  Future<void> _showEmployeeCoachMark() async {
    await Future.delayed(const Duration(milliseconds: 350));
    if (!mounted || _hasTriggeredTour) return;
    if (widget.visits == null) {
      try {
        final visitStatus = context.read<IndustrialVisitBloc>().state.status;
        if (visitStatus == IndustrialVisitBlocStatus.initial ||
            visitStatus == IndustrialVisitBlocStatus.loading) {
          return;
        }
      } catch (_) {}
    }
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return;
    if (_heroCardKey.currentContext == null) return;
    _hasTriggeredTour = true;
    AsmitaCoachMark.showIfFirstTime(
      context,
      storageKey: 'has_seen_coach_mark_employee_dashboard',
      userId: authState.user.userId,
      steps: [
        AsmitaCoachMarkStep(
          targetKey: _heroCardKey,
          title: 'Your Employee ID',
          description:
              'View your department, cabin, desk location, and live gate check-in status.',
        ),
        if (_isHrUser)
          AsmitaCoachMarkStep(
            targetKey: _hrHubKey,
            title: 'HR Hub',
            description:
                'Manage attendance logs, employee invites, seating, and campus notices.',
          ),
        AsmitaCoachMarkStep(
          targetKey: _qaPreApproveKey,
          title: 'Pre-Approve',
          description:
              'Pre-approve expected visitors and generate instant entry passes.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _qaMeetingsKey,
          title: 'Meetings',
          description:
              'Book conference and meeting rooms across the campus.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _qaScannerKey,
          title: 'QR Scanner',
          description:
              'Scan gate QR codes for fast employee attendance check-in and check-out.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _qaPayBillsKey,
          title: 'Pay Bills',
          description: 'Access utility and society bill payments in one tap.',
        ),
      ],
    );
    if (mounted && _firstVisitorCardKey.currentContext != null) {
      await _showVisitorCardCoachMark();
    }
  }

  Future<void> _showVisitorCardCoachMark() async {
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted ||
        _hasTriggeredVisitorCardTour ||
        AsmitaCoachMark.isShowing ||
        _firstVisitorCardKey.currentContext == null) {
      return;
    }
    _hasTriggeredVisitorCardTour = true;
    await AsmitaCoachMark.showIfFirstTime(
      context,
      storageKey: 'has_seen_coach_mark_visitor_card',
      steps: [
        AsmitaCoachMarkStep(
          targetKey: _firstVisitorCardKey,
          title: 'Visitor Card',
          description:
              'Tap any visitor card to open the full pass, view details, or approve, deny, and manage entry.',
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    _loadAttendanceStatus();
    if (widget.visits == null) {
      _fetchDelegationStatus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          final bloc = context.read<IndustrialVisitBloc>();
          bloc.add(const LoadIndustrialVisits());
          if (bloc.state.status != IndustrialVisitBlocStatus.initial &&
              bloc.state.status != IndustrialVisitBlocStatus.loading) {
            _showEmployeeCoachMark();
          }
        } catch (_) {}
      });

      // Periodic background sync so newly arrived walk-ins & decisions reflect silently without flashes
      _autoSyncTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        if (mounted) {
          try {
            if (context.read<AuthBloc>().state is! AuthAuthenticated) return;
            context.read<IndustrialVisitBloc>().add(
              const LoadIndustrialVisits(isSilent: true),
            );
            _loadAttendanceStatus();
          } catch (_) {}
        }
      });
    }
  }

  Future<void> _loadAttendanceStatus() async {
    try {
      int userId = 0;
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        userId = authState.user.userId;
        final roleDetails = authState.user.roleDetails;
        if (roleDetails != null) {
          final isOnDuty =
              roleDetails['is_on_duty'] == true ||
              roleDetails['duty_status'] == 'ON_DUTY' ||
              roleDetails['duty_status'] == 'IN';
          final lastMovementStr = roleDetails['last_movement_at'] as String?;
          if (isOnDuty && lastMovementStr != null) {
            final lastMov = DateTime.tryParse(lastMovementStr);
            if (lastMov != null) {
              final now = DateTime.now();
              if (lastMov.year == now.year &&
                  lastMov.month == now.month &&
                  lastMov.day == now.day) {
                if (mounted) setState(() => _isCheckedIn = true);
                return;
              }
            }
          }
        }
      }

      if (userId > 0 && Hive.isBoxOpen('app_cache')) {
        final record = Hive.box(
          'app_cache',
        ).get('employee_gate_attendance_$userId');
        if (record is Map && record['status'] == 'IN') {
          final tsStr = record['timestamp'] as String?;
          if (tsStr != null) {
            final ts = DateTime.tryParse(tsStr);
            if (ts != null) {
              final now = DateTime.now();
              final isToday =
                  ts.year == now.year &&
                  ts.month == now.month &&
                  ts.day == now.day;
              if (mounted) setState(() => _isCheckedIn = isToday);
              return;
            }
          }
        }
      }
      if (mounted) setState(() => _isCheckedIn = false);
    } catch (_) {
      if (mounted) setState(() => _isCheckedIn = false);
    }
  }

  Future<void> _fetchDelegationStatus() async {
    try {
      if (Platform.environment.containsKey('FLUTTER_TEST')) return;
      final dio = AsmitaDioClient(SecureStorageService()).dio;
      final res = await dio.get(EnvConfig.employeeDelegationStatus);
      if (res.statusCode == 200 && res.data['success'] == true) {
        final dData = res.data['data'] as Map<String, dynamic>?;
        final outgoing =
            (dData?['outgoingDelegation'] ?? dData?['activeOutgoing'])
                as Map<String, dynamic>?;

        if (mounted) {
          setState(() {
            if (outgoing != null) {
              final delegate = outgoing['delegate'] as Map<String, dynamic>?;
              _activeDelegateName =
                  delegate?['name'] as String? ??
                  delegate?['full_name'] as String? ??
                  outgoing['delegate_name'] as String? ??
                  'Colleague';
            } else if (_activeDelegateName != null) {
              _activeDelegateName = null;
            }
          });
        }
      }
    } catch (_) {}
  }

  void _openDelegationScreen() async {
    if (widget.onOpenDelegation != null) {
      await widget.onOpenDelegation!();
    }
    _fetchDelegationStatus();
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _handleDecide(BuildContext context, int visitId, String action) {
    if (widget.onDecideVisit != null) {
      widget.onDecideVisit!(visitId, action);
    } else {
      context.read<IndustrialVisitBloc>().add(
        DecideVisitEvent(visitId: visitId, action: action),
      );
    }
  }

  Future<void> _showPreApproveModal([BuildContext? ctx]) async {
    await AsmitaPreApproveWizard.showAsModalSheet(
      ctx ?? context,
      title: 'Pre-Approve Visitor',
    );

    if (!mounted) return;
    context.read<IndustrialVisitBloc>().add(const LoadIndustrialVisits());
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        context.read<VisitorBloc>().add(
          LoadMyHistory(residentId: authState.user.userId, isRefresh: true),
        );
      }
    } catch (_) {}
  }

  bool get _isHrUser {
    final dept = widget.departmentName.toLowerCase();
    final desig = widget.designation.toLowerCase();
    final desk = widget.deskNumber.toLowerCase();
    final name = widget.employeeName.toLowerCase();
    return dept == 'hr' ||
        dept.contains('human resource') ||
        RegExp(r'\bhr\b').hasMatch(dept) ||
        RegExp(r'\bhr\b').hasMatch(desig) ||
        desig.contains('human resource') ||
        desk.startsWith('hr-') ||
        RegExp(r'\bhr\b').hasMatch(name);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.visits != null) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: _buildScrollBody(context, widget.visits!, isLoading: false),
        ),
      );
    }

    return BlocConsumer<IndustrialVisitBloc, IndustrialVisitState>(
      listener: (context, state) {
        if (state.status != IndustrialVisitBlocStatus.loading &&
            state.status != IndustrialVisitBlocStatus.initial &&
            !_hasTriggeredTour) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _showEmployeeCoachMark();
          });
        }
        if (state.status == IndustrialVisitBlocStatus.actionSuccess &&
            state.successMessage != null) {
          AsmitaToast.show(
            context,
            message: state.successMessage!,
            type: AsmitaToastType.success,
          );
        } else if (state.status == IndustrialVisitBlocStatus.error &&
            state.errorMessage != null) {
          AsmitaToast.show(
            context,
            message: state.errorMessage!,
            type: AsmitaToastType.error,
          );
        }
      },
      builder: (context, state) {
        final isLoading = state.status == IndustrialVisitBlocStatus.loading;

        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: Column(
            children: [
              AsmitaPrimaryHeader(
                allowPropertySwitching: false,
                onHotlinePressed: () => _showSecurityModal(context),
                onSearchPressed: () {
                  setState(() {
                    _showSearchBar = !_showSearchBar;
                    if (!_showSearchBar) {
                      _searchController.clear();
                      _searchQuery = '';
                    }
                  });
                },
              ),
              Expanded(
                child: isLoading
                    ? _buildEmployeeSkeleton(context)
                    : _buildScrollBody(
                        context,
                        state.visits,
                        isLoading:
                            state.status == IndustrialVisitBlocStatus.loading,
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmployeeSkeleton(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AsmitaSkeleton(
      isLoading: true,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 180),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Employee ID Hero Card Skeleton
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isDark ? AsmitaPalette.surfaceDark : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark
                      ? AsmitaPalette.borderGreyDark
                      : const Color(0xFFE2E8F0),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? Colors.black.withValues(alpha: 0.35)
                        : const Color(0xFF0F172A).withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      AsmitaSkeleton.circle(size: 56),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AsmitaSkeleton.text(
                              width: 140,
                              height: 16,
                              borderRadius: 4,
                            ),
                            const SizedBox(height: 6),
                            AsmitaSkeleton.pill(width: 85, height: 20),
                            const SizedBox(height: 6),
                            AsmitaSkeleton.text(
                              width: 110,
                              height: 12,
                              borderRadius: 3,
                            ),
                          ],
                        ),
                      ),
                      AsmitaSkeleton.bone(
                        width: 56,
                        height: 56,
                        borderRadius: 10,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Divider(
                    color: isDark
                        ? AsmitaPalette.borderGreyDark
                        : Colors.grey.withValues(alpha: 0.15),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      AsmitaSkeleton.pill(width: 100, height: 24),
                      AsmitaSkeleton.pill(width: 70, height: 24),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 2. 4 Quick Actions Grid
            Row(
              children: List.generate(
                4,
                (index) => Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: index < 3 ? 8.0 : 0),
                    child: Column(
                      children: [
                        AsmitaSkeleton.bone(
                          width: 56,
                          height: 56,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        const SizedBox(height: 6),
                        AsmitaSkeleton.text(
                          width: 48,
                          height: 11,
                          borderRadius: 3,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 3. Operational KPI Metrics (2x2 Grid)
            Column(
              children: [
                Row(
                  children: [
                    Expanded(child: _buildMetricTileSkeleton(isDark)),
                    const SizedBox(width: 10),
                    Expanded(child: _buildMetricTileSkeleton(isDark)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _buildMetricTileSkeleton(isDark)),
                    const SizedBox(width: 10),
                    Expanded(child: _buildMetricTileSkeleton(isDark)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),

            // 4. Visitor Card skeletons
            ...List.generate(
              2,
              (index) => AsmitaSkeleton.visitorCard(
                showActions: true,
                margin: const EdgeInsets.only(bottom: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricTileSkeleton(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.35)
                : const Color(0xFF0F172A).withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AsmitaSkeleton.bone(
                width: 31,
                height: 31,
                borderRadius: BorderRadius.circular(10),
              ),
              AsmitaSkeleton.text(width: 28, height: 21, borderRadius: 4),
            ],
          ),
          const SizedBox(height: 10),
          AsmitaSkeleton.text(width: 65, height: 13, borderRadius: 3),
          const SizedBox(height: 4),
          AsmitaSkeleton.text(width: 90, height: 11, borderRadius: 3),
        ],
      ),
    );
  }

  Widget _buildScrollBody(
    BuildContext context,
    List<IndustrialVisitModel> rawVisits, {
    required bool isLoading,
  }) {
    // Visits & Passes show entries for today only (resets at 00:00)
    final allVisits = rawVisits.where((v) => v.isForToday).toList();
    final pendingVisits = allVisits.where((v) => v.isPending).toList();
    final onSiteVisits = allVisits.where((v) => v.isCheckedIn).toList();
    final expectedVisits = allVisits
        .where((v) => v.isApproved && !v.isCheckedIn)
        .toList();

    List<IndustrialVisitModel> currentList;
    switch (_selectedTab) {
      case 0:
        currentList = allVisits;
        break;
      case 1:
        currentList = pendingVisits;
        break;
      case 2:
        currentList = expectedVisits;
        break;
      case 3:
      default:
        currentList = onSiteVisits;
        break;
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      currentList = currentList.where((v) {
        final name = v.visitorName.toLowerCase();
        final reqNum = v.requestNumber.toLowerCase();
        final pass = (v.passCode ?? '').toLowerCase();
        final car = (v.vehicleNumber ?? '').toLowerCase();
        final company = (v.deliveryCompany ?? '').toLowerCase();
        final purpose = (v.purpose ?? '').toLowerCase();
        return name.contains(q) ||
            reqNum.contains(q) ||
            pass.contains(q) ||
            car.contains(q) ||
            company.contains(q) ||
            purpose.contains(q);
      }).toList();
    }

    return AppRefresh(
      onRefresh: () async {
        final bloc = context.read<IndustrialVisitBloc>();
        final future = bloc.stream
            .firstWhere((s) => s.status != IndustrialVisitBlocStatus.loading)
            .timeout(const Duration(seconds: 4), onTimeout: () => bloc.state);
        _fetchDelegationStatus();
        _loadAttendanceStatus();
        bloc.add(const LoadIndustrialVisits());
        await future;
      },
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 180),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Executive Team Lead / HOD Hero Card
          _buildHeroCard(context),
          const SizedBox(height: 18),

          // Active Delegation Status Banner (if active)
          if (_activeDelegateName != null) ...[
            InkWell(
              onTap: _openDelegationScreen,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.sync_alt_rounded,
                      color: Color(0xFF2563EB),
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Visitor approvals currently delegated to $_activeDelegateName. Deliveries & cabs alert you directly.',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF1E3A8A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          if (_isHrUser) ...[
            InkWell(
              key: _hrHubKey,
              onTap: () => HrHubScreen.open(context),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF27347B), Color(0xFF3B4CB8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF27347B).withValues(alpha: 0.22),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 19,
                      backgroundColor: Colors.white24,
                      child: Icon(
                        Icons.badge_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'HR Hub',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Attendance Logs, Invites, Seats & Notices',
                            style: GoogleFonts.poppins(
                              color: Colors.white70,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // 2. Quick Action Grid (Square Icon Boxes: Pre-approve, Delegate, Meeting Rooms, Bill payments)
          _buildQuickActionsGrid(context),
          const SizedBox(height: 18),

          // 3. Operational KPI Overview Metrics (4 interactive cards)
          _buildMetricsOverview(
            context,
            pendingCount: pendingVisits.length,
            onSiteCount: onSiteVisits.length,
            expectedCount: expectedVisits.length,
            totalCount: allVisits.length,
          ),
          const SizedBox(height: 18),

          // 4. Search Bar (if opened or active)
          if (_showSearchBar) ...[
            _buildSearchField(context),
            const SizedBox(height: 14),
          ],

          // 6. Content Feed / Approval Cards
          if (currentList.isEmpty)
            _buildEmptyState(
              context,
              _selectedTab,
              _searchQuery.trim().isNotEmpty,
            )
          else ...[
            if (!_hasTriggeredVisitorCardTour && !AsmitaCoachMark.isShowing)
              Builder(
                builder: (_) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _showVisitorCardCoachMark();
                  });
                  return const SizedBox.shrink();
                },
              ),
            ...currentList.asMap().entries.map(
              (entry) => entry.key == 0
                  ? KeyedSubtree(
                      key: _firstVisitorCardKey,
                      child: _buildVisitCard(context, entry.value),
                    )
                  : _buildVisitCard(context, entry.value),
            ),
          ],
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 1. EXECUTIVE HERO CARD (Global AsmitaEmployeeCard)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildHeroCard(BuildContext context) {
    return Container(
      key: _heroCardKey,
      child: AsmitaEmployeeCard(
        name: widget.employeeName,
        designation: widget.designation,
        departmentName: widget.departmentName,
        cabinNumber: widget.cabinNumber,
        deskNumber: widget.deskNumber,
        isActive: _isCheckedIn,
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildQuickActionsGrid(BuildContext context) {
    final actions = <_QuickActionItemData>[
      _QuickActionItemData(
        key: _qaPreApproveKey,
        label: 'Pre-Approve',
        icon: Icons.person_add_alt_1_rounded,
        onTap: () => _showPreApproveModal(context),
      ),
      _QuickActionItemData(
        key: _qaMeetingsKey,
        label: 'Meetings',
        icon: Icons.meeting_room_rounded,
        onTap: () => _openMeetingRoomReservation(context),
      ),
      _QuickActionItemData(
        key: _qaScannerKey,
        label: 'QR Scanner',
        icon: Icons.qr_code_scanner_rounded,
        onTap: () => _openQrScanner(context),
      ),
      _QuickActionItemData(
        key: _qaPayBillsKey,
        label: 'Pay Bills',
        icon: Icons.receipt_long_rounded,
        onTap: () => _openBillPayments(context),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = actions.length;
          final itemWidth = constraints.maxWidth / count;
          final boxSize = itemWidth < 68
              ? (itemWidth < 58 ? 44.0 : 48.0)
              : 56.0;
          final iconSize = boxSize < 50 ? 20.0 : 24.0;
          final fontSize = boxSize < 50 ? 9.5 : 11.0;

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: actions.map((item) {
              return Expanded(
                key: item.key,
                child: _buildSquareActionBox(
                  context,
                  icon: item.icon,
                  label: item.label,
                  onTap: item.onTap,
                  boxSize: boxSize,
                  iconSize: iconSize,
                  fontSize: fontSize,
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  Widget _buildSquareActionBox(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    double boxSize = 56,
    double iconSize = 24,
    double fontSize = 11,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final themeBlue = isDark ? const Color(0xFF7B96EC) : AsmitaPalette.deepNavy;

    return Semantics(
      label: label.replaceAll('\n', ' '),
      button: true,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(16),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: boxSize,
              height: boxSize,
              decoration: BoxDecoration(
                color: themeBlue,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? Colors.black.withValues(alpha: 0.25)
                        : themeBlue.withValues(alpha: 0.22),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  icon,
                  color: isDark ? Colors.black : Colors.white,
                  size: iconSize,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  softWrap: false,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openMeetingRoomReservation(BuildContext context) {
    showAsmitaBottomSheet(
      context: context,
      title: 'Meeting Room Reservation',
      maxHeightFactor: 0.88,
      child: const AsmitaFacilityBookingWizard(
        showRoomPicker: true,
        initialAmenity: AmenityModel(
          amenityId: 5,
          name: 'Conference & Meeting Room',
          type: 'booking',
          description: 'High-Speed Smart AV & Video Conferencing Room',
          capacity: 20,
        ),
      ),
    );
  }

  void _openQrScanner(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EmployeeGateAttendanceScannerScreen(
          onAttendanceRecorded: () {
            _loadAttendanceStatus();
          },
        ),
      ),
    ).then((_) {
      _loadAttendanceStatus();
    });
  }

  void _openBillPayments(BuildContext context) {
    BbpsBillPaymentsSheet.show(
      context,
      onNavigateToTab: widget.onNavigateToTab,
    );
  }

  void _showSecurityModal(BuildContext context) {
    UserModel? user;
    try {
      final authBloc = context.read<AuthBloc?>();
      final authState = authBloc?.state;
      if (authState is AuthAuthenticated) user = authState.user;
    } catch (_) {}
    final societyId = user?.societyId ?? 115;

    // Auto-provision security departments and roles along the way on backend
    try {
      final dio = AsmitaDioClient(SecureStorageService()).dio;
      dio
          .get(
            '${EnvConfig.baseUrl}/app-api/security/hotlines?society_id=$societyId',
          )
          .ignore();
    } catch (_) {}

    showAsmitaBottomSheet(
      context: context,
      title: 'Floor Support & Security Hotline',
      child: AsmitaHotlineSheet(societyId: societyId),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 3. OPERATIONAL KPI METRICS (4 Interactive Cards)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildMetricsOverview(
    BuildContext context, {
    required int pendingCount,
    required int onSiteCount,
    required int expectedCount,
    required int totalCount,
  }) {
    return Column(
      key: _kpiRowKey,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildMetricTile(
                context,
                index: 0,
                title: 'All',
                count: totalCount,
                subtitle: 'Total Department Logs',
                icon: Icons.history_rounded,
                accentColor: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMetricTile(
                context,
                index: 1,
                title: 'Pending',
                count: pendingCount,
                subtitle: pendingCount > 0
                    ? '$pendingCount Action Required'
                    : 'All Clear',
                icon: Icons.pending_actions_rounded,
                accentColor: pendingCount > 0
                    ? AsmitaPalette.actionRed
                    : const Color(0xFFF59E0B),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildMetricTile(
                context,
                index: 2,
                title: 'Expected',
                count: expectedCount,
                subtitle: expectedCount > 0
                    ? '$expectedCount Scheduled'
                    : 'None Scheduled',
                icon: Icons.event_available_rounded,
                accentColor: const Color(0xFF3B82F6),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMetricTile(
                context,
                index: 3,
                title: 'On-Site',
                count: onSiteCount,
                subtitle: onSiteCount > 0
                    ? '$onSiteCount In Department'
                    : 'No Visitors Inside',
                icon: Icons.business_rounded,
                accentColor: const Color(0xFF10B981),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricTile(
    BuildContext context, {
    required int index,
    required String title,
    required int count,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
  }) {
    final isSelected = _selectedTab == index;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _selectedTab = index;
        });
      },
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark
                    ? accentColor.withValues(alpha: 0.15)
                    : accentColor.withValues(alpha: 0.08))
              : (isDark ? const Color(0xFF1E293B) : Colors.white),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? accentColor
                : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            width: isSelected ? 1.8 : 1.1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: accentColor.withValues(alpha: 0.18),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 17, color: accentColor),
                ),
                Text(
                  '$count',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 10.5,
                color: isDark
                    ? AsmitaPalette.textDarkModeMuted
                    : const Color(0xFF64748B),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 4. SEARCH FIELD
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildSearchField(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
          width: 1.1,
        ),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (val) {
          setState(() {
            _searchQuery = val;
          });
        },
        decoration: InputDecoration(
          hintText: 'Search by visitor, pass code, vehicle...',
          hintStyle: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12.5,
            color: isDark
                ? AsmitaPalette.textDarkModeMuted
                : const Color(0xFF94A3B8),
          ),
          prefixIcon: const Icon(Icons.search_rounded, size: 18),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 16),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _searchQuery = '';
                    });
                  },
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          border: InputBorder.none,
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 6. VISITOR CARD (Responsive, Overflow-Proof)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildVisitCard(BuildContext context, IndustrialVisitModel visit) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isPending = visit.isPending;

    Widget? bottomActions;
    if (isPending && visit.isDelivery) {
      bottomActions = Align(
        alignment: Alignment.centerRight,
        child: ElevatedButton.icon(
          onPressed: () {
            DeliveryActionSheet.show(
              context,
              visit: visit,
              onActionSelected: (action) =>
                  _handleDecide(context, visit.id, action),
            );
          },
          icon: const Icon(
            Icons.touch_app_rounded,
            size: 16,
            color: Colors.white,
          ),
          label: const Text(
            'Delivery Options',
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: isDark
                ? const Color(0xFF2563EB)
                : AsmitaPalette.deepNavy,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            elevation: 1,
          ),
        ),
      );
    }

    return AsmitaVisitorCard.fromIndustrialVisit(
      visit: visit,
      context: context,
      isAcknowledged: visit.isAcknowledged == true,
      onAcknowledge: (isPending && visit.isAcknowledged != true)
          ? () {
              if (widget.onAcknowledgeVisit != null) {
                widget.onAcknowledgeVisit!(visit.id);
              } else {
                context.read<IndustrialVisitBloc>().add(
                  AcknowledgeVisitEvent(visit.id),
                );
              }
            }
          : null,
      onApprove: (isPending && !visit.isDelivery)
          ? () => _handleDecide(context, visit.id, 'APPROVE')
          : null,
      onDeny: (isPending && !visit.isDelivery)
          ? () => _handleDecide(context, visit.id, 'REJECT')
          : null,
      bottomActions: bottomActions,
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 7. RICH EMPTY STATE
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildEmptyState(
    BuildContext context,
    int tabIndex,
    bool isSearching,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    IconData icon;
    Color iconColor;
    String title;
    String subtitle;
    String buttonText;
    VoidCallback onButtonTap;

    if (isSearching) {
      icon = Icons.search_off_rounded;
      iconColor = const Color(0xFF94A3B8);
      title = 'No Matching Visitors';
      subtitle =
          'No visits match "$_searchQuery". Check spelling or clear your filter.';
      buttonText = 'Clear Search';
      onButtonTap = () {
        _searchController.clear();
        setState(() {
          _searchQuery = '';
        });
      };
    } else {
      switch (tabIndex) {
        case 1:
          icon = Icons.task_alt_rounded;
          iconColor = const Color(0xFF10B981);
          title = 'All Caught Up!';
          subtitle =
              'There are no pending visitor approvals requiring your attention right now. When security registers a visitor, they will appear here instantly.';
          buttonText = '+ Issue Guest Pass';
          onButtonTap = () => _showPreApproveModal(context);
          break;
        case 2:
          icon = Icons.event_available_rounded;
          iconColor = const Color(0xFF3B82F6);
          title = 'No Expected Visitors';
          subtitle = 'No upcoming visitor appointments scheduled for today.';
          buttonText = 'Schedule Guest Visit';
          onButtonTap = () => _showPreApproveModal(context);
          break;
        case 3:
          icon = Icons.meeting_room_outlined;
          iconColor = const Color(0xFF10B981);
          title = 'No Visitors On-Site';
          subtitle =
              'No guests are currently checked in or inside your department cabin.';
          buttonText = 'Issue Guest Pass';
          onButtonTap = () => _showPreApproveModal(context);
          break;
        case 0:
        default:
          icon = Icons.folder_open_rounded;
          iconColor = const Color(0xFF64748B);
          title = 'No Visit History';
          subtitle = 'No visitor logs recorded for your department today.';
          buttonText = 'Refresh Feed';
          onButtonTap = () {
            context.read<IndustrialVisitBloc>().add(
              const LoadIndustrialVisits(),
            );
          };
          break;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 38),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 1.1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 34, color: iconColor),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12.5,
              color: isDark
                  ? AsmitaPalette.textDarkModeMuted
                  : const Color(0xFF64748B),
              height: 1.45,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: onButtonTap,
            style: ElevatedButton.styleFrom(
              backgroundColor: isDark
                  ? const Color(0xFF2563EB)
                  : AsmitaPalette.deepNavy,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: Text(
              buttonText,
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionItemData {
  final Key? key;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _QuickActionItemData({
    this.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });
}
