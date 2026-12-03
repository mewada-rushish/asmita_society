import '../../../../core/widgets/asmita_visitor_card.dart';
import '../../../visitor_management/presentation/screens/employee_gate_attendance_scanner_screen.dart';
import '../screens/industrial_visits_screen.dart';
import '../../../visitor_management/presentation/screens/receptionist_lobby_updates_screen.dart';
import '../../widgets/bbps_bill_payments_sheet.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:asmita_society/core/config/env_config.dart';
import 'package:asmita_society/core/constants/design_system.dart';
import 'package:asmita_society/core/utils/date_formatter.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_skeleton.dart';
import '../../../../core/widgets/asmita_primary_header.dart';
import '../../../../core/widgets/app_refresh.dart';
import '../../../../core/widgets/asmita_toast.dart';
import '../../../../core/widgets/asmita_bottom_sheet.dart';
import '../../../../core/widgets/asmita_camera_screen.dart';
import '../../../../core/widgets/asmita_coach_mark.dart';
import '../../../visitor_management/bloc/guard_gate_bloc.dart';
import '../../../visitor_management/bloc/industrial_visit_bloc.dart';
import '../../../visitor_management/bloc/industrial_visit_event.dart';
import '../../../visitor_management/bloc/guard_gate_event.dart';
import '../../../visitor_management/bloc/guard_gate_state.dart';
import '../../../auth/bloc/auth_bloc.dart';
import '../../../auth/bloc/auth_state.dart';
import '../../widgets/asmita_pre_approve_wizard.dart';
import '../../../visitor_management/data/models/industrial_visit_model.dart';
import '../../../visitor_management/presentation/widgets/receptionist_reassign_sheet.dart';
import 'package:asmita_society/core/network/dio_client.dart';
import 'package:asmita_society/core/security/secure_storage_service.dart';

class GuardDashboardView extends StatefulWidget {
  final VoidCallback onNavigateToMenu;
  final VoidCallback onNavigateToHistory;
  final VoidCallback onNavigateToScanner;

  const GuardDashboardView({
    super.key,
    required this.onNavigateToMenu,
    required this.onNavigateToHistory,
    required this.onNavigateToScanner,
  });

  @override
  State<GuardDashboardView> createState() => _GuardDashboardViewState();
}

class _GuardDashboardViewState extends State<GuardDashboardView> {
  final TextEditingController _codeController = TextEditingController();
  Timer? _autoSyncTimer;
  bool _hasTriggeredTour = false;

  final GlobalKey _gatePostKey = GlobalKey();
  final GlobalKey _qaWalkinKey = GlobalKey();
  final GlobalKey _qaLobbyKey = GlobalKey();
  final GlobalKey _qaPayBillsKey = GlobalKey();
  final GlobalKey _kpiRowKey = GlobalKey();
  final GlobalKey _expectedListKey = GlobalKey();

