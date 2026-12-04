import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/design_system.dart';
import '../../../../core/config/env_config.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/security/secure_storage_service.dart';
import '../../../../core/widgets/asmita_primary_header.dart';
import '../../../../core/widgets/asmita_toast.dart';
import '../../../../core/widgets/asmita_bottom_sheet.dart';
import '../../../../core/widgets/asmita_coach_mark.dart';
import '../../../../core/utils/property_role_resolver.dart';
import '../../../services/presentation/widgets/asmita_facility_booking_wizard.dart';
import '../../../services/data/models/amenity_model.dart';
import '../../../auth/bloc/auth_bloc.dart';
import '../../../auth/bloc/auth_state.dart';
import '../../../auth/bloc/auth_event.dart';
import '../../widgets/asmita_pre_approve_wizard.dart';
import '../../widgets/bbps_bill_payments_sheet.dart';
import '../../widgets/asmita_hotline_sheet.dart';
import '../../../visitor_management/presentation/screens/employee_gate_attendance_scanner_screen.dart';
import '../../../hr/presentation/screens/hr_hub_screen.dart';
import '../../../visitor_management/bloc/visitor_bloc.dart';
import '../../../visitor_management/bloc/visitor_event.dart';
import '../../../visitor_management/bloc/industrial_visit_bloc.dart';
import '../../../visitor_management/bloc/industrial_visit_event.dart';
import '../../../visitor_management/bloc/industrial_visit_state.dart';
import '../../../visitor_management/data/models/industrial_visit_model.dart';
import '../../../../core/widgets/asmita_employee_card.dart';
import '../../../../core/widgets/asmita_visitor_card.dart';
import '../../../../core/widgets/app_skeleton.dart';
import '../../../../core/widgets/app_refresh.dart';
import '../../../auth/data/models/user_model.dart';
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart' as url_launcher;

/// Director Role Dashboard:
/// - Executive overview and real-time visitor KPI metrics
/// - Personal VIP visitor log with expedited approval/rejection
/// - Quick direct contact hotlines to floor receptionist & security gate
/// - VIP Pre-approval & pass scheduling wizard integration
class DirectorDashboardView extends StatefulWidget {
  final String? directorName;
  final String? departmentName;
  final String? cabinNumber;
  final String? deskNumber;
  final String? designation;
  final bool isActive;
  final bool? canDelegate;
  final List<IndustrialVisitModel>? visits;
  final VoidCallback? onContactReceptionist;
  final VoidCallback? onOpenDelegation;
  final Function(int visitId, String action)? onDecideVisit;
  final Function(int visitId)? onAcknowledgeVisit;
  final Function(String filter)? onNavigateToVisitsWithFilter;
  final ValueChanged<int>? onNavigateToTab;

  const DirectorDashboardView({
    super.key,
    this.directorName,
    this.departmentName,
    this.cabinNumber,
    this.deskNumber,
    this.designation,
    this.isActive = true,
    this.canDelegate,
    this.visits,
    this.onContactReceptionist,
    this.onOpenDelegation,
    this.onDecideVisit,
    this.onAcknowledgeVisit,
    this.onNavigateToVisitsWithFilter,
    this.onNavigateToTab,
  });

  @override
  State<DirectorDashboardView> createState() => _DirectorDashboardViewState();
}

class _DirectorDashboardViewState extends State<DirectorDashboardView> {
  String? _activeDelegateName;
  Timer? _autoSyncTimer;
  bool _hasTriggeredTour = false;

  final GlobalKey _heroCardKey = GlobalKey();
  final GlobalKey _hrHubKey = GlobalKey();
  final GlobalKey _qaPreApproveKey = GlobalKey();
  final GlobalKey _qaMeetingsKey = GlobalKey();
  final GlobalKey _qaScannerKey = GlobalKey();
  final GlobalKey _qaPayBillsKey = GlobalKey();
  final GlobalKey _kpiRowKey = GlobalKey();
  final GlobalKey _waitingGridKey = GlobalKey();

