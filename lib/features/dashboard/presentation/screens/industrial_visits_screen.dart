import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/design_system.dart';
import '../../../../core/widgets/app_skeleton.dart';
import '../../../../core/widgets/asmita_primary_header.dart';
import '../../../../core/widgets/asmita_coach_mark.dart';
import '../../../../core/widgets/asmita_toast.dart';
import '../../../../core/widgets/asmita_animated_refresh.dart';
import '../../../../core/widgets/asmita_visitor_card.dart';
import '../../../../core/widgets/asmita_bottom_nav_bar.dart';
import '../../widgets/asmita_pre_approve_wizard.dart';
import '../../../auth/bloc/auth_bloc.dart';
import '../../../auth/bloc/auth_state.dart';
import '../../../visitor_management/bloc/visitor_bloc.dart';
import '../../../visitor_management/bloc/visitor_event.dart';
import '../../../visitor_management/bloc/industrial_visit_bloc.dart';
import '../../../visitor_management/bloc/industrial_visit_event.dart';
import '../../../visitor_management/bloc/industrial_visit_state.dart';
import '../../../visitor_management/data/models/industrial_visit_model.dart';
import '../../../../core/utils/property_role_resolver.dart';
import '../../../visitor_management/presentation/widgets/receptionist_reassign_sheet.dart';
import '../../../visitor_management/presentation/widgets/check_in_verification_sheet.dart';

class IndustrialVisitsScreen extends StatefulWidget {
  final VoidCallback? onBack;
  final String initialFilter;
  final bool isActive;

  const IndustrialVisitsScreen({
    super.key,
    this.onBack,
    this.initialFilter = 'ALL',
    this.isActive = true,
  });

  @override
  State<IndustrialVisitsScreen> createState() => _IndustrialVisitsScreenState();
}

