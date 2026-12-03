import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../../core/constants/design_system.dart';
import '../../../../core/widgets/app_skeleton.dart';
import '../../../../core/widgets/app_refresh.dart';
import '../../../../core/widgets/asmita_camera_screen.dart';
import '../../../../core/widgets/asmita_primary_header.dart';
import '../../../../core/widgets/asmita_select_field.dart';
import '../../../../core/widgets/asmita_toast.dart';
import '../../widgets/asmita_pre_approve_wizard.dart';
import '../../widgets/bbps_bill_payments_sheet.dart';
import '../../../auth/bloc/auth_bloc.dart';
import '../../../auth/bloc/auth_state.dart';
import '../../../housekeeping/data/housekeeping_repository.dart';
import '../../../housekeeping/presentation/screens/housekeeping_qr_scanner_screen.dart';
import '../../../housekeeping/presentation/widgets/housekeeping_checklist_sheet.dart';
import '../../../visitor_management/bloc/industrial_visit_bloc.dart';
import '../../../visitor_management/bloc/industrial_visit_event.dart';
import '../../../visitor_management/bloc/industrial_visit_state.dart';
import '../../../visitor_management/data/models/industrial_visit_model.dart';
import '../../../visitor_management/presentation/screens/employee_gate_attendance_scanner_screen.dart';

/// Representation of an operations/facility task item
class FacilityTaskItem {
  final String id;
  final String title;
  final String category;
  final String priority;
  final Color priorityColor;
  bool isCompleted;
  String? proofPhotoUrl;
  File? proofLocalFile;

  FacilityTaskItem({
    required this.id,
    required this.title,
    required this.category,
    required this.priority,
    required this.priorityColor,
    this.isCompleted = false,
    this.proofPhotoUrl,
    this.proofLocalFile,
  });
}

/// Facility Staff Role Dashboard:
/// - Operations work queue with interactive task toggling and creation
/// - Real-time building occupancy and active checked-in visitor tracking
/// - Facility inspections and emergency muster tracking
class FacilityStaffDashboardView extends StatefulWidget {
  final List<IndustrialVisitModel>? visits;
  final VoidCallback? onRefresh;
  final ValueChanged<FacilityTaskItem>? onTaskToggled;

  const FacilityStaffDashboardView({
    super.key,
    this.visits,
    this.onRefresh,
    this.onTaskToggled,
  });

  @override
  State<FacilityStaffDashboardView> createState() => _FacilityStaffDashboardViewState();
}

class _FacilityStaffDashboardViewState extends State<FacilityStaffDashboardView> {
  late List<FacilityTaskItem> _tasks;
  bool _isOnDuty = false;
  List<Map<String, dynamic>> _qrJobs = [];
  List<String> _floors = [];
  String _selectedFloor = 'ALL';
  bool _loadingQrJobs = false;
  bool _qrJobsExpanded = true;
  bool _selfTasksExpanded = true;