  Future<void> _showGuardCoachMark() async {
    await Future.delayed(const Duration(milliseconds: 350));
    if (!mounted || _hasTriggeredTour) return;
    if (_qaWalkinKey.currentContext == null) return;
    _hasTriggeredTour = true;
    AsmitaCoachMark.showIfFirstTime(
      context,
      storageKey: 'has_seen_coach_mark_guard_dashboard',
      steps: [
        if (_gatePostKey.currentContext != null)
          AsmitaCoachMarkStep(
            targetKey: _gatePostKey,
            title: 'Active Gate Post',
            description: 'Select or switch the gate post you are manning.',
          ),
        AsmitaCoachMarkStep(
          targetKey: _qaWalkinKey,
          title: 'New Walk-in',
          description:
              'Register an unscheduled walk-in visitor or delivery at the gate.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _qaLobbyKey,
          title: 'Lobby Updates',
          description:
              'Check visitors waiting in the lobby and their approval status.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _qaPayBillsKey,
          title: 'Pay Bills',
          description: 'Access utility and society bill payments.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _kpiRowKey,
          title: 'Gate KPI Overview',
          description:
              'Tap Total, Pending, Approved, or Inside to filter today\'s visitor passes.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _expectedListKey,
          title: 'Expected Today',
          description:
              'Tap any expected visitor card to verify their photo and check them in.',
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    context.read<GuardGateBloc>().add(LoadExpectedInvites());

    // Auto-sync gate queue silently every 25 seconds for unattended terminals

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        AsmitaPreApproveWizard.loadSocietyFlats(authState.user.societyId);
        AsmitaPreApproveWizard.loadSocietyEmployees(authState.user.societyId);
        AsmitaPreApproveWizard.loadSocietyDepartments(authState.user.societyId);
      }
      _showGuardCoachMark();
    });
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  void _showCheckInDialog(Map<String, dynamic> invite) {
    showAsmitaBottomSheet(
      context: context,
      title: 'Verify Visitor',
      subtitle: 'Verify visitor details and confirm gate entry',
      isScrollControlled: true,
      maxHeightFactor: 0.80,
      contentPadding: EdgeInsets.zero,
      child: _PreApprovedCheckInDialog(
        invite: invite,
        onConfirm: (photoBase64) {
          final isPreApproved =
              invite['record_type'] == null ||
              invite['record_type'] == 'PRE_APPROVED';
          context.read<GuardGateBloc>().add(
            CheckInPreApprovedVisitor(
              invite['id']?.toString() ?? '0',
              isPreApproved: isPreApproved,
              photoBase64: photoBase64,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          Container(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: BlocConsumer<GuardGateBloc, GuardGateState>(
              listener: (context, state) {
                if (state.status == GuardGateStatus.error &&
                    state.errorMessage != null) {
                  AsmitaToast.show(
                    context,
                    message: state.errorMessage!,
                    type: AsmitaToastType.error,
                  );
                } else if (state.searchResult != null) {
                  _showCheckInDialog(state.searchResult!);
                } else if (state.status == GuardGateStatus.success &&
                    state.successMessage != null) {
                  AsmitaToast.show(
                    context,
                    message: state.successMessage!,
                    type: AsmitaToastType.success,
                  );
                  _codeController.clear();
                }
              },
              builder: (context, state) {
                return CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.only(
                        top:
                            MediaQuery.viewPaddingOf(context).top +
                            62 +
                            12, // Header height (reduced) + minimal gap
                      ),
                      sliver: AppRefresh.sliver(
                        onRefresh: () async {
                          final bloc = context.read<GuardGateBloc>();
                          bloc.add(LoadExpectedInvites());
                          try {
                            context.read<IndustrialVisitBloc>().add(
                              const LoadIndustrialVisits(),
                            );
                          } catch (_) {}

                          await Future.wait([
                            Future.delayed(const Duration(milliseconds: 600)),
                            bloc.stream
                                .firstWhere((state) => !state.isLoadingExpected)
                                .catchError((_) => const GuardGateState()),
                          ]);
                        },
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.all(16),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            KeyedSubtree(
                              key: _gatePostKey,
                              child: _buildGatePostSelector(),
                            ),
                            _buildGuardQuickActionsRow(context),
                            const SizedBox(height: 16),
                            KeyedSubtree(
                              key: _kpiRowKey,
                              child: _buildGuardKpiRow(state),
                            ),
                            const SizedBox(height: 16),
                            Column(
                                key: _expectedListKey,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Expected Today',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 12),
                                  _buildExpectedList(state),
                                ],
                            ),
                            const SizedBox(height: 160),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AsmitaPrimaryHeader(
              subtitleOverride: 'Security Guard',
              allowPropertySwitching: false,
              onProfilePressed: widget.onNavigateToMenu,
              onHistoryPressed: widget.onNavigateToHistory,
              onScannerPressed: widget.onNavigateToScanner,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuardQuickActionsRow(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: KeyedSubtree(
            key: _qaWalkinKey,
            child: _buildGuardQuickActionTile(
              context,
              icon: Icons.person_add_rounded,
              label: 'New Walk-in',
              onTap: () => _showNewVisitorModal(context),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: KeyedSubtree(
            key: _qaLobbyKey,
            child: _buildGuardQuickActionTile(
              context,
              icon: Icons.meeting_room_rounded,
              label: 'Lobby',
              onTap: () => ReceptionistLobbyUpdatesScreen.open(context),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: KeyedSubtree(
            key: _qaPayBillsKey,
            child: _buildGuardQuickActionTile(
              context,
              icon: Icons.receipt_long_rounded,
              label: 'Pay Bills',
              onTap: () => BbpsBillPaymentsSheet.show(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGuardQuickActionTile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final themeBlue = isDark ? const Color(0xFF7B96EC) : AsmitaPalette.deepNavy;

    return Semantics(
      label: label,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 56,
              height: 56,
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
                  size: 24,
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
                    fontSize: 11,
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

  Widget _buildGuardKpiRow(GuardGateState state) {
    List<IndustrialVisitModel> visits = const [];
    try {
      visits = context.watch<IndustrialVisitBloc>().state.visits;
    } catch (_) {}

    if (visits.isNotEmpty) {
      final todayVisits = visits.where((v) => v.isForToday).toList();
      final total = todayVisits.length;
      final pending = todayVisits.where((v) => v.isPending).length;
      final approved = todayVisits
          .where((v) => v.status == IndustrialVisitStatus.approved)
          .length;
      final inside = todayVisits
          .where((v) => v.status == IndustrialVisitStatus.checkedIn)
          .length;
      return _buildKpiRowWidgets(
        total: total,
        pending: pending,
        approved: approved,
        inside: inside,
      );
    }

    final invites = state.expectedInvites;
    String statusOf(dynamic v) =>
        (v is Map ? v['status']?.toString() : null)?.toUpperCase() ?? '';
    final total = invites.length;
    final pending = invites.where((v) => statusOf(v) == 'PENDING').length;
    final approved = invites.where((v) {
      final s = statusOf(v);
      return s == 'APPROVED' || s == 'PRE_APPROVED' || s == 'ACTIVE';
    }).length;
    final inside = invites.where((v) {
      final s = statusOf(v);
      return s == 'CHECKED_IN' || s == 'INSIDE';
    }).length;

    return _buildKpiRowWidgets(
      total: total,
      pending: pending,
      approved: approved,
      inside: inside,
    );
  }

  Widget _buildKpiRowWidgets({
    required int total,
    required int pending,
    required int approved,
    required int inside,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        _buildKpiTile(
          icon: Icons.groups_rounded,
          accentColor: isDark
              ? const Color(0xFF60A5FA)
              : AsmitaPalette.deepNavy,
          count: '$total',
          label: 'Total',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const IndustrialVisitsScreen(initialFilter: 'ALL'),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _buildKpiTile(
          icon: Icons.pending_actions_rounded,
          accentColor: isDark
              ? const Color(0xFFF87171)
              : AsmitaPalette.actionRed,
          count: '$pending',
          label: 'Pending',
          showPulse: pending > 0,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  const IndustrialVisitsScreen(initialFilter: 'PENDING'),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _buildKpiTile(
          icon: Icons.verified_rounded,
          accentColor: isDark
              ? const Color(0xFF38BDF8)
              : const Color(0xFF1E88E5),
          count: '$approved',
          label: 'Approved',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  const IndustrialVisitsScreen(initialFilter: 'APPROVED'),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _buildKpiTile(
          icon: Icons.meeting_room_rounded,
          accentColor: isDark
              ? const Color(0xFF34D399)
              : AsmitaPalette.successGreen,
          count: '$inside',
          label: 'Inside',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const IndustrialVisitsScreen(
                  initialFilter: 'INSIDE',
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildKpiTile({
    required IconData icon,
    required Color accentColor,
    required String count,
    required String label,
    bool showPulse = false,
    VoidCallback? onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: isDark ? 0.22 : 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.18),
                    width: 1.0,
                  ),
                ),
                child: Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(icon, color: accentColor, size: 18),
                      if (showPulse)
                        Positioned(
                          right: -3,
                          top: -3,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: accentColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Theme.of(context).colorScheme.surface,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                count,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: AsmitaPalette.textLight,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGatePostSelector() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AsmitaPalette.deepNavy.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.qr_code_scanner_rounded,
              color: AsmitaPalette.deepNavy,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gate Duty Check-In',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Scan gate QR to check in',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 11.5,
                    color: isDark ? Colors.white60 : const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => EmployeeGateAttendanceScannerScreen(
                    onAttendanceRecorded: () {
                      if (mounted) setState(() {});
                    },
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AsmitaPalette.deepNavy,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Check In',
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showNewVisitorModal(BuildContext modalContext) async {
    await AsmitaPreApproveWizard.showAsModalSheet(
      modalContext,
      isGuardMode: true,
      title: 'New Walk-in Visitor',
      subtitle: 'Record lobby guest entry details',
    );
    if (!mounted) return;
    context.read<GuardGateBloc>().add(LoadExpectedInvites());
    context.read<GuardGateBloc>().add(LoadCheckedInVisitors());
    context.read<GuardGateBloc>().add(LoadGuardHistory());
  }

  Widget _buildExpectedList(GuardGateState state) {
    if ((state.status == GuardGateStatus.initial || state.isLoadingExpected) &&
        state.expectedInvites.isEmpty) {
      return _buildExpectedListSkeleton(context);
    }

    final today = DateTime.now();
    final startOfToday = DateTime(today.year, today.month, today.day);
    final validInvites = state.expectedInvites.where((invite) {
      if (invite['valid_to'] != null) {
        try {
          final validTo = DateTime.parse(invite['valid_to']);
          if (validTo.isBefore(startOfToday)) return false;
        } catch (_) {}
      }
      return true;
    }).toList();

    if (validInvites.isEmpty) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Container(
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : const Color(0xFFE2E8F0),
          ),
        ),
        child: Column(
          children: [
            Icon(Icons.event_available, size: 48, color: Theme.of(context).dividerColor),
            const SizedBox(height: 16),
            Text(
              'No expected visitors for today',
              style: TextStyle(
                color: Theme.of(context).brightness == Brightness.dark
                    ? AsmitaPalette.textDarkModeMuted
                    : AsmitaPalette.textLight,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: validInvites.length,
      itemBuilder: (context, index) {
        final invite = Map<String, dynamic>.from(validInvites[index] as Map);
        final visit = IndustrialVisitModel.fromJson(invite);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AsmitaVisitorCard.fromIndustrialVisit(
            visit: visit,
            onTap: () => AsmitaVisitorCard.showVisitDetailsSheet(context, visit),
          ),
        );
      },
    );
  }

  Widget _buildExpectedListSkeleton(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AsmitaSkeleton(
      isLoading: true,
      child: Column(
        children: List.generate(
          4,
          (index) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? AsmitaPalette.surfaceDark : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AsmitaPalette.borderGreyDark : const Color(0xFFE2E8F0),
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
            child: Row(
              children: [
                AsmitaSkeleton.circle(size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: AsmitaSkeleton.text(width: 110, height: 16, borderRadius: 4),
                          ),
                          const SizedBox(width: 8),
                          AsmitaSkeleton.bone(width: 52, height: 18, borderRadius: 4),
                        ],
                      ),
                      const SizedBox(height: 8),
                      AsmitaSkeleton.text(width: 140, height: 13, borderRadius: 3),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AsmitaSkeleton.bone(width: 44, height: 26, borderRadius: 8),
                    const SizedBox(width: 8),
                    AsmitaSkeleton.circle(size: 28),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PendingOrCheckInButton extends StatefulWidget {
  final Map<String, dynamic> invite;
  final VoidCallback onCheckIn;

  const _PendingOrCheckInButton({
    required this.invite,
    required this.onCheckIn,
  });

  @override
  _PendingOrCheckInButtonState createState() => _PendingOrCheckInButtonState();
}

class _PendingOrCheckInButtonState extends State<_PendingOrCheckInButton> {
  bool _canCheckIn = false;
  int _remainingSeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  void _checkStatus() {
    final createdAtStr =
        widget.invite['created_at']?.toString() ??
        widget.invite['requested_at']?.toString();
    if (createdAtStr == null) {
      _canCheckIn = true;
      return;
    }

    final createdAt = DateTime.tryParse(createdAtStr)?.toLocal();
    if (createdAt == null) {
      _canCheckIn = true;
      return;
    }

    final diff = DateTime.now().difference(createdAt).inSeconds;
    if (diff >= 30) {
      _canCheckIn = true;
    } else {
      _canCheckIn = false;
      _remainingSeconds = 30 - diff;
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() {
          if (_remainingSeconds > 0) {
            _remainingSeconds--;
          } else {
            _canCheckIn = true;
            timer.cancel();
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_canCheckIn) {
      return IconButton(
        icon: Icon(
          Icons.check_circle,
          color: Theme.of(context).colorScheme.primary,
          size: 28,
        ),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        onPressed: widget.onCheckIn,
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.5)),
      ),
      child: Text(
        'PENDING (${_remainingSeconds}s)',
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Colors.orange,
        ),
      ),
    );
  }
}

class _PreApprovedCheckInDialog extends StatefulWidget {
  final Map<String, dynamic> invite;
  final void Function(String? photoBase64) onConfirm;

  const _PreApprovedCheckInDialog({
    required this.invite,
    required this.onConfirm,
  });

  @override
  State<_PreApprovedCheckInDialog> createState() =>
      _PreApprovedCheckInDialogState();
}

class _PreApprovedCheckInDialogState extends State<_PreApprovedCheckInDialog> {
  File? _capturedImage;
  String? _capturedBase64;
  bool _isCapturing = false;
  bool _photoMandatoryAlert = false;

  final GlobalKey _photoKey = GlobalKey();
  final GlobalKey _detailsKey = GlobalKey();
  final GlobalKey _reassignPtmKey = GlobalKey();
  final GlobalKey _confirmKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AsmitaCoachMark.showIfFirstTime(
        context,
        storageKey: 'has_seen_coach_mark_guard_verify_visitor',
        steps: [
          AsmitaCoachMarkStep(
            targetKey: _photoKey,
            title: 'Visitor Verification Photo',
            description:
                'Verify the visitor\'s existing photo or capture a live gate photo.',
          ),
          AsmitaCoachMarkStep(
            targetKey: _detailsKey,
            title: 'Visit Details',
            description:
                'Check the Person to Meet (PTM), unit/desk, vehicle, and pass validity.',
          ),
          AsmitaCoachMarkStep(
            targetKey: _reassignPtmKey,
            title: 'Change PTM',
            description:
                'Tap here if the visitor needs to be reassigned to a different host.',
          ),
          AsmitaCoachMarkStep(
            targetKey: _confirmKey,
            title: 'Confirm Check-in',
            description: 'Tap Confirm Check-in to admit the visitor at the gate.',
          ),
        ],
      );
    });
  }

  String? get _existingPhotoUrl {
    final raw = widget.invite['photo_url']?.toString().trim();
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    return '${EnvConfig.baseUrl}$raw';
  }

  bool get _hasPhotoOnRecord => _existingPhotoUrl != null;

  Future<void> _takePhoto() async {
    setState(() => _isCapturing = true);
    try {
      final File? picked = await AsmitaCameraScreen.open(
        context,
        title: 'Visitor Verification Photo',
        subtitle: 'Align visitor inside frame and tap to save photo',
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        final b64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        setState(() {
          _capturedImage = picked;
          _capturedBase64 = b64;
          _photoMandatoryAlert = false;
        });
      }
    } catch (e) {
      if (mounted) {
        AsmitaToast.show(
          context,
          message: 'Camera error: $e',
          type: AsmitaToastType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  void _handleConfirm() {
    final hasPhoto = _hasPhotoOnRecord || _capturedImage != null;
    if (!hasPhoto && !_photoMandatoryAlert) {
      setState(() => _photoMandatoryAlert = true);
      AsmitaToast.show(
        context,
        message: 'Visitor photo required. Please take photo before check-in.',
        type: AsmitaToastType.error,
      );
      return;
    }

    Navigator.pop(context);
    widget.onConfirm(_capturedBase64);
  }

  void _openReassignFromDialog() {
    final invite = widget.invite;
    final visitModel = IndustrialVisitModel(
      id: int.tryParse(invite['id']?.toString() ?? '') ?? 0,
      requestNumber: (invite['pass_code'] ?? invite['request_number'] ?? invite['id'] ?? 'VISIT').toString(),
      propertyId: int.tryParse(invite['society_id']?.toString() ?? '') ?? 114,
      visitorName: (invite['visitor_name'] ?? invite['company_name'] ?? 'Visitor').toString(),
      hostUserId: int.tryParse(invite['host_user_id']?.toString() ?? ''),
      hostName: invite['host_name']?.toString() ?? invite['resident_name']?.toString(),
      departmentName: invite['department_name']?.toString(),
      passCode: invite['pass_code']?.toString(),
      status: IndustrialVisitStatus.awaitingHost,
    );

    ReceptionistReassignSheet.show(
      context,
      visit: visitModel,
      societyId: visitModel.propertyId,
      onConfirmReassign: (newHostId, cabin, desk) async {
        if (newHostId == null) return;
        try {
          final secureStorage = SecureStorageService();
          final dio = AsmitaDioClient(secureStorage).dio;
          final code = invite['pass_code'] ?? invite['code'];
          if (code != null && code.toString().isNotEmpty) {
            await dio.post(
              '${EnvConfig.baseUrl}/api/public/visitor/status/$code/update-ptm',
              data: {
                'host_user_id': newHostId,
                'cabin_id': cabin,
                'desk_id': desk,
              },
            );
          } else if (invite['id'] != null) {
            await dio.post(
              '${EnvConfig.baseUrl}/api/public/visitor/entries/${invite['id']}/update-ptm',
              data: {
                'host_user_id': newHostId,
                'cabin_id': cabin,
                'desk_id': desk,
              },
            );
          }
          if (mounted) {
            setState(() {
              invite['host_user_id'] = newHostId;
              invite['cabin_id'] = cabin;
              invite['desk_id'] = desk;
            });
            AsmitaToast.show(
              context,
              message: 'Person to Meet (PTM) updated successfully!',
              type: AsmitaToastType.success,
            );
            context.read<GuardGateBloc>().add(LoadExpectedInvites());
          }
        } catch (e) {
          if (mounted) {
            AsmitaToast.show(
              context,
              message: 'Failed to update PTM: $e',
              type: AsmitaToastType.error,
            );
          }
        }
      },
    );
  }

  Widget _buildRow(String label, String value, {bool highlight = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      color: highlight
          ? (isDark
              ? const Color(0xFF60A5FA).withValues(alpha: 0.12)
              : AsmitaPalette.deepNavy.withValues(alpha: 0.05))
          : Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 10),
              height: 1,
              color: Theme.of(context).dividerColor,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: highlight ? FontWeight.bold : FontWeight.w600,
              fontSize: highlight ? 14 : 12,
              color: highlight
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).textTheme.bodyLarge?.color,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final navColor = isDark ? const Color(0xFF60A5FA) : AsmitaPalette.deepNavy;
    final invite = widget.invite;
    final visitorName = (invite['visitor_name'] == null ||
            invite['visitor_name'].toString().isEmpty)
        ? (invite['company_name'] ?? invite['title'] ?? 'Visitor')
        : invite['visitor_name'];
    final phone = invite['visitor_phone'] ?? invite['mobile_number'];

    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$visitorName',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).textTheme.bodyLarge?.color,
                      ),
                    ),
                    if (phone != null && phone.toString().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Contact: $phone',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? AsmitaPalette.textDarkModeMuted : AsmitaPalette.textLight,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: navColor.withValues(alpha: isDark ? 0.15 : 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  (invite['invite_type']?.toString() ?? 'Guest').toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: navColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          KeyedSubtree(
            key: _photoKey,
            child: _buildPhotoSection(),
          ),

          const SizedBox(height: 14),

          Container(
            key: _detailsKey,
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).dividerColor),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildRow(
                  'Person to Meet (PTM)',
                  (invite['host_name'] ?? invite['resident_name'] ?? (invite['flat_number'] != null ? '${invite['tower_name'] ?? "Tower"} - ${invite['flat_number']}' : 'Assigned Unit')).toString(),
                  highlight: true,
                ),
                if (invite['tower_name'] != null &&
                    invite['flat_number'] != null &&
                    invite['host_name'] != null)
                  _buildRow(
                    'Unit / Desk',
                    '${invite['tower_name']} - ${invite['flat_number']}',
                  ),
                if (invite['vehicle_number'] != null &&
                    invite['vehicle_number'].toString().isNotEmpty)
                  _buildRow('Vehicle', invite['vehicle_number'].toString()),
                _buildRow(
                  'Valid From',
                  invite['valid_from'] != null
                      ? AppDateFormatter.formatDate(invite['valid_from'])
                      : 'N/A',
                ),
                _buildRow(
                  'Valid Till',
                  invite['valid_to'] != null
                      ? AppDateFormatter.formatDate(invite['valid_to'])
                      : 'N/A',
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: _reassignPtmKey,
              onPressed: _openReassignFromDialog,
              icon: Icon(Icons.swap_horiz_rounded, size: 15, color: navColor),
              label: Text(
                'Change Person to Meet (PTM)',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: navColor,
                ),
              ),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.info_outline,
                size: 13,
                color: isDark ? AsmitaPalette.textDarkModeMuted : Colors.grey.shade500,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _hasPhotoOnRecord || _capturedImage != null
                      ? 'Match visitor photo before confirming gate entry.'
                      : 'Mandatory photo capture attaches to contact profile.',
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? AsmitaPalette.textDarkModeMuted : AsmitaPalette.textLight,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isDark ? AsmitaPalette.textDarkModeMuted : AsmitaPalette.textLight,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  key: _confirmKey,
                  onPressed: _handleConfirm,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? const Color(0xFF2563EB) : AsmitaPalette.deepNavy,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: Text(
                    (!_hasPhotoOnRecord && _capturedImage == null && _photoMandatoryAlert)
                        ? 'Check In (Bypass Photo)'
                        : 'Confirm Check-in',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoSection() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final navColor = isDark ? const Color(0xFF60A5FA) : AsmitaPalette.deepNavy;

    if (_capturedImage != null) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: navColor.withValues(alpha: isDark ? 0.15 : 0.05),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: navColor.withValues(alpha: isDark ? 0.35 : 0.3),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                _capturedImage!,
                width: 58,
                height: 58,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.check_circle,
                        size: 15,
                        color: AsmitaPalette.successGreen,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'New Photo Captured',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AsmitaPalette.successGreen,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Stored permanently under this contact number.',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? AsmitaPalette.textDarkModeMuted : AsmitaPalette.textLight,
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: _isCapturing ? null : _takePhoto,
              icon: const Icon(Icons.refresh, size: 14),
              label: const Text('Retake', style: TextStyle(fontSize: 11)),
              style: TextButton.styleFrom(
                foregroundColor: navColor,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
            ),
          ],
        ),
      );
    }

    if (_hasPhotoOnRecord) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AsmitaPalette.successGreen.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AsmitaPalette.successGreen.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CachedNetworkImage(
                imageUrl: _existingPhotoUrl!,
                width: 58,
                height: 58,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  width: 58,
                  height: 58,
                  color: isDark ? AsmitaPalette.surfaceDark : Colors.grey.shade200,
                  child: Center(
                    child: AsmitaSkeleton(
                      isLoading: true,
                      child: AsmitaSkeleton.circle(size: 32),
                    ),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  width: 58,
                  height: 58,
                  color: isDark ? AsmitaPalette.surfaceDark : Colors.grey.shade200,
                  child: Icon(
                    Icons.person,
                    color: isDark ? AsmitaPalette.textDarkModeMuted : Colors.grey,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(
                        Icons.verified,
                        size: 15,
                        color: AsmitaPalette.successGreen,
                      ),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Photo on File (Verified)',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AsmitaPalette.successGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Matched by contact number from prior visits.',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? AsmitaPalette.textDarkModeMuted : AsmitaPalette.textLight,
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: _isCapturing ? null : _takePhoto,
              icon: const Icon(Icons.camera_alt_outlined, size: 14),
              label: const Text('Update', style: TextStyle(fontSize: 11)),
              style: TextButton.styleFrom(
                foregroundColor: navColor,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
            ),
          ],
        ),
      );
    }

    // Photo NOT on record
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _photoMandatoryAlert
            ? AsmitaPalette.actionRed.withValues(alpha: 0.06)
            : Colors.orange.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _photoMandatoryAlert
              ? AsmitaPalette.actionRed
              : Colors.orange.withValues(alpha: 0.5),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (_photoMandatoryAlert
                          ? AsmitaPalette.actionRed
                          : Colors.orange)
                      .withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.add_a_photo,
                  size: 18,
                  color: _photoMandatoryAlert
                      ? AsmitaPalette.actionRed
                      : Colors.amber.shade900,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _photoMandatoryAlert
                          ? 'Photo Mandatory Before Check-in'
                          : 'Photo Required (Not Stored)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: _photoMandatoryAlert
                            ? AsmitaPalette.actionRed
                            : Colors.amber.shade900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'No prior image for this contact. Guard must take photo before entry.',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? AsmitaPalette.textDarkModeMuted : AsmitaPalette.textLight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              onPressed: _isCapturing ? null : _takePhoto,
              isLoading: _isCapturing,
              icon: Icons.camera_alt,
              label: _isCapturing ? 'Opening Camera...' : 'Take Visitor Photo Now',
              backgroundColor: isDark ? const Color(0xFF2563EB) : AsmitaPalette.deepNavy,
              foregroundColor: Colors.white,
              borderRadius: 8,
              height: 40,
            ),
          ),
        ],
      ),
    );
  }
}