class _IndustrialVisitsScreenState extends State<IndustrialVisitsScreen> {
  late String _selectedFilter;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  final Set<int> _acknowledgedIds = {};
  final Map<int, String> _processingActions = {};
  Timer? _tickerTimer;
  final GlobalKey _kpiRowKey = GlobalKey();
  final GlobalKey _totalCardKey = GlobalKey();
  final GlobalKey _pendingCardKey = GlobalKey();
  final GlobalKey _approvedCardKey = GlobalKey();
  final GlobalKey _insideCardKey = GlobalKey();
  final GlobalKey _firstVisitorCardKey = GlobalKey();
  final GlobalKey _updatePtmKey = GlobalKey();
  final GlobalKey _searchBarKey = GlobalKey();
  final GlobalKey _fabKey = GlobalKey();
  final GlobalKey _checkInKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _selectedFilter = widget.initialFilter;
    // Periodic ticker so timestamps and relative countdowns update dynamically
    _tickerTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        context.read<IndustrialVisitBloc>().add(const LoadIndustrialVisits());
      } catch (_) {}
      if (widget.isActive) {
        _maybeShowTour();
      }
    });
  }

  Future<void> _maybeShowTour() async {
    await Future.delayed(const Duration(milliseconds: 350));
    if (!mounted || !widget.isActive) return;
    if (!TickerMode.of(context) || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    AsmitaCoachMark.showIfFirstTime(
      context,
      storageKey: 'has_seen_coach_mark_visits_passes',
      steps: [
        if (_searchBarKey.currentContext != null)
          AsmitaCoachMarkStep(
            targetKey: _searchBarKey,
            title: 'Search Visits & Passes',
            description:
                'Quickly find any visitor by name, company, pass code, or vehicle number.',
          ),
        AsmitaCoachMarkStep(
          targetKey: _totalCardKey,
          title: 'Total Visits',
          description:
              'View all scheduled, pending, approved, and active visitor passes in one place.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _pendingCardKey,
          title: 'Pending Approvals',
          description:
              'Tap Pending to review and approve or decline incoming visitor requests.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _approvedCardKey,
          title: 'Approved Passes',
          description:
              'Filter passes that are approved and awaiting visitor arrival at the gate.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _insideCardKey,
          title: 'Currently Inside',
          description:
              'Track visitors who have checked in and are currently on campus.',
        ),
        if (_firstVisitorCardKey.currentContext != null)
          AsmitaCoachMarkStep(
            targetKey: _firstVisitorCardKey,
            title: 'Visitor Pass Card',
            description:
                'View visitor details, tap QR to open the digital pass, or copy the Security Key.',
          ),
        if (_updatePtmKey.currentContext != null)
          AsmitaCoachMarkStep(
            targetKey: _updatePtmKey,
            title: 'Update / Assign PTM',
            description:
                'Assign or update the Person To Meet (host), cabin, or desk for this visitor.',
          ),
        if (_checkInKey.currentContext != null)
          AsmitaCoachMarkStep(
            targetKey: _checkInKey,
            title: 'Check In Visitor',
            description:
                'Tap Check In to mark the visitor as arrived inside the premises.',
          ),
        if (_fabKey.currentContext != null)
          AsmitaCoachMarkStep(
            targetKey: _fabKey,
            title: 'Quick Pre-Approve',
            description:
                'Tap + anytime to pre-approve a visitor, delivery, cab, or contractor.',
            isCircle: true,
          ),
      ],
    );
  }

  @override
  void didUpdateWidget(covariant IndustrialVisitsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFilter != widget.initialFilter) {
      setState(() {
        _selectedFilter = widget.initialFilter;
      });
    }
    if (!oldWidget.isActive && widget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maybeShowTour();
      });
    }
  }

  @override
  void dispose() {
    _tickerTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _showPreApproveModal(BuildContext context) async {
    final authState = context.read<AuthBloc>().state;
    bool isStaff = false;
    if (authState is AuthAuthenticated) {
      final user = authState.user;
      final rawRole = authState.sessionRole.isNotEmpty == true
          ? authState.sessionRole
          : (user.systemRole?.isNotEmpty == true
              ? user.systemRole
              : user.primaryRole);
      final role = PropertyRoleResolver.normalizeRole(
        rawRole,
        scope: user.roleScope,
        power: user.rolePower,
        isIndustrial: true,
      );
      isStaff = role == 'receptionist' || role == 'guard';
    }

    await AsmitaPreApproveWizard.showAsModalSheet(
      context,
      isGuardMode: isStaff,
      title: isStaff ? 'New Walk-in Visitor' : 'Schedule Visitor',
      subtitle: isStaff ? 'Record lobby guest entry details' : null,
    );

    if (!context.mounted) return;
    context.read<IndustrialVisitBloc>().add(const LoadIndustrialVisits());
    if (authState is AuthAuthenticated) {
      context.read<VisitorBloc>().add(
        LoadMyHistory(residentId: authState.user.userId, isRefresh: true),
      );
    }
  }

  bool _canUserApproveVisit(BuildContext context, IndustrialVisitModel visit) {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is! AuthAuthenticated) return false;
      final user = authState.user;
      final role = PropertyRoleResolver.normalizeRole(
        user.primaryRole,
        scope: user.roleScope,
        power: user.rolePower,
        isIndustrial: true,
      );

      // Receptionists and Guards never approve/deny host visitor passes
      if (role == 'receptionist' || role == 'guard') {
        return false;
      }

      // Host themselves, assigned user, or designated current approver (delegatee) can approve
      if (visit.hostUserId != null && visit.hostUserId == user.userId) {
        return true;
      }
      if (visit.assignedToUserId != null && visit.assignedToUserId == user.userId) {
        return true;
      }
      if (visit.currentApproverUserId != null && visit.currentApproverUserId == user.userId) {
        return true;
      }
      if (visit.isDelegatedApproval) {
        return true;
      }

      // Directors, CSOs, and Admins can manage / approve campus visits
      return PropertyRoleResolver.canApproveVisits(user);
    } catch (_) {
      return false;
    }
  }

  void _showVisitDetailsModal(
    BuildContext context,
    IndustrialVisitModel visit,
  ) {
    AsmitaVisitorCard.showVisitDetailsSheet(context, visit);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final authState = context.watch<AuthBloc>().state;
    bool isStaff = false;
    if (authState is AuthAuthenticated) {
      final user = authState.user;
      final rawRole = authState.sessionRole.isNotEmpty == true
          ? authState.sessionRole
          : (user.systemRole?.isNotEmpty == true
              ? user.systemRole
              : user.primaryRole);
      final role = PropertyRoleResolver.normalizeRole(
        rawRole,
        scope: user.roleScope,
        power: user.rolePower,
        isIndustrial: true,
      );
      isStaff = role == 'receptionist' || role == 'guard';
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      bottomNavigationBar: Navigator.canPop(context)
          ? AsmitaBottomNavBar(
              currentIndex: 1,
              onTap: (_) => Navigator.pop(context),
            )
          : null,
      floatingActionButton: Padding(
        padding: EdgeInsets.only(
          bottom: AsmitaBottomNavBar.fabBottomPadding(context),
        ),
        child: FloatingActionButton(
          key: _fabKey,
          heroTag: null,
          onPressed: () => _showPreApproveModal(context),
          tooltip: isStaff ? 'New Walk-in' : 'Schedule',
          backgroundColor: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF2563EB)
              : AsmitaPalette.deepNavy,
          foregroundColor: Colors.white,
          elevation: 3,
          child: Icon(
            isStaff ? Icons.person_add_rounded : Icons.add_rounded,
            size: 22,
          ),
        ),
      ),
      body: Column(
        children: [
          // 1. Unified Primary Asmita Header (Property Consistent)
          AsmitaPrimaryHeader(
            subtitleOverride: 'Visits & Passes',
            allowPropertySwitching: false,
            showBackButton: widget.onBack != null || Navigator.canPop(context),
            onBackPressed: widget.onBack,
          ),

          // 2. Scrollable Content Body with Bloc Consumer
          Expanded(
            child: BlocConsumer<IndustrialVisitBloc, IndustrialVisitState>(
              listener: (context, state) {
                if (state.status == IndustrialVisitBlocStatus.actionSuccess ||
                    state.status == IndustrialVisitBlocStatus.error ||
                    state.status == IndustrialVisitBlocStatus.loaded) {
                  if (mounted && _processingActions.isNotEmpty) {
                    setState(() {
                      _processingActions.clear();
                    });
                  }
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
                final isInitialLoading =
                    state.status == IndustrialVisitBlocStatus.initial;

                if (isInitialLoading) {
                  return _buildIndustrialVisitsSkeleton(context);
                }

                // Filter visits to current day only (resets automatically at 00:00)
                final todayVisits = state.visits
                    .where((v) => v.isForToday)
                    .toList();

                final filteredVisits = todayVisits.where((v) {
                  if (_selectedFilter == 'PENDING' && !v.isPending) {
                    return false;
                  }
                  if (_selectedFilter == 'APPROVED' &&
                      v.status != IndustrialVisitStatus.approved) {
                    return false;
                  }
                  if (_selectedFilter == 'INSIDE' &&
                      v.status != IndustrialVisitStatus.checkedIn) {
                    return false;
                  }
                  if (_selectedFilter == 'COMPLETED' &&
                      v.status != IndustrialVisitStatus.checkedOut) {
                    return false;
                  }

                  if (_searchQuery.isNotEmpty) {
                    final q = _searchQuery.toLowerCase();
                    final matchName = v.visitorName.toLowerCase().contains(q);
                    final org = v.deliveryCompany ?? v.purpose ?? '';
                    final matchOrg = org.toLowerCase().contains(q);
                    final matchDept = (v.departmentName ?? '')
                        .toLowerCase()
                        .contains(q);
                    final matchPass = (v.passCode ?? '').toLowerCase().contains(
                      q,
                    );
                    final matchVehicle = (v.vehicleNumber ?? '')
                        .toLowerCase()
                        .contains(q);
                    return matchName ||
                        matchOrg ||
                        matchDept ||
                        matchPass ||
                        matchVehicle;
                  }
                  return true;
                }).toList();

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  slivers: [
                    AsmitaAnimatedRefresh(
                      onRefresh: () async {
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
                        bloc.add(const LoadIndustrialVisits());
                        final authState = context.read<AuthBloc>().state;
                        if (authState is AuthAuthenticated) {
                          context.read<VisitorBloc>().add(
                            LoadMyHistory(
                              residentId: authState.user.userId,
                              isRefresh: true,
                            ),
                          );
                        }
                        await future;
                      },
                    ),

                    // Search Box
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E293B)
                                : Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF334155)
                                  : Theme.of(context).dividerColor,
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: isDark ? 0.25 : 0.03,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: TextField(
                            key: _searchBarKey,
                            controller: _searchController,
                            onChanged: (val) =>
                                setState(() => _searchQuery = val.trim()),
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              color: isDark
                                  ? Colors.white
                                  : AsmitaPalette.textDark,
                            ),
                            decoration: InputDecoration(
                              hintText:
                                  'Search visitor, company, pass code, vehicle...',
                              hintStyle: TextStyle(
                                fontSize: 13,
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : AsmitaPalette.textLight,
                              ),
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                size: 20,
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : AsmitaPalette.textLight,
                              ),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: Icon(
                                        Icons.clear_rounded,
                                        size: 18,
                                        color: isDark
                                            ? const Color(0xFF94A3B8)
                                            : AsmitaPalette.textLight,
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              filled: false,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Top KPI Stat Metrics Cards (Interactive Filter Cards)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                        child: _buildKpiMetrics(context, todayVisits),
                      ),
                    ),

                    // Visitor Items or Empty State
                    if (filteredVisits.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 20, 16, 120),
                          child: _buildEmptyState(context),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 200),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final visit = filteredVisits[index];
                            final item = _buildVisitItem(
                              context,
                              visit,
                              isFirstItem: index == 0,
                            );
                            if (index == 0) {
                              return KeyedSubtree(
                                key: _firstVisitorCardKey,
                                child: item,
                              );
                            }
                            return item;
                          }, childCount: filteredVisits.length),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIndustrialVisitsSkeleton(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AsmitaSkeleton(
      isLoading: true,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Search Box Skeleton
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(14),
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
              child: Row(
                children: [
                  AsmitaSkeleton.circle(size: 20),
                  const SizedBox(width: 12),
                  AsmitaSkeleton.text(width: 160, height: 13, borderRadius: 3),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 2. 4 KPI Metrics Row
            Row(
              children: List.generate(
                4,
                (index) => Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: index < 3 ? 8.0 : 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                      decoration: BoxDecoration(
                        color: isDark ? AsmitaPalette.surfaceDark : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? AsmitaPalette.borderGreyDark : const Color(0xFFE2E8F0),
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
                        children: [
                          AsmitaSkeleton.circle(size: 20),
                          const SizedBox(height: 6),
                          AsmitaSkeleton.text(width: 28, height: 16, borderRadius: 3),
                          const SizedBox(height: 4),
                          AsmitaSkeleton.text(width: 44, height: 11, borderRadius: 3),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 3. Visitor Cards
            ...List.generate(
              3,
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

  Widget _buildKpiMetrics(
    BuildContext context,
    List<IndustrialVisitModel> visits,
  ) {
    final pendingCount = visits.where((v) => v.isPending).length;
    final approvedCount = visits
        .where((v) => v.status == IndustrialVisitStatus.approved)
        .length;
    final insideCount = visits
        .where((v) => v.status == IndustrialVisitStatus.checkedIn)
        .length;
    final totalCount = visits.length;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      key: _kpiRowKey,
      children: [
        Expanded(
          key: _totalCardKey,
          child: _buildKpiCard(
            context,
            label: 'Total',
            count: totalCount,
            icon: Icons.groups_rounded,
            accentColor: isDark
                ? const Color(0xFF60A5FA)
                : AsmitaPalette.deepNavy,
            filterKey: 'ALL',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          key: _pendingCardKey,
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
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          key: _approvedCardKey,
          child: _buildKpiCard(
            context,
            label: 'Approved',
            count: approvedCount,
            icon: Icons.verified_rounded,
            accentColor: isDark
                ? const Color(0xFF38BDF8)
                : const Color(0xFF1E88E5),
            filterKey: 'APPROVED',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          key: _insideCardKey,
          child: _buildKpiCard(
            context,
            label: 'Inside',
            count: insideCount,
            icon: Icons.meeting_room_rounded,
            accentColor: isDark
                ? const Color(0xFF34D399)
                : AsmitaPalette.successGreen,
            filterKey: 'INSIDE',
          ),
        ),
      ],
    );
  }

  Widget _buildKpiCard(
    BuildContext context, {
    required String label,
    required int count,
    required IconData icon,
    required Color accentColor,
    required String filterKey,
    bool showPulse = false,
  }) {
    final isSelected = _selectedFilter == filterKey;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _selectedFilter = filterKey;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark
                    ? accentColor.withValues(alpha: 0.18)
                    : accentColor.withValues(alpha: 0.08))
              : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? accentColor
                : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            width: isSelected ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? accentColor.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.02),
              blurRadius: isSelected ? 8 : 4,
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
                  color: accentColor.withValues(
                    alpha: isSelected ? 0.45 : 0.18,
                  ),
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
                color: isSelected
                    ? accentColor
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? accentColor : AsmitaPalette.textLight,
                ),
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _buildActiveFilterHeader(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    String filterLabel;
    Color filterColor;
    IconData filterIcon;

    switch (_selectedFilter) {
      case 'PENDING':
        filterLabel = 'Pending Approvals';
        filterColor = isDark
            ? const Color(0xFFF87171)
            : AsmitaPalette.actionRed;
        filterIcon = Icons.pending_actions_rounded;
        break;
      case 'APPROVED':
        filterLabel = 'Approved Passes';
        filterColor = isDark
            ? const Color(0xFF38BDF8)
            : const Color(0xFF1E88E5);
        filterIcon = Icons.verified_rounded;
        break;
      case 'INSIDE':
        filterLabel = 'Checked Inside HQ';
        filterColor = isDark
            ? const Color(0xFF34D399)
            : AsmitaPalette.successGreen;
        filterIcon = Icons.meeting_room_rounded;
        break;
      default:
        filterLabel = _selectedFilter;
        filterColor = isDark ? const Color(0xFF60A5FA) : AsmitaPalette.deepNavy;
        filterIcon = Icons.filter_alt_rounded;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: filterColor.withValues(alpha: isDark ? 0.2 : 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: filterColor.withValues(alpha: 0.35),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(filterIcon, size: 14, color: filterColor),
                const SizedBox(width: 6),
                Text(
                  filterLabel,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: filterColor,
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _selectedFilter = 'ALL');
                  },
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filterColor.withValues(alpha: 0.2),
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 12,
                      color: filterColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          TextButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              setState(() => _selectedFilter = 'ALL');
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Show All',
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDark ? const Color(0xFF60A5FA) : AsmitaPalette.deepNavy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final navColor = isDark ? const Color(0xFF60A5FA) : AsmitaPalette.deepNavy;
    String emptyTitle = 'No Visitors Found';
    String emptySubtitle =
        'There are no visitor records matching your filter criteria.';
    IconData emptyIcon = Icons.badge_outlined;

    if (_selectedFilter == 'PENDING') {
      emptyTitle = 'All Caught Up!';
      emptySubtitle =
          'There are currently no visitors awaiting entry approval.';
      emptyIcon = Icons.done_all_rounded;
    } else if (_selectedFilter == 'INSIDE') {
      emptyTitle = 'Campus Clear';
      emptySubtitle =
          'No active visitors are currently checked inside the premises.';
      emptyIcon = Icons.domain_verification_rounded;
    } else if (_selectedFilter == 'APPROVED') {
      emptyTitle = 'No Approved Passes';
      emptySubtitle =
          'No upcoming approved passes found. Schedule a pass in seconds.';
      emptyIcon = Icons.event_available_rounded;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 44, 20, 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: navColor.withValues(alpha: isDark ? 0.15 : 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(emptyIcon, size: 42, color: navColor),
          ),
          const SizedBox(height: 14),
          Text(
            emptyTitle,
            style: const TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            emptySubtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: AsmitaPalette.textLight,
            ),
          ),
        ],
      ),
    );
  }

  void _resendApproval(BuildContext context, IndustrialVisitModel visit) {
    try {
      context.read<IndustrialVisitBloc>().add(
        DecideVisitEvent(visitId: visit.id, action: 'RESEND'),
      );
      AsmitaToast.show(
        context,
        message: 'Approval request resent to host',
        type: AsmitaToastType.success,
      );
    } catch (e) {
      AsmitaToast.show(
        context,
        message: 'Failed to resend request',
        type: AsmitaToastType.error,
      );
    }
  }

  Widget _buildVisitItem(
    BuildContext context,
    IndustrialVisitModel visit, {
    bool isFirstItem = false,
  }) {
    final isPending = visit.isPending;
    final isAck = _acknowledgedIds.contains(visit.id) || (visit.isAcknowledged == true);
    final expiryTime = visit.passCodeExpiresAt;
    final isExpired =
        visit.status == IndustrialVisitStatus.expired ||
        (expiryTime != null && expiryTime.isBefore(DateTime.now()));
    final isWithin30Min = expiryTime != null
        ? DateTime.now().difference(expiryTime).inMinutes.abs() <= 30
        : (visit.createdAt != null &&
            DateTime.now().difference(visit.createdAt!).inMinutes.abs() <= 30);
    final canResend = isExpired && isWithin30Min;
    final canApprove = _canUserApproveVisit(context, visit);

    // Resolve user role
    final authState = context.read<AuthBloc>().state;
    String userRole = '';
    if (authState is AuthAuthenticated) {
      userRole = PropertyRoleResolver.normalizeRole(
        authState.user.primaryRole,
        scope: authState.user.roleScope,
        power: authState.user.rolePower,
        isIndustrial: true,
      );
    }

    final isReceptionist = userRole == 'receptionist';
    final isGuard = userRole == 'guard';

    final isCheckingIn = _processingActions[visit.id] == 'CHECK_IN';
    final isCheckingOut = _processingActions[visit.id] == 'CHECK_OUT';
    final isForwarding = _processingActions[visit.id] == 'FORWARD';

    // Dynamic receptionist front-desk actions (Only for active non-terminal visits)
    Widget? bottomActions;
    final isTerminal = isExpired ||
        visit.status == IndustrialVisitStatus.checkedOut ||
        visit.status == IndustrialVisitStatus.rejected ||
        visit.status == IndustrialVisitStatus.cancelled;

    if (isReceptionist && !isTerminal) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      bottomActions = Row(
        children: [
          // PTM update/assign button (Receptionist desk action - secondary corporate outlined style)
          Expanded(
            child: Material(
              key: isFirstItem ? _updatePtmKey : null,
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  ReceptionistReassignSheet.show(
                    context,
                    visit: visit,
                    societyId: visit.propertyId,
                    onConfirmReassign: (assignedUser, cabin, desk) {
                      try {
                        context.read<IndustrialVisitBloc>().add(
                          DecideVisitEvent(
                            visitId: visit.id,
                            action: 'REASSIGN',
                            assignedUserId: assignedUser,
                            cabinId: cabin,
                            deskId: desk,
                          ),
                        );
                        AsmitaToast.show(
                          context,
                          message: 'Visitor successfully reassigned!',
                          type: AsmitaToastType.success,
                        );
                      } catch (_) {}
                    },
                  );
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1E293B)
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF334155)
                          : const Color(0xFFCBD5E1),
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.swap_horiz_rounded,
                        size: 15,
                        color: isDark ? const Color(0xFF93C5FD) : AsmitaPalette.deepNavy,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          visit.hostName != null && visit.hostName!.isNotEmpty
                              ? 'Update PTM'
                              : 'Assign PTM',
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isDark ? const Color(0xFF93C5FD) : AsmitaPalette.deepNavy,
                            letterSpacing: 0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Forward (When APPROVED and destination floor has receptionist)
          if (visit.status == IndustrialVisitStatus.approved && visit.hasFloorReceptionist) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Material(
                key: isFirstItem ? _checkInKey : null,
                color: Colors.transparent,
                child: InkWell(
                  onTap: isForwarding
                      ? null
                      : () {
                          setState(() {
                            _processingActions[visit.id] = 'FORWARD';
                          });
                          context.read<IndustrialVisitBloc>().add(
                            SendToLobbyEvent(
                              visitId: visit.id,
                              floor: visit.floor,
                            ),
                          );
                        },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 40,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0369A1) : const Color(0xFF0284C7),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.25),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: isForwarding
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              ),
                              SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Forwarding...',
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: 0.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.forward_rounded, size: 16, color: Colors.white),
                              SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'Forward',
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: 0.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ],

          // Check In (When APPROVED without floor rec, or when Forwarded / Waiting)
          if ((visit.status == IndustrialVisitStatus.approved && !visit.hasFloorReceptionist) ||
              visit.status == IndustrialVisitStatus.onTheWay ||
              visit.status == IndustrialVisitStatus.waitingToMeet) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Material(
                key: isFirstItem ? _checkInKey : null,
                color: Colors.transparent,
                child: InkWell(
                  onTap: isCheckingIn
                      ? null
                      : () async {
                          final bloc = context.read<IndustrialVisitBloc>();
                          final details =
                              await promptMissingCheckInDetailsIfNeeded(
                            context,
                            visit,
                          );
                          if (details == null || !mounted) return;
                          setState(() {
                            _processingActions[visit.id] = 'CHECK_IN';
                          });
                          bloc.add(
                            CheckInPassEvent(
                              visitId: visit.id,
                              gateId: 1,
                              passCode: visit.passCode,
                              visitorName: details.visitorName,
                              photoBase64: details.photoBase64,
                            ),
                          );
                        },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 40,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF059669),
                          Color(0xFF047857),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF059669).withValues(alpha: 0.32),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: isCheckingIn
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              ),
                              SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Checking In...',
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: 0.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.how_to_reg_rounded, size: 16, color: Colors.white),
                              SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'Check In',
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: 0.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ],

          // Check Out (When Checked In)
          if (visit.isCheckedIn) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Material(
                key: isFirstItem ? _checkInKey : null,
                color: Colors.transparent,
                child: InkWell(
                  onTap: isCheckingOut
                      ? null
                      : () {
                          setState(() {
                            _processingActions[visit.id] = 'CHECK_OUT';
                          });
                          context.read<IndustrialVisitBloc>().add(
                            CheckOutPassEvent(
                              visitId: visit.id,
                              gateId: 1,
                              passCode: visit.passCode ?? visit.requestNumber,
                            ),
                          );
                        },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 40,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFFDC2626),
                          Color(0xFFB91C1C),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFDC2626).withValues(alpha: 0.32),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: isCheckingOut
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              ),
                              SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Checking Out...',
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: 0.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.logout_rounded, size: 16, color: Colors.white),
                              SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'Check Out',
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: 0.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ],
        ],
      );
    }

    // Only allow Resend to Host strictly for intake gatekeepers (Guard & Receptionist) within 30 minutes of expiry
    final showResend = canResend && (isReceptionist || isGuard);

    return AsmitaVisitorCard.fromIndustrialVisit(
      visit: visit,
      context: context,
      showSubtitle: false,
      isAcknowledged: isAck,
      onAcknowledge: (isPending && !isAck && canApprove)
          ? () {
              setState(() {
                _acknowledgedIds.add(visit.id);
              });
              context.read<IndustrialVisitBloc>().add(
                    AcknowledgeVisitEvent(visit.id),
                  );
            }
          : null,
      onTap: () => _showVisitDetailsModal(context, visit),
      onResend: showResend ? () => _resendApproval(context, visit) : null,
      bottomActions: bottomActions,
      onApprove: (isPending && canApprove)
          ? () {
              context.read<IndustrialVisitBloc>().add(
                DecideVisitEvent(visitId: visit.id, action: 'APPROVE'),
              );
            }
          : null,
      onDeny: (isPending && canApprove)
          ? () {
              context.read<IndustrialVisitBloc>().add(
                DecideVisitEvent(visitId: visit.id, action: 'REJECT'),
              );
            }
          : null,
    );
  }
}