  @override
  void initState() {
    super.initState();
    _loadInitialDutyStatus();
    _loadQrJobs();
    _tasks = [
      FacilityTaskItem(
        id: 'TASK-1',
        title: 'HVAC Airflow Check - Floor 2 Executive Cabins',
        category: 'Climate & Power',
        priority: 'High Priority',
        priorityColor: AsmitaPalette.actionRed,
        isCompleted: false,
      ),
      FacilityTaskItem(
        id: 'TASK-2',
        title: 'Lobby Visitor Badge Dispenser Maintenance',
        category: 'Security Systems',
        priority: 'Normal',
        priorityColor: AsmitaPalette.deepNavy,
        isCompleted: true,
      ),
      FacilityTaskItem(
        id: 'TASK-3',
        title: 'Conference Room 101 Projector Calibration',
        category: 'AV & IT Facilities',
        priority: 'Scheduled',
        priorityColor: AsmitaPalette.successGreen,
        isCompleted: false,
      ),
      FacilityTaskItem(
        id: 'TASK-4',
        title: 'Backup Generator Fuel & Battery Test',
        category: 'Power Backup',
        priority: 'Scheduled',
        priorityColor: AsmitaPalette.deepNavy,
        isCompleted: false,
      ),
    ];

    if (widget.visits == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          context.read<IndustrialVisitBloc>().add(const LoadIndustrialVisits());
        } catch (_) {}
      });
    }
  }

  void _handleRefresh(BuildContext context) {
    _loadQrJobs();
    if (widget.onRefresh != null) {
      widget.onRefresh!();
    } else {
      context.read<IndustrialVisitBloc>().add(const LoadIndustrialVisits());
    }
  }

  Future<void> _loadQrJobs() async {
    if (_loadingQrJobs) return;
    setState(() => _loadingQrJobs = true);
    try {
      final authState = context.read<AuthBloc>().state;
      final societyId =
          authState is AuthAuthenticated ? (authState.user.societyId ?? 114) : 114;
      final res = await HousekeepingRepository().getMyJobs(propertyId: societyId);
      if (!mounted) return;
      final rawJobs = (res['jobs'] as List?) ?? const [];
      final rawFloors = (res['floors'] as List?) ?? const [];
      setState(() {
        _qrJobs = rawJobs
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _floors = rawFloors.map((e) => e.toString()).toList();
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingQrJobs = false);
    }
  }

  Future<void> _openScanJob() async {
    final authState = context.read<AuthBloc>().state;
    final societyId =
        authState is AuthAuthenticated ? (authState.user.societyId ?? 114) : 114;
    final completed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => HousekeepingQrScannerScreen(propertyId: societyId),
      ),
    );
    if (!mounted) return;
    if (completed == true) {
      _loadQrJobs();
    } else {
      _loadQrJobs();
    }
  }

  Future<void> _toggleTask(FacilityTaskItem task) async {
    if (!task.isCompleted) {
      final File? picked = await AsmitaCameraScreen.open(
        context,
        title: task.title,
        subtitle: 'Live photo proof is required to mark this task complete',
      );
      if (picked == null || !mounted) return;

      String? uploadedUrl;
      try {
        final bytes = await picked.readAsBytes();
        final b64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        uploadedUrl = await HousekeepingRepository().uploadSelfTaskProof(b64);
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        task.isCompleted = true;
        task.proofLocalFile = picked;
        task.proofPhotoUrl = uploadedUrl;
      });
      if (widget.onTaskToggled != null) {
        widget.onTaskToggled!(task);
      } else {
        AsmitaToast.show(
          context,
          message: 'Task completed with photo proof: ${task.title}',
          type: AsmitaToastType.success,
        );
      }
      return;
    }

    setState(() {
      task.isCompleted = false;
    });
    if (widget.onTaskToggled != null) {
      widget.onTaskToggled!(task);
    } else {
      AsmitaToast.show(
        context,
        message: 'Task marked incomplete: ${task.title}',
        type: AsmitaToastType.info,
      );
    }
  }

  void _showAddTaskDialog(BuildContext context) {
    final titleController = TextEditingController();
    String selectedCategory = 'Climate & Power';
    String selectedPriority = 'High Priority';
    Color selectedColor = AsmitaPalette.actionRed;

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text(
            'New Facility Work Order',
            style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Task Description',
                    hintText: 'e.g. Clean air filters in Wing B',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                AsmitaSelectField<String>(
                  label: 'Category',
                  hint: 'Select Category',
                  value: selectedCategory,
                  prefixIcon: Icons.category_outlined,
                  sheetTitle: 'Select Task Category',
                  items: const [
                    AsmitaSelectItem(
                      value: 'Climate & Power',
                      label: 'Climate & Power',
                      icon: Icons.ac_unit_rounded,
                      iconColor: Colors.blue,
                    ),
                    AsmitaSelectItem(
                      value: 'Security Systems',
                      label: 'Security Systems',
                      icon: Icons.security_rounded,
                      iconColor: AsmitaPalette.actionRed,
                    ),
                    AsmitaSelectItem(
                      value: 'AV & IT Facilities',
                      label: 'AV & IT Facilities',
                      icon: Icons.computer_rounded,
                      iconColor: AsmitaPalette.deepNavy,
                    ),
                    AsmitaSelectItem(
                      value: 'Sanitation & Hygiene',
                      label: 'Sanitation & Hygiene',
                      icon: Icons.cleaning_services_rounded,
                      iconColor: AsmitaPalette.successGreen,
                    ),
                    AsmitaSelectItem(
                      value: 'Power Backup',
                      label: 'Power Backup',
                      icon: Icons.battery_charging_full_rounded,
                      iconColor: Colors.amber,
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedCategory = val);
                    }
                  },
                ),
                const SizedBox(height: 14),
                AsmitaSelectField<String>(
                  label: 'Priority',
                  hint: 'Select Priority',
                  value: selectedPriority,
                  prefixIcon: Icons.flag_outlined,
                  sheetTitle: 'Select Task Priority',
                  items: const [
                    AsmitaSelectItem(
                      value: 'High Priority',
                      label: 'High Priority',
                      subtitle: 'Urgent attention required',
                      icon: Icons.priority_high_rounded,
                      iconColor: AsmitaPalette.actionRed,
                    ),
                    AsmitaSelectItem(
                      value: 'Normal',
                      label: 'Normal',
                      subtitle: 'Standard operational queue',
                      icon: Icons.schedule_rounded,
                      iconColor: AsmitaPalette.deepNavy,
                    ),
                    AsmitaSelectItem(
                      value: 'Scheduled',
                      label: 'Scheduled',
                      subtitle: 'Planned periodic maintenance',
                      icon: Icons.event_available_rounded,
                      iconColor: AsmitaPalette.successGreen,
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() {
                        selectedPriority = val;
                        if (val == 'High Priority') {
                          selectedColor = AsmitaPalette.actionRed;
                        } else if (val == 'Scheduled') {
                          selectedColor = AsmitaPalette.successGreen;
                        } else {
                          selectedColor = AsmitaPalette.deepNavy;
                        }
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final text = titleController.text.trim();
                if (text.isEmpty) return;
                Navigator.pop(dialogCtx);
                setState(() {
                  _tasks.insert(
                    0,
                    FacilityTaskItem(
                      id: 'TASK-${DateTime.now().millisecondsSinceEpoch}',
                      title: text,
                      category: selectedCategory,
                      priority: selectedPriority,
                      priorityColor: selectedColor,
                    ),
                  );
                });
                AsmitaToast.show(
                  context,
                  message: 'Work order added to queue',
                  type: AsmitaToastType.success,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF2563EB)
                    : AsmitaPalette.deepNavy,
                foregroundColor: Colors.white,
              ),
              child: const Text('Add Task'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.visits != null) {
      return _buildScaffold(context, widget.visits!, isLoading: false);
    }

    return BlocConsumer<IndustrialVisitBloc, IndustrialVisitState>(
      listener: (context, state) {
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
        final isLoading = state.status == IndustrialVisitBlocStatus.loading &&
            state.visits.isEmpty;

        return _buildScaffold(context, state.visits, isLoading: isLoading);
      },
    );
  }

  Widget _buildScaffold(
    BuildContext context,
    List<IndustrialVisitModel> rawVisits, {
    required bool isLoading,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pendingTasksCount = _tasks.where((t) => !t.isCompleted).length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          const AsmitaPrimaryHeader(
            subtitleOverride: 'Facility & Operations HQ',
            allowPropertySwitching: false,
          ),
          Expanded(
            child: isLoading
                ? _buildFacilitySkeleton(context)
                : AppRefresh(
                    onRefresh: () async {
                      _handleRefresh(context);
                    },
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Check-In / Check-Out Shift Status Bar
                      _buildDutyStatusBanner(context, isDark),

                      // 4-Tile Quick Actions Bar
                      _buildQuickActionBar(context),

                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [

                      // Section Header: Housekeeping Jobs & Tasks
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Housekeeping Jobs & Tasks',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${_qrJobs.where((j) => j['current_status'] != 'COMPLETED').length + pendingTasksCount} Pending',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AsmitaPalette.textLight,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Dropdown 1: QR Area Cleaning Jobs
                      _buildDropdownSectionHeader(
                        context,
                        icon: Icons.qr_code_scanner_rounded,
                        title: 'QR Area Cleaning Jobs',
                        count: _qrJobs.length,
                        isExpanded: _qrJobsExpanded,
                        onTap: () =>
                            setState(() => _qrJobsExpanded = !_qrJobsExpanded),
                      ),
                      if (_qrJobsExpanded) ...[
                        const SizedBox(height: 8),
                        if (_floors.isNotEmpty) ...[
                          SizedBox(
                            height: 34,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                _buildFloorChip('ALL', 'All Floors'),
                                ..._floors.map((fl) => _buildFloorChip(fl, fl)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (_loadingQrJobs && _qrJobs.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        else if (_filteredQrJobs.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            alignment: Alignment.center,
                            child: const Text(
                              'No QR cleaning jobs assigned for this floor.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AsmitaPalette.textLight,
                              ),
                            ),
                          )
                        else
                          ..._filteredQrJobs.map(
                            (job) => _buildQrJobCard(context, job),
                          ),
                      ],

                      const SizedBox(height: 12),

                      // Dropdown 2: Self-Created Tasks (Photo Proof Required)
                      _buildDropdownSectionHeader(
                        context,
                        icon: Icons.assignment_add,
                        title: 'Self-Created Tasks',
                        count: _tasks.length,
                        isExpanded: _selfTasksExpanded,
                        onTap: () => setState(
                          () => _selfTasksExpanded = !_selfTasksExpanded,
                        ),
                      ),
                      if (_selfTasksExpanded) ...[
                        const SizedBox(height: 8),
                        if (_tasks.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            alignment: Alignment.center,
                            child: const Text(
                              'No self-created tasks yet. Tap New Task above.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AsmitaPalette.textLight,
                              ),
                            ),
                          )
                        else
                          ..._tasks.map((task) => _taskTile(context, task)),
                      ],

                      const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadInitialDutyStatus() async {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is! AuthAuthenticated) return;
      final userId = authState.user.userId;
      final societyId = authState.user.societyId ?? 114;
      final roleDetails = authState.user.roleDetails;

      if (roleDetails != null) {
        final isOnDuty = roleDetails['is_on_duty'] == true ||
            roleDetails['duty_status'] == 'ON_DUTY' ||
            roleDetails['duty_status'] == 'IN';
        final lastMovStr = roleDetails['last_movement_at'] as String?;
        final lastMov = lastMovStr != null ? DateTime.tryParse(lastMovStr) : null;
        if (isOnDuty && lastMov != null) {
          final now = DateTime.now();
          if (lastMov.year == now.year &&
              lastMov.month == now.month &&
              lastMov.day == now.day) {
            if (mounted) setState(() => _isOnDuty = true);
            return;
          }
        }
      }

      if (userId > 0 && Hive.isBoxOpen('app_cache')) {
        final box = Hive.box('app_cache');
        final record = box.get('employee_gate_attendance_${userId}_$societyId') ??
            box.get('employee_gate_attendance_$userId');
        if (record is Map && record['status'] == 'IN') {
          final tsStr = record['timestamp'] as String?;
          final ts = tsStr != null ? DateTime.tryParse(tsStr) : null;
          if (ts != null) {
            final now = DateTime.now();
            if (ts.year == now.year && ts.month == now.month && ts.day == now.day) {
              if (mounted) setState(() => _isOnDuty = true);
            }
          }
        }
      }
    } catch (_) {}
  }

  void _openGateAttendanceScanner() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EmployeeGateAttendanceScannerScreen(
          onAttendanceRecorded: _loadInitialDutyStatus,
        ),
      ),
    ).then((_) {
      if (mounted) _loadInitialDutyStatus();
    });
  }

  Widget _buildDutyStatusBanner(BuildContext context, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.6),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (_isOnDuty
                        ? AsmitaPalette.successGreen
                        : AsmitaPalette.amberWarning)
                    .withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isOnDuty
                    ? Icons.cleaning_services_rounded
                    : Icons.pause_circle_outline_rounded,
                color: _isOnDuty
                    ? AsmitaPalette.successGreen
                    : AsmitaPalette.amberWarning,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: _isOnDuty
                              ? AsmitaPalette.successGreen
                              : AsmitaPalette.amberWarning,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _isOnDuty ? 'On Duty' : 'Off Duty',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.3,
                            color: _isOnDuty
                                ? AsmitaPalette.successGreen
                                : AsmitaPalette.amberWarning,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _isOnDuty ? 'Shift active' : 'Scan QR to start',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.color
                          ?.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: _openGateAttendanceScanner,
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: _isOnDuty
                      ? AsmitaPalette.actionRed.withValues(alpha: 0.1)
                      : AsmitaPalette.successGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _isOnDuty
                        ? AsmitaPalette.actionRed
                        : AsmitaPalette.successGreen,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 14,
                      color: _isOnDuty
                          ? AsmitaPalette.actionRed
                          : AsmitaPalette.successGreen,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _isOnDuty ? 'Check Out' : 'Check In',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _isOnDuty
                            ? AsmitaPalette.actionRed
                            : AsmitaPalette.successGreen,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _buildSquareActionBox(
              context,
              icon: Icons.person_add_alt_1_rounded,
              label: 'Pre-Approve',
              onTap: () {
                AsmitaPreApproveWizard.showAsModalSheet(
                  context,
                  title: 'Pre-Approve Visitor',
                );
              },
            ),
          ),
          Expanded(
            child: _buildSquareActionBox(
              context,
              icon: Icons.qr_code_scanner_rounded,
              label: 'Scan Job',
              onTap: _openScanJob,
            ),
          ),
          Expanded(
            child: _buildSquareActionBox(
              context,
              icon: Icons.assignment_add,
              label: 'New Task',
              onTap: () => _showAddTaskDialog(context),
            ),
          ),
          Expanded(
            child: _buildSquareActionBox(
              context,
              icon: Icons.receipt_long_rounded,
              label: 'BillPay',
              onTap: () => BbpsBillPaymentsSheet.show(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSquareActionBox(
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
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: theme.textTheme.bodyMedium?.color,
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

  Widget _buildFacilitySkeleton(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AsmitaSkeleton(
      isLoading: true,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Building Occupancy Tracker Banner
            Container(
              padding: const EdgeInsets.all(16),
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
              child: Row(
                children: [
                  AsmitaSkeleton.circle(size: 44),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AsmitaSkeleton.text(width: 170, height: 14, borderRadius: 4),
                        const SizedBox(height: 6),
                        AsmitaSkeleton.text(width: 130, height: 12, borderRadius: 3),
                      ],
                    ),
                  ),
                  AsmitaSkeleton.bone(width: 20, height: 20, borderRadius: 4),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 2. Operations Work Queue Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AsmitaSkeleton.text(width: 160, height: 16, borderRadius: 4),
                AsmitaSkeleton.text(width: 70, height: 12, borderRadius: 3),
              ],
            ),
            const SizedBox(height: 12),

            // 3. Task Cards
            ...List.generate(
              4,
              (index) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isDark ? AsmitaPalette.surfaceDark : Colors.white,
                  borderRadius: BorderRadius.circular(10),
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
                child: Row(
                  children: [
                    AsmitaSkeleton.circle(size: 22),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AsmitaSkeleton.text(width: 150, height: 13, borderRadius: 4),
                          const SizedBox(height: 6),
                          AsmitaSkeleton.text(width: 80, height: 11, borderRadius: 3),
                        ],
                      ),
                    ),
                    AsmitaSkeleton.bone(width: 48, height: 20, borderRadius: 4),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> get _filteredQrJobs {
    if (_selectedFloor == 'ALL') return _qrJobs;
    return _qrJobs
        .where((j) => (j['floor_number'] ?? '').toString() == _selectedFloor)
        .toList();
  }

  Widget _buildDropdownSectionHeader(
    BuildContext context, {
    required IconData icon,
    required String title,
    required int count,
    required bool isExpanded,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.7),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: isDark ? const Color(0xFF7B96EC) : AsmitaPalette.deepNavy,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: (isDark ? const Color(0xFF7B96EC) : AsmitaPalette.deepNavy)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color:
                      isDark ? const Color(0xFF7B96EC) : AsmitaPalette.deepNavy,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              isExpanded
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: AsmitaPalette.textLight,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloorChip(String value, String label) {
    final isSelected = _selectedFloor == value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        showCheckmark: false,
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => setState(() => _selectedFloor = value),
        labelStyle: TextStyle(
          fontSize: 11.5,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          color: isSelected
              ? Colors.white
              : (isDark ? Colors.white70 : AsmitaPalette.textDark),
        ),
        selectedColor: AsmitaPalette.deepNavy,
        backgroundColor: Theme.of(context).colorScheme.surface,
        side: BorderSide(
          color: isSelected
              ? AsmitaPalette.deepNavy
              : Theme.of(context).dividerColor,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _buildQrJobCard(BuildContext context, Map<String, dynamic> job) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final status = (job['current_status'] ?? 'PENDING').toString();
    final log = job['current_log'] is Map
        ? Map<String, dynamic>.from(job['current_log'])
        : null;
    final floor = (job['floor_number'] ?? '').toString();
    final area = (job['area_type'] ?? '').toString();
    final title = (job['title'] ?? '').toString();
    final checklistCount = (job['checklist_items'] as List?)?.length ?? 0;

    final authState = context.read<AuthBloc>().state;
    final myUserId = authState is AuthAuthenticated ? authState.user.userId : 0;
    final isMyInProgress = status == 'IN_PROGRESS' &&
        log != null &&
        int.tryParse(log['staff_user_id']?.toString() ?? '') == myUserId;

    final Color badgeColor = status == 'COMPLETED'
        ? AsmitaPalette.successGreen
        : status == 'IN_PROGRESS'
            ? AsmitaPalette.amberWarning
            : AsmitaPalette.deepNavy;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          if (isMyInProgress) {
            final done = await showHousekeepingChecklistSheet(
              context,
              job: job,
              log: log,
            );
            if (done == true && mounted) _loadQrJobs();
          } else if (status == 'PENDING') {
            _openScanJob();
          } else if (log != null) {
            AsmitaToast.show(
              context,
              message: status == 'COMPLETED'
                  ? 'Already cleaned by ${log['staff_name'] ?? 'staff'}'
                  : 'In progress by ${log['staff_name'] ?? 'staff'}',
              type: AsmitaToastType.info,
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: isDark ? 0.2 : 0.1),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  status == 'COMPLETED'
                      ? Icons.verified_rounded
                      : status == 'IN_PROGRESS'
                          ? Icons.cleaning_services_rounded
                          : Icons.qr_code_rounded,
                  color: badgeColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$floor • $area • $checklistCount steps',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AsmitaPalette.textLight,
                      ),
                    ),
                    if (log != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        status == 'COMPLETED'
                            ? 'Cleaned by ${log['staff_name'] ?? 'Staff'}'
                            : 'In progress by ${log['staff_name'] ?? 'Staff'}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: badgeColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isMyInProgress
                      ? 'Resume'
                      : status == 'COMPLETED'
                          ? 'Done'
                          : status == 'IN_PROGRESS'
                              ? 'Locked'
                              : 'Scan QR',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _taskTile(BuildContext context, FacilityTaskItem task) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final displayColor = (task.priorityColor == AsmitaPalette.deepNavy)
        ? (isDark ? const Color(0xFF60A5FA) : AsmitaPalette.deepNavy)
        : task.priorityColor;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      child: ListTile(
        onTap: () => _toggleTask(task),
        leading: task.isCompleted && task.proofLocalFile != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  task.proofLocalFile!,
                  width: 36,
                  height: 36,
                  fit: BoxFit.cover,
                ),
              )
            : Icon(
                task.isCompleted
                    ? Icons.check_circle
                    : Icons.camera_alt_outlined,
                color: task.isCompleted
                    ? AsmitaPalette.successGreen
                    : AsmitaPalette.textLight,
              ),
        title: Text(
          task.title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            decoration: task.isCompleted ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          task.isCompleted
              ? '${task.category} • Photo proof attached'
              : '${task.category} • Tap to capture proof & complete',
          style: const TextStyle(fontSize: 11, color: AsmitaPalette.textLight),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: displayColor.withValues(alpha: isDark ? 0.2 : 0.12),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            task.priority,
            style: TextStyle(
                fontSize: 10, fontWeight: FontWeight.bold, color: displayColor),
          ),
        ),
      ),
    );
  }
}