  Future<void> _showDirectorCoachMark() async {
    await Future.delayed(const Duration(milliseconds: 450));
    if (!mounted || _hasTriggeredTour) return;
    if (!TickerMode.of(context) || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (widget.visits == null) {
      try {
        final visitStatus = context.read<IndustrialVisitBloc>().state.status;
        if (visitStatus == IndustrialVisitBlocStatus.initial ||
            visitStatus == IndustrialVisitBlocStatus.loading) {
          return;
        }
      } catch (_) {}
    }
    if (_heroCardKey.currentContext == null) return;
    _hasTriggeredTour = true;
    AsmitaCoachMark.showIfFirstTime(
      context,
      storageKey: 'has_seen_coach_mark_director_dashboard',
      steps: [
        AsmitaCoachMarkStep(
          targetKey: _heroCardKey,
          title: 'Your ID & Status',
          description:
              'View your department, cabin, desk location, and live gate check-in status.',
        ),
        if (_hrHubKey.currentContext != null)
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
        AsmitaCoachMarkStep(
          targetKey: _kpiRowKey,
          title: 'Visitor Overview',
          description:
              'Tap Total, Pending, Approved, or Inside to view matching visitor logs for today.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _waitingGridKey,
          title: 'Waiting Queue',
          description:
              'Review visitors waiting to meet you and approve, hold, or check them in.',
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.visits == null) {
      _fetchDelegationStatus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          context.read<AuthBloc?>()?.add(const AuthRefreshProfileRequested());
        } catch (_) {}
        try {
          final bloc = context.read<IndustrialVisitBloc>();
          bloc.add(const LoadIndustrialVisits());
          if (bloc.state.status != IndustrialVisitBlocStatus.initial &&
              bloc.state.status != IndustrialVisitBlocStatus.loading &&
              bloc.state.visits.isNotEmpty) {
            _showDirectorCoachMark();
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
          } catch (_) {}
        }
      });
    }
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    super.dispose();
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
                  delegate?['full_name'] as String? ??
                  delegate?['name'] as String? ??
                  outgoing['delegate_name']?.toString() ??
                  'Colleague';
            } else if (_activeDelegateName != null) {
              _activeDelegateName = null;
            }
          });
        }
      }
    } catch (_) {}
  }

  void _handleContactReceptionist(BuildContext context) {
    if (widget.onContactReceptionist != null) {
      widget.onContactReceptionist!();
    } else {
      _showContactReceptionistSheet(context);
    }
  }

  Future<void> _showPreApproveModal(BuildContext context) async {
    UserModel? user;
    try {
      final authBloc = context.read<AuthBloc?>();
      final authState = authBloc?.state;
      if (authState is AuthAuthenticated) user = authState.user;
    } catch (_) {}
    if (!PropertyRoleResolver.canIssuePasses(user)) {
      AsmitaToast.show(
        context,
        message: 'Your role does not have permission to issue visitor passes.',
        type: AsmitaToastType.error,
      );
      return;
    }
    await AsmitaPreApproveWizard.showAsModalSheet(
      context,
      title: 'Issue VIP Pass',
    );

    if (!context.mounted) return;
    context.read<IndustrialVisitBloc>().add(const LoadIndustrialVisits());
    if (user != null) {
      context.read<VisitorBloc>().add(
        LoadMyHistory(residentId: user.userId, isRefresh: true),
      );
    }
  }

  void _handleDecide(BuildContext context, int visitId, String action) {
    UserModel? user;
    try {
      final authBloc = context.read<AuthBloc?>();
      final authState = authBloc?.state;
      if (authState is AuthAuthenticated) user = authState.user;
    } catch (_) {}
    if (!PropertyRoleResolver.canApproveVisits(user)) {
      AsmitaToast.show(
        context,
        message: 'Your role does not have permission to decide visits.',
        type: AsmitaToastType.error,
      );
      return;
    }
    if (widget.onDecideVisit != null) {
      widget.onDecideVisit!(visitId, action);
    } else {
      context.read<IndustrialVisitBloc>().add(
        DecideVisitEvent(visitId: visitId, action: action),
      );
    }
  }

  void _showContactReceptionistSheet(BuildContext context) {
    UserModel? user;
    try {
      final authBloc = context.read<AuthBloc?>();
      final authState = authBloc?.state;
      if (authState is AuthAuthenticated) user = authState.user;
    } catch (_) {}
    final societyId = user?.societyId ?? 115;

    showAsmitaBottomSheet(
      context: context,
      title: 'Floor Support & Security Hotline',
      child: AsmitaHotlineSheet(societyId: societyId),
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
          amenityId: 4,
          name: 'Executive Boardroom (Floor 1)',
          type: 'booking',
          description: 'High-Speed Smart AV & Video Conferencing Boardroom',
          capacity: 16,
        ),
      ),
    );
  }

  Widget _buildHotlineTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onCall,
    bool isEmergency = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isEmergency
              ? (isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFECACA))
              : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.02),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: isEmergency
                  ? (isDark
                        ? const Color(0xFF7F1D1D).withValues(alpha: 0.35)
                        : const Color(0xFFFEE2E2))
                  : (isDark
                        ? const Color(0xFF1E3A8A).withValues(alpha: 0.3)
                        : const Color(0xFFEFF6FF)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: isEmergency
                  ? const Color(0xFFEF4444)
                  : (isDark ? const Color(0xFF60A5FA) : AsmitaPalette.deepNavy),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10.5,
                    color: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                HapticFeedback.lightImpact();
                onCall();
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isEmergency
                      ? const Color(0xFFDC2626)
                      : (isDark
                            ? const Color(0xFF2563EB)
                            : AsmitaPalette.deepNavy),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color:
                          (isEmergency
                                  ? const Color(0xFFDC2626)
                                  : (isDark
                                        ? const Color(0xFF2563EB)
                                        : AsmitaPalette.deepNavy))
                              .withValues(alpha: 0.28),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(
                      Icons.phone_in_talk_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Call',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showVisitDetailsModal(
    BuildContext context,
    IndustrialVisitModel visit,
  ) {
    AsmitaVisitorCard.showVisitDetailsSheet(context, visit);
  }

  Widget _buildVisitorPhotoAvatar(
    IndustrialVisitModel visit, {
    double size = 48,
  }) {
    final photo = visit.visitorPhotoUrl?.trim();
    final initial = visit.visitorName.isNotEmpty
        ? visit.visitorName[0].toUpperCase()
        : 'V';

    Widget initialsFallback() {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: [
              Colors.white.withValues(alpha: 0.25),
              Colors.white.withValues(alpha: 0.08),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          initial,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontWeight: FontWeight.bold,
            fontSize: size * 0.45,
            color: Colors.white,
          ),
        ),
      );
    }

    Widget content;
    if (photo == null || photo.isEmpty) {
      content = initialsFallback();
    } else if (photo.startsWith('data:image')) {
      try {
        final commaIndex = photo.indexOf(',');
        final base64Str = commaIndex != -1
            ? photo.substring(commaIndex + 1)
            : photo;
        final bytes = base64Decode(base64Str);
        content = Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => initialsFallback(),
        );
      } catch (_) {
        content = initialsFallback();
      }
    } else if (!photo.startsWith('http://') &&
        !photo.startsWith('https://') &&
        !photo.startsWith('/') &&
        photo.length > 200) {
      try {
        final bytes = base64Decode(photo);
        content = Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => initialsFallback(),
        );
      } catch (_) {
        content = initialsFallback();
      }
    } else {
      String fullUrl = photo;
      if (photo.startsWith('/')) {
        fullUrl = '${EnvConfig.baseUrl}$photo';
      }
      content = CachedNetworkImage(
        imageUrl: fullUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        placeholder: (context, url) => AsmitaSkeleton.bone(
          width: size,
          height: size,
          borderRadius: BorderRadius.circular(size / 2),
        ),
        errorWidget: (context, url, error) => initialsFallback(),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.4),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipOval(child: content),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.visits != null) {
      return _buildScaffold(context, widget.visits!, isLoading: false);
    }

    return BlocConsumer<IndustrialVisitBloc, IndustrialVisitState>(
      listener: (context, state) {
        if (state.status != IndustrialVisitBlocStatus.loading &&
            state.status != IndustrialVisitBlocStatus.initial &&
            !_hasTriggeredTour) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _showDirectorCoachMark();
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

        return _buildScaffold(context, state.visits, isLoading: isLoading);
      },
    );
  }

  Widget _buildScaffold(
    BuildContext context,
    List<IndustrialVisitModel> visits, {
    required bool isLoading,
  }) {
    final todayVisits = widget.visits != null
        ? widget.visits!.where((v) => v.isForToday).toList()
        : visits.where((v) => v.isForToday).toList();

    final totalCount = todayVisits.length;
    final pendingCount = todayVisits.where((v) => v.isPending).length;
    final approvedCount = todayVisits
        .where((v) => v.status == IndustrialVisitStatus.approved)
        .length;
    final insideCount = todayVisits
        .where((v) => v.status == IndustrialVisitStatus.checkedIn)
        .length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          // 1. Unified Primary Asmita Header with Society & Profile Hook
          AsmitaPrimaryHeader(
            allowPropertySwitching: false,
            onHotlinePressed: () => _handleContactReceptionist(context),
          ),

          // 2. Scrollable Body
          Expanded(
            child: isLoading
                ? _buildDirectorSkeleton(context)
                : AppRefresh(
                    onRefresh: () async {
                      if (widget.visits == null) {
                        final bloc = context.read<IndustrialVisitBloc>();
                        final future = bloc.stream
                            .firstWhere(
                              (s) =>
                                  s.status != IndustrialVisitBlocStatus.loading,
                            )
                            .timeout(
                              const Duration(seconds: 4),
                              onTimeout: () => bloc.state,
                            );
                        _fetchDelegationStatus();
                        try {
                          context.read<AuthBloc?>()?.add(
                            const AuthRefreshProfileRequested(),
                          );
                        } catch (_) {}
                        bloc.add(const LoadIndustrialVisits());
                        await future;
                      }
                    },
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Executive Hero Card (AsmitaEmployeeCard)
                        KeyedSubtree(
                          key: _heroCardKey,
                          child: _buildHeroCard(context),
                        ),
                        const SizedBox(height: 18),

                        // Active Delegation Status Banner (if active)
                        if (_activeDelegateName != null) ...[
                          _buildDelegationBanner(context),
                          const SizedBox(height: 12),
                        ],

                        if ((widget.departmentName ?? '')
                                .toLowerCase()
                                .contains('hr') ||
                            (widget.departmentName ?? '')
                                .toLowerCase()
                                .contains('human resource') ||
                            (widget.designation ?? '').toLowerCase().contains(
                              'hr',
                            ) ||
                            (widget.deskNumber ?? '').toLowerCase().startsWith(
                              'hr-',
                            ) ||
                            RegExp(r'\bhr\b').hasMatch(
                              (widget.directorName ?? '').toLowerCase(),
                            )) ...[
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
                                  colors: [
                                    Color(0xFF27347B),
                                    Color(0xFF3B4CB8),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(14),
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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

                        // 2. Quick Actions Grid (Square boxes matching employee style)
                        _buildQuickActionsGrid(context),
                        const SizedBox(height: 18),

                        // 3. Operational KPI Overview Metrics (4 interactive cards: Total, Pending, Approved, Inside)
                        KeyedSubtree(
                          key: _kpiRowKey,
                          child: _buildMetricsOverview(
                            context,
                            totalCount: totalCount,
                            pendingCount: pendingCount,
                            approvedCount: approvedCount,
                            insideCount: insideCount,
                          ),
                        ),
                        const SizedBox(height: 18),

                        // 4. Waiting Queue Section (Instead of visitor list)
                        KeyedSubtree(
                          key: _waitingGridKey,
                          child: _buildWaitingGrid(context, visits),
                        ),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 1. EXECUTIVE HERO CARD (Global AsmitaEmployeeCard)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildDirectorSkeleton(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AsmitaSkeleton(
      isLoading: true,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Executive ID Hero Card Skeleton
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
                      AsmitaSkeleton.pill(width: 110, height: 24),
                      AsmitaSkeleton.pill(width: 75, height: 24),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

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
            const SizedBox(height: 18),

            // 3. 4 Operational KPI Stat Cards
            Row(
              children: List.generate(
                4,
                (index) => Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: index < 3 ? 8.0 : 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AsmitaPalette.surfaceDark
                            : Colors.white,
                        borderRadius: BorderRadius.circular(14),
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
                                : const Color(
                                    0xFF0F172A,
                                  ).withValues(alpha: 0.05),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AsmitaSkeleton.text(
                            width: 32,
                            height: 20,
                            borderRadius: 4,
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
            ),
            const SizedBox(height: 18),

            // 4. Waiting Queue Section
            AsmitaSkeleton.text(width: 140, height: 16, borderRadius: 4),
            const SizedBox(height: 12),
            Column(
              children: List.generate(
                2,
                (index) => AsmitaSkeleton.visitorCard(
                  margin: const EdgeInsets.only(bottom: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroCard(BuildContext context) {
    AuthBloc? authBloc;
    try {
      authBloc = context.read<AuthBloc?>();
    } catch (_) {
      authBloc = null;
    }

    if (authBloc == null) {
      return _buildHeroCardContent(context, null);
    }

    return BlocBuilder<AuthBloc, AuthState>(
      bloc: authBloc,
      builder: (context, authState) {
        final user = authState is AuthAuthenticated ? authState.user : null;
        return _buildHeroCardContent(context, user);
      },
    );
  }

  Widget _buildHeroCardContent(BuildContext context, UserModel? user) {
    final name = (user != null && user.fullName.trim().isNotEmpty)
        ? user.fullName.trim()
        : (widget.directorName?.trim().isNotEmpty == true
              ? widget.directorName!.trim()
              : 'Executive Director');

    final desig = (user != null && user.designation.trim().isNotEmpty)
        ? user.designation.trim()
        : (widget.designation?.trim().isNotEmpty == true
              ? widget.designation!.trim()
              : 'Executive Director');

    final dept = (user != null && user.departmentName.trim().isNotEmpty)
        ? user.departmentName.trim()
        : (widget.departmentName?.trim().isNotEmpty == true
              ? widget.departmentName!.trim()
              : 'Executive Office');

    final cabin = (user != null && user.cabinCode.trim().isNotEmpty)
        ? user.cabinCode.trim()
        : (widget.cabinNumber?.trim().isNotEmpty == true
              ? widget.cabinNumber!.trim()
              : (user?.deskCode.trim().isNotEmpty == true
                    ? 'N/A'
                    : 'CAB-DIR-01'));

    final desk = (user != null && user.deskCode.trim().isNotEmpty)
        ? user.deskCode.trim()
        : (widget.deskNumber?.trim().isNotEmpty == true
              ? widget.deskNumber!.trim()
              : 'N/A');

    return AsmitaEmployeeCard(
      name: name,
      designation: desig,
      departmentName: dept,
      cabinNumber: cabin,
      deskNumber: desk,
      isActive: widget.isActive,
    );
  }

  Widget _buildDelegationBanner(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 2. QUICK ACTIONS (4 Square Icon Boxes: Pre-Approve, Meetings, Security, Pay Bills)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildQuickActionsGrid(BuildContext context) {
    final actions = <_QuickActionItemData>[
      _QuickActionItemData(
        label: 'Pre-Approve',
        icon: Icons.person_add_alt_1_rounded,
        onTap: () => _showPreApproveModal(context),
        tourKey: _qaPreApproveKey,
      ),
      _QuickActionItemData(
        label: 'Meetings',
        icon: Icons.meeting_room_rounded,
        onTap: () => _openMeetingRoomReservation(context),
        tourKey: _qaMeetingsKey,
      ),
      _QuickActionItemData(
        label: 'QR Scanner',
        icon: Icons.qr_code_scanner_rounded,
        onTap: () => _openQrScanner(context),
        tourKey: _qaScannerKey,
      ),
      _QuickActionItemData(
        label: 'Pay Bills',
        icon: Icons.receipt_long_rounded,
        onTap: () => BbpsBillPaymentsSheet.show(
          context,
          onNavigateToTab: widget.onNavigateToTab,
        ),
        tourKey: _qaPayBillsKey,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (actions.length > 5) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: actions.map((item) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: SizedBox(
                      width: 64,
                      child: _buildSquareActionBox(
                        context,
                        icon: item.icon,
                        label: item.label,
                        onTap: item.onTap,
                        boxSize: 52,
                        iconSize: 22,
                        fontSize: 10.5,
                      ),
                    ),
                  );
                }).toList(),
              ),
            );
          }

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
                child: KeyedSubtree(
                  key: item.tourKey,
                  child: _buildSquareActionBox(
                    context,
                    icon: item.icon,
                    label: item.label,
                    onTap: item.onTap,
                    boxSize: boxSize,
                    iconSize: iconSize,
                    fontSize: fontSize,
                  ),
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

  // ─────────────────────────────────────────────────────────────────────────
  // 3. OPERATIONAL KPI OVERVIEW METRICS (4 Grid/Row Cards: Total, Pending, Approved, Inside)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildMetricsOverview(
    BuildContext context, {
    required int totalCount,
    required int pendingCount,
    required int approvedCount,
    required int insideCount,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      children: [
        Expanded(
          child: _buildKpiCard(
            context,
            label: 'Total',
            count: totalCount,
            icon: Icons.groups_rounded,
            accentColor: isDark
                ? const Color(0xFF60A5FA)
                : AsmitaPalette.deepNavy,
            filterKey: 'ALL',
            onTap: () => _handleFilterTap('ALL'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildKpiCard(
            context,
            label: 'Pending',
            count: pendingCount,
            icon: Icons.pending_actions_rounded,
            accentColor: isDark
                ? const Color(0xFFF87171)
                : AsmitaPalette.actionRed,
            filterKey: 'PENDING',
            showPulse: pendingCount > 0,
            onTap: () => _handleFilterTap('PENDING'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildKpiCard(
            context,
            label: 'Approved',
            count: approvedCount,
            icon: Icons.verified_rounded,
            accentColor: isDark
                ? const Color(0xFF38BDF8)
                : const Color(0xFF1E88E5),
            filterKey: 'APPROVED',
            onTap: () => _handleFilterTap('APPROVED'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildKpiCard(
            context,
            label: 'Inside',
            count: insideCount,
            icon: Icons.meeting_room_rounded,
            accentColor: isDark
                ? const Color(0xFF34D399)
                : AsmitaPalette.successGreen,
            filterKey: 'INSIDE',
            onTap: () => _handleFilterTap('INSIDE'),
          ),
        ),
      ],
    );
  }

  void _handleFilterTap(String filterKey) {
    HapticFeedback.selectionClick();
    if (widget.onNavigateToVisitsWithFilter != null) {
      widget.onNavigateToVisitsWithFilter!(filterKey);
    } else {
      widget.onNavigateToTab?.call(1);
    }
  }

  Widget _buildKpiCard(
    BuildContext context, {
    required String label,
    required int count,
    required IconData icon,
    required Color accentColor,
    required String filterKey,
    required VoidCallback onTap,
    bool showPulse = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF1E293B)
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark
                ? const Color(0xFF334155)
                : Theme.of(context).dividerColor,
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Premium Squircle Icon Container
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
              '$count',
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
                style: const TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: AsmitaPalette.textLight,
                ),
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWaitingGrid(
    BuildContext context,
    List<IndustrialVisitModel> visits,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final waitingVisits = visits
        .where(
          (v) =>
              v.isPending ||
              (v.heldAtGate &&
                  v.status == IndustrialVisitStatus.approved &&
                  !v.isCheckedIn),
        )
        .toList();

    // Sort by oldest arrival first
    waitingVisits.sort((a, b) {
      final aTime = a.checkInAt ?? a.createdAt ?? DateTime.now();
      final bTime = b.checkInAt ?? b.createdAt ?? DateTime.now();
      return aTime.compareTo(bTime);
    });

    // If no one is waiting, show a clean label to indicate no one's waiting
    if (waitingVisits.isEmpty) {
      return _buildEmptyWaitingCard(context, isDark);
    }

    // When there is waiting: show Name, waiting since, and queue waiting after them
    final firstVisit = waitingVisits.first;
    final firstTime =
        firstVisit.checkInAt ?? firstVisit.createdAt ?? DateTime.now();
    final diff = DateTime.now().difference(firstTime);
    final String waitingSinceDuration;
    if (diff.inMinutes < 60) {
      waitingSinceDuration = '${diff.inMinutes.clamp(1, 999)} mins';
    } else {
      waitingSinceDuration = '${diff.inHours}h ${diff.inMinutes % 60}m';
    }
    final waitingSinceTime = DateFormat('hh:mm a').format(firstTime);

    final queueAfterThem = waitingVisits.skip(1).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            // Left Column: Who is Waiting (Name)
            Expanded(
              child: InkWell(
                onTap: () => _showVisitDetailsModal(context, firstVisit),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Theme.of(context).dividerColor,
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.15 : 0.03,
                        ),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color:
                                  (isDark
                                          ? const Color(0xFF60A5FA)
                                          : AsmitaPalette.deepNavy)
                                      .withValues(alpha: isDark ? 0.15 : 0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.people_alt_rounded,
                              color: isDark
                                  ? const Color(0xFF60A5FA)
                                  : AsmitaPalette.deepNavy,
                              size: 18,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (isDark
                                          ? const Color(0xFF60A5FA)
                                          : AsmitaPalette.deepNavy)
                                      .withValues(alpha: isDark ? 0.15 : 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${waitingVisits.length} Waiting',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? const Color(0xFF60A5FA)
                                    : AsmitaPalette.deepNavy,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Who is Waiting',
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AsmitaPalette.textDarkModeMuted
                              : AsmitaPalette.textLight,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          firstVisit.visitorName,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AsmitaPalette.textDarkModeMain
                                : AsmitaPalette.textDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        firstVisit.departmentName ??
                            (firstVisit.purpose ?? 'VIP Visitor'),
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          color: isDark
                              ? AsmitaPalette.textDarkModeMuted
                              : AsmitaPalette.textLight,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Right Column: Waiting Since
            Expanded(
              child: InkWell(
                onTap: () => _showVisitDetailsModal(context, firstVisit),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Theme.of(context).dividerColor,
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.15 : 0.03,
                        ),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color:
                                  (isDark
                                          ? const Color(0xFF60A5FA)
                                          : AsmitaPalette.deepNavy)
                                      .withValues(alpha: isDark ? 0.15 : 0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.timer_outlined,
                              color: isDark
                                  ? const Color(0xFF60A5FA)
                                  : AsmitaPalette.deepNavy,
                              size: 18,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AsmitaPalette.actionRed.withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Active Wait',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AsmitaPalette.actionRed,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Waiting Since',
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AsmitaPalette.textDarkModeMuted
                              : AsmitaPalette.textLight,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          waitingSinceDuration,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AsmitaPalette.textDarkModeMain
                                : AsmitaPalette.deepNavy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Arrival: $waitingSinceTime',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          color: isDark
                              ? AsmitaPalette.textDarkModeMuted
                              : AsmitaPalette.textLight,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),

        // Queue waiting after them
        const SizedBox(height: 14),
        if (queueAfterThem.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AsmitaPalette.actionRed,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Queue Waiting After Them (${queueAfterThem.length})',
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AsmitaPalette.textDarkModeMain
                                : AsmitaPalette.textDark,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${queueAfterThem.length} in line',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AsmitaPalette.actionRed,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...queueAfterThem
                    .take(3)
                    .map((v) => _buildWaitingQueueItem(context, v, isDark)),
              ],
            ),
          ),
        ] else ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AsmitaPalette.successGreen.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: AsmitaPalette.successGreen,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Queue Waiting After Them',
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AsmitaPalette.textDarkModeMuted
                              : AsmitaPalette.textLight,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'No one waiting after ${firstVisit.visitorName} • First in line',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          color: isDark
                              ? AsmitaPalette.textDarkModeMain
                              : AsmitaPalette.textDark,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AsmitaPalette.surfaceDark
                        : AsmitaPalette.systemBG,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '0 in line',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AsmitaPalette.textDarkModeMuted
                          : AsmitaPalette.textLight,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildEmptyWaitingCard(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color:
                      (isDark
                              ? const Color(0xFF60A5FA)
                              : AsmitaPalette.deepNavy)
                          .withValues(alpha: isDark ? 0.15 : 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.people_outline_rounded,
                  color: isDark
                      ? const Color(0xFF60A5FA)
                      : AsmitaPalette.deepNavy,
                  size: 20,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AsmitaPalette.successGreen.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AsmitaPalette.successGreen.withValues(alpha: 0.25),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 12,
                      color: AsmitaPalette.successGreen,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Queue Clear',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AsmitaPalette.successGreen,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Who is Waiting',
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? AsmitaPalette.textDarkModeMuted
                  : AsmitaPalette.textLight,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            "No one's waiting",
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AsmitaPalette.textDarkModeMain
                  : AsmitaPalette.textDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Reception queue empty • All entry gates clear',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              color: isDark
                  ? AsmitaPalette.textDarkModeMuted
                  : AsmitaPalette.textLight,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWaitingQueueItem(
    BuildContext context,
    IndustrialVisitModel visit,
    bool isDark,
  ) {
    final arrivalTime = visit.checkInAt ?? visit.createdAt ?? DateTime.now();
    final diff = DateTime.now().difference(arrivalTime);
    final diffStr = diff.inMinutes < 60
        ? '${diff.inMinutes.clamp(1, 999)}m ago'
        : '${diff.inHours}h ago';

    return InkWell(
      onTap: () => _showVisitDetailsModal(context, visit),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDark ? AsmitaPalette.surfaceDark : AsmitaPalette.systemBG,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Row(
          children: [
            // Left: Avatar + Details
            _buildVisitorPhotoAvatar(visit, size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    visit.visitorName,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      color: isDark
                          ? AsmitaPalette.textDarkModeMain
                          : AsmitaPalette.textDark,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${visit.departmentName ?? 'Guest'} • ${visit.purpose ?? 'Visit'}',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10.5,
                      color: isDark
                          ? AsmitaPalette.textDarkModeMuted
                          : AsmitaPalette.textLight,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Right: Waiting time & Decisions
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AsmitaPalette.actionRed.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    diffStr,
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: AsmitaPalette.actionRed,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => _handleDecide(context, visit.id, 'REJECT'),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AsmitaPalette.actionRed.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Decline',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AsmitaPalette.actionRed,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      onTap: () => _handleDecide(context, visit.id, 'APPROVE'),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF2563EB)
                              : AsmitaPalette.deepNavy,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Admit',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // FUNCTIONAL MODAL: ISSUE VIP PASS (Integrated into Pre-Approve Wizard toggle)

  void _openQrScanner(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const EmployeeGateAttendanceScannerScreen(),
      ),
    );
  }

  // =========================================================================
  // FUNCTIONAL MODAL: SECURITY COMMAND
  // =========================================================================
  void showSecurityModal(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    UserModel? user;
    try {
      final authBloc = context.read<AuthBloc?>();
      final authState = authBloc?.state;
      if (authState is AuthAuthenticated) user = authState.user;
    } catch (_) {}
    final societyId = user?.societyId ?? 114;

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
      title: 'Campus Security Command',
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Direct hotline connection to campus security gates and escort control desks.',
              style: TextStyle(fontSize: 12, color: AsmitaPalette.textLight),
            ),
            const SizedBox(height: 16),
            _buildHotlineTile(
              context,
              icon: Icons.shield_rounded,
              title: 'Gate 1 Security Control',
              subtitle: 'Ext: 104 • Main Entrance & VIP Escorts',
              onCall: () {
                Navigator.pop(context);
                _callContact('Gate 1 Security', '+919820110104');
              },
            ),
            const SizedBox(height: 8),
            _buildHotlineTile(
              context,
              icon: Icons.support_agent_rounded,
              title: 'Floor 8 Executive Reception',
              subtitle: 'Ext: 101 • Dedicated Director Support',
              onCall: () {
                Navigator.pop(context);
                _callContact('Floor Reception', '+919820110101');
              },
            ),
            const SizedBox(height: 8),
            _buildHotlineTile(
              context,
              icon: Icons.admin_panel_settings_rounded,
              title: 'Chief Security Officer (CSO)',
              subtitle: 'Ext: 100 • Head of Campus Security',
              onCall: () {
                Navigator.pop(context);
                _callContact('Campus CSO', '+919820110100');
              },
            ),
            const SizedBox(height: 8),
            _buildHotlineTile(
              context,
              icon: Icons.emergency_rounded,
              title: 'Campus Emergency & Medical',
              subtitle: 'Ext: 999 • Rapid Response Team',
              isEmergency: true,
              onCall: () {
                Navigator.pop(context);
                _callContact('Emergency Response', '+919820110911');
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Divider(
                height: 1,
                thickness: 1,
                color: isDark
                    ? const Color(0xFF334155)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            Row(
              children: [
                Icon(
                  Icons.flash_on_rounded,
                  size: 15,
                  color: isDark
                      ? const Color(0xFF60A5FA)
                      : AsmitaPalette.deepNavy,
                ),
                const SizedBox(width: 6),
                Text(
                  'Quick Security Dispatches',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                // VIP Escort Dispatch Card
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Navigator.pop(context);
                        try {
                          final dio = AsmitaDioClient(
                            SecureStorageService(),
                          ).dio;
                          dio
                              .post(
                                '${EnvConfig.baseUrl}/app-api/security/dispatch',
                                data: {
                                  'society_id': societyId,
                                  'type': 'VIP_ESCORT',
                                  'destination': 'Gate 1 Main Portico',
                                  'priority': 'HIGH',
                                },
                              )
                              .ignore();
                        } catch (_) {}

                        AsmitaToast.show(
                          context,
                          message:
                              'VIP Escort Officer dispatched to Gate 1 Main Portico.',
                          type: AsmitaToastType.success,
                        );
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF334155)
                                : const Color(0xFFCBD5E1),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.2 : 0.03,
                              ),
                              blurRadius: 4,
                              offset: const Offset(0, 1.5),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color:
                                    (isDark
                                            ? const Color(0xFF60A5FA)
                                            : AsmitaPalette.deepNavy)
                                        .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.person_pin_circle_rounded,
                                size: 16,
                                color: isDark
                                    ? const Color(0xFF60A5FA)
                                    : AsmitaPalette.deepNavy,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Request Escort',
                                    style: TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    'Gate 1 Portico',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 9.5,
                                      color: isDark
                                          ? const Color(0xFF94A3B8)
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Express Lane Alert Card
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Navigator.pop(context);
                        try {
                          final dio = AsmitaDioClient(
                            SecureStorageService(),
                          ).dio;
                          dio
                              .post(
                                '${EnvConfig.baseUrl}/app-api/security/dispatch',
                                data: {
                                  'society_id': societyId,
                                  'type': 'EXPRESS_CLEARANCE',
                                  'destination': 'All Security Gates',
                                  'priority': 'HIGH',
                                },
                              )
                              .ignore();
                        } catch (_) {}

                        AsmitaToast.show(
                          context,
                          message:
                              'Priority Express clearance alert transmitted to all gates.',
                          type: AsmitaToastType.info,
                        );
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF450A0A).withValues(alpha: 0.3)
                              : const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF7F1D1D)
                                : const Color(0xFFFECACA),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.2 : 0.03,
                              ),
                              blurRadius: 4,
                              offset: const Offset(0, 1.5),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFFEF4444,
                                ).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.notification_important_rounded,
                                size: 16,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Express Lane',
                                    style: TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? const Color(0xFFFCA5A5)
                                          : const Color(0xFF991B1B),
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    'Clear All Gates',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 9.5,
                                      color: isDark
                                          ? const Color(0xFFF87171)
                                          : const Color(0xFFDC2626),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _callContact(String title, String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\s+'), '');
    final uri = Uri.parse('tel:$cleanPhone');
    try {
      final launched = await url_launcher.launchUrl(uri);
      if (!launched && mounted) {
        AsmitaToast.show(
          context,
          message: 'Calling $title: $phone',
          type: AsmitaToastType.info,
        );
      }
    } catch (_) {
      if (mounted) {
        AsmitaToast.show(
          context,
          message: 'Connecting to $title: $phone',
          type: AsmitaToastType.info,
        );
      }
    }
  }
}

class _QuickActionItemData {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final GlobalKey? tourKey;

  const _QuickActionItemData({
    required this.label,
    required this.icon,
    required this.onTap,
    this.tourKey,
  });
}
