import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../../../../core/constants/design_system.dart';
import '../../../../core/widgets/app_skeleton.dart';
import '../../../../core/widgets/app_refresh.dart';
import '../../../../core/widgets/asmita_bottom_sheet.dart';
import '../../../../core/widgets/asmita_camera_screen.dart';
import '../../../../core/widgets/asmita_coach_mark.dart';
import '../../../../core/widgets/asmita_duty_checkin_card.dart';
import '../../../../core/widgets/asmita_primary_header.dart';
import '../../../../core/widgets/asmita_select_field.dart';
import '../../../../core/widgets/asmita_text_field.dart';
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
  String? completionComment;
  String? completionAudioPath;
  int? completionAudioSeconds;
  List<double>? completionVolumeSamples;
  final DateTime? createdAt;
  DateTime? completedAt;

  FacilityTaskItem({
    required this.id,
    required this.title,
    required this.category,
    required this.priority,
    required this.priorityColor,
    this.isCompleted = false,
    this.proofPhotoUrl,
    this.proofLocalFile,
    this.completionComment,
    this.completionAudioPath,
    this.completionAudioSeconds,
    this.completionVolumeSamples,
    this.createdAt,
    this.completedAt,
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
  String _selectedJobType = 'ALL';
  bool _loadingQrJobs = false;
  bool _qrJobsExpanded = true;
  bool _selfTasksExpanded = true;
  bool _hasTriggeredTour = false;

  final GlobalKey _shiftBannerKey = GlobalKey();
  final GlobalKey _qaPreApproveKey = GlobalKey();
  final GlobalKey _qaScanJobKey = GlobalKey();
  final GlobalKey _qaNewTaskKey = GlobalKey();
  final GlobalKey _qaBillPayKey = GlobalKey();
  final GlobalKey _mandatoryJobsHeaderKey = GlobalKey();
  final GlobalKey _floorFilterKey = GlobalKey();
  final GlobalKey _myTasksHeaderKey = GlobalKey();

  Future<void> _showFacilityCoachMark() async {
    await Future.delayed(const Duration(milliseconds: 350));
    if (!mounted || _hasTriggeredTour) return;
    if (!TickerMode.of(context) || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (widget.visits == null) {
      try {
        final visitState = context.read<IndustrialVisitBloc>().state;
        if ((visitState.status == IndustrialVisitBlocStatus.initial ||
                visitState.status == IndustrialVisitBlocStatus.loading) &&
            visitState.visits.isEmpty) {
          return;
        }
      } catch (_) {}
    }
    if (_shiftBannerKey.currentContext == null) return;
    _hasTriggeredTour = true;
    AsmitaCoachMark.showIfFirstTime(
      context,
      storageKey: 'has_seen_coach_mark_facility_dashboard',
      steps: [
        AsmitaCoachMarkStep(
          targetKey: _shiftBannerKey,
          title: 'Shift Check-In / Check-Out',
          description:
              'Tap Check In or Check Out to scan the gate QR and record your daily shift attendance.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _qaPreApproveKey,
          title: 'Pre-Approve Visitor',
          description:
              'Pre-approve expected guests or vendors and generate an entry pass.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _qaScanJobKey,
          title: 'Scan Job QR',
          description:
              'Scan a floor or area QR code to open its mandatory cleaning checklist and upload live photos.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _qaNewTaskKey,
          title: 'New Task',
          description:
              'Log an extra housekeeping task you spot during your shift.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _qaBillPayKey,
          title: 'BillPay',
          description: 'Access utility and society bill payments in one tap.',
        ),
        AsmitaCoachMarkStep(
          targetKey: _mandatoryJobsHeaderKey,
          title: 'Mandatory Cleaning Jobs',
          description:
              'Expand Mandatory Cleaning Jobs to view QR-verified cleaning checklists for each floor.',
        ),
        if (_floorFilterKey.currentContext != null)
          AsmitaCoachMarkStep(
            targetKey: _floorFilterKey,
            title: 'Jobs & Floor Filter',
            description:
                'Tap Filter to filter by job type or select a floor from the grid.',
          ),
        AsmitaCoachMarkStep(
          targetKey: _myTasksHeaderKey,
          title: 'My Tasks',
          description:
              'Track self-logged housekeeping tasks and tap any item to attach photo proof and notes.',
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    _loadInitialDutyStatus();
    _loadQrJobs();
    final now = DateTime.now();
    _tasks = [
      FacilityTaskItem(
        id: 'TASK-1',
        title: 'Mop Floor 2 Executive Corridor',
        category: 'Floor & Sweeping',
        priority: 'High Priority',
        priorityColor: AsmitaPalette.actionRed,
        isCompleted: false,
        createdAt: now.subtract(const Duration(minutes: 45)),
      ),
      FacilityTaskItem(
        id: 'TASK-2',
        title: 'Restock Washroom Soap & Tissue - Ground Floor',
        category: 'Washroom Cleaning',
        priority: 'Normal',
        priorityColor: AsmitaPalette.deepNavy,
        isCompleted: true,
        createdAt: now.subtract(const Duration(hours: 2)),
        completedAt: now.subtract(const Duration(minutes: 25)),
      ),
      FacilityTaskItem(
        id: 'TASK-3',
        title: 'Wipe Conference Room 101 Glass & Tables',
        category: 'Dusting & Wiping',
        priority: 'Scheduled',
        priorityColor: AsmitaPalette.successGreen,
        isCompleted: false,
        createdAt: now.subtract(const Duration(hours: 1, minutes: 15)),
      ),
      FacilityTaskItem(
        id: 'TASK-4',
        title: 'Empty Pantry & Lobby Dustbins',
        category: 'Trash & Waste',
        priority: 'Scheduled',
        priorityColor: AsmitaPalette.deepNavy,
        isCompleted: false,
        createdAt: now.subtract(const Duration(minutes: 15)),
      ),
    ];

    if (widget.visits == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          final bloc = context.read<IndustrialVisitBloc>();
          bloc.add(const LoadIndustrialVisits());
          if (bloc.state.status != IndustrialVisitBlocStatus.initial &&
              bloc.state.status != IndustrialVisitBlocStatus.loading) {
            _showFacilityCoachMark();
          }
        } catch (_) {}
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showFacilityCoachMark();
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

  Future<void> _showCompleteTaskSheet(FacilityTaskItem task) async {
    await showAsmitaBottomSheet<void>(
      context: context,
      title: 'Complete Task',
      subtitle: task.title,
      child: _CompleteTaskSheetContent(
        task: task,
        onCompleted: (File photo, String? uploadedUrl, String? comment,
            String? audioPath, int? audioSeconds, List<double>? volumeSamples) {
          if (!mounted) return;
          setState(() {
            task.isCompleted = true;
            task.completedAt = DateTime.now();
            task.proofLocalFile = photo;
            task.proofPhotoUrl = uploadedUrl ?? task.proofPhotoUrl;
            task.completionComment = comment;
            task.completionAudioPath = audioPath;
            task.completionAudioSeconds = audioSeconds;
            task.completionVolumeSamples = volumeSamples;
          });
          if (widget.onTaskToggled != null) {
            widget.onTaskToggled!(task);
          } else {
            AsmitaToast.show(
              context,
              message: 'Task completed: ${task.title}',
              type: AsmitaToastType.success,
            );
          }
        },
        onMarkIncomplete: task.isCompleted
            ? () {
                if (!mounted) return;
                setState(() {
                  task.isCompleted = false;
                  task.completedAt = null;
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
            : null,
      ),
    );
  }

  void _showAddTaskDialog(BuildContext context) {
    final titleController = TextEditingController();
    String selectedCategory = 'Floor & Sweeping';
    String selectedPriority = 'High Priority';
    Color selectedColor = AsmitaPalette.actionRed;
    final descKey = GlobalKey();
    final catKey = GlobalKey();
    final priorityKey = GlobalKey();
    final submitKey = GlobalKey();
    bool coachScheduled = false;

    showAsmitaBottomSheet<void>(
      context: context,
      title: 'New Housekeeping Task',
      child: StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (!coachScheduled) {
            coachScheduled = true;
            WidgetsBinding.instance.addPostFrameCallback((_) async {
              await Future.delayed(const Duration(milliseconds: 350));
              if (!ctx.mounted) return;
              AsmitaCoachMark.showIfFirstTime(
                ctx,
                storageKey: 'has_seen_coach_mark_facility_new_task',
                steps: [
                  AsmitaCoachMarkStep(
                    targetKey: descKey,
                    title: 'Task Description',
                    description:
                        'Describe what needs to be cleaned and the floor or area.',
                  ),
                  AsmitaCoachMarkStep(
                    targetKey: catKey,
                    title: 'Category',
                    description:
                        'Pick the matching cleaning category so it is easy to track.',
                  ),
                  AsmitaCoachMarkStep(
                    targetKey: priorityKey,
                    title: 'Priority',
                    description:
                        'Set urgency: High Priority for spills/urgent fixes, Normal or Scheduled for routine work.',
                  ),
                  AsmitaCoachMarkStep(
                    targetKey: submitKey,
                    title: 'Add Task',
                    description: 'Tap Add Task to save it to your My Tasks list.',
                  ),
                ],
              );
            });
          }
          return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KeyedSubtree(
              key: descKey,
              child: AsmitaTextField(
                label: 'Task Description',
                hint: 'e.g. Mop 2nd floor lobby',
                icon: Icons.cleaning_services_outlined,
                controller: titleController,
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
            const SizedBox(height: 14),
            KeyedSubtree(
              key: catKey,
              child: AsmitaSelectField<String>(
              label: 'Category',
              hint: 'Select Category',
              value: selectedCategory,
              prefixIcon: Icons.category_outlined,
              sheetTitle: 'Select Task Category',
              items: const [
                AsmitaSelectItem(
                  value: 'Floor & Sweeping',
                  label: 'Floor & Sweeping',
                  subtitle: 'Sweeping, mopping & floor care',
                  icon: Icons.cleaning_services_rounded,
                  iconColor: AsmitaPalette.deepNavy,
                ),
                AsmitaSelectItem(
                  value: 'Washroom Cleaning',
                  label: 'Washroom Cleaning',
                  subtitle: 'Toilets, sinks, mirrors & refills',
                  icon: Icons.wash_rounded,
                  iconColor: Colors.blue,
                ),
                AsmitaSelectItem(
                  value: 'Trash & Waste',
                  label: 'Trash & Waste',
                  subtitle: 'Dustbins, garbage bags & disposal',
                  icon: Icons.delete_outline_rounded,
                  iconColor: AsmitaPalette.successGreen,
                ),
                AsmitaSelectItem(
                  value: 'Dusting & Wiping',
                  label: 'Dusting & Wiping',
                  subtitle: 'Desks, glass, doors & railings',
                  icon: Icons.auto_awesome_rounded,
                  iconColor: Colors.teal,
                ),
                AsmitaSelectItem(
                  value: 'Spill / Spot Clean',
                  label: 'Spill / Spot Clean',
                  subtitle: 'Urgent spill, stain or mess cleanup',
                  icon: Icons.water_drop_outlined,
                  iconColor: Colors.orange,
                ),
                AsmitaSelectItem(
                  value: 'Pantry & Common Area',
                  label: 'Pantry & Common Area',
                  subtitle: 'Pantry counters, lobby & seating',
                  icon: Icons.local_cafe_outlined,
                  iconColor: Colors.brown,
                ),
              ],
              onChanged: (val) {
                if (val != null) {
                  setSheetState(() => selectedCategory = val);
                }
              },
            ),
            ),
            const SizedBox(height: 14),
            KeyedSubtree(
              key: priorityKey,
              child: AsmitaSelectField<String>(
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
                  subtitle: 'Regular shift task',
                  icon: Icons.schedule_rounded,
                  iconColor: AsmitaPalette.deepNavy,
                ),
                AsmitaSelectItem(
                  value: 'Scheduled',
                  label: 'Scheduled',
                  subtitle: 'Planned routine cleaning',
                  icon: Icons.event_available_rounded,
                  iconColor: AsmitaPalette.successGreen,
                ),
              ],
              onChanged: (val) {
                if (val != null) {
                  setSheetState(() {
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
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: KeyedSubtree(
                    key: submitKey,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        final text = titleController.text.trim();
                        if (text.isEmpty) return;
                        Navigator.pop(ctx);
                        setState(() {
                          _tasks.insert(
                            0,
                            FacilityTaskItem(
                              id: 'TASK-${DateTime.now().millisecondsSinceEpoch}',
                              title: text,
                              category: selectedCategory,
                              priority: selectedPriority,
                              priorityColor: selectedColor,
                              createdAt: DateTime.now(),
                            ),
                          );
                        });
                        AsmitaToast.show(
                          context,
                          message: 'Task added to your list',
                          type: AsmitaToastType.success,
                        );
                      },
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: const Text('Add Task'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor:
                            Theme.of(context).brightness == Brightness.dark
                                ? const Color(0xFF2563EB)
                                : AsmitaPalette.deepNavy,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
        },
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
        if (state.status != IndustrialVisitBlocStatus.loading &&
            state.status != IndustrialVisitBlocStatus.initial &&
            !_hasTriggeredTour) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _showFacilityCoachMark();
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
                    padding: const EdgeInsets.only(bottom: 120),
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

                      // Section Header: Jobs & Tasks
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Jobs & Tasks',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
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
                          const SizedBox(width: 10),
                          _buildJobsFilterButton(context),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Single Accordion Container for QR Area Cleaning Jobs & Self-Created Tasks
                      Material(
                        color: Theme.of(context).colorScheme.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: Theme.of(context)
                                .dividerColor
                                .withValues(alpha: 0.7),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_selectedJobType == 'ALL' ||
                                _selectedJobType == 'MANDATORY')
                              _buildAccordionItem(
                                context,
                                headerKey: _mandatoryJobsHeaderKey,
                                icon: Icons.qr_code_scanner_rounded,
                                title: 'Mandatory Cleaning Jobs',
                                count: _filteredQrJobs.length,
                                isExpanded: _selectedJobType == 'MANDATORY'
                                    ? true
                                    : _qrJobsExpanded,
                                onTap: () => setState(() {
                                  _qrJobsExpanded = !_qrJobsExpanded;
                                  if (_qrJobsExpanded) {
                                    _selfTasksExpanded = false;
                                  }
                                }),
                                body: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    if (_loadingQrJobs && _qrJobs.isEmpty)
                                      const Padding(
                                        padding:
                                            EdgeInsets.symmetric(vertical: 20),
                                        child: Center(
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      )
                                    else if (_filteredQrJobs.isEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 20,
                                        ),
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
                                ),
                              ),
                            if (_selectedJobType == 'ALL')
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: Theme.of(context)
                                    .dividerColor
                                    .withValues(alpha: 0.5),
                              ),
                            if (_selectedJobType == 'ALL' ||
                                _selectedJobType == 'MY_TASKS')
                              _buildAccordionItem(
                                context,
                                headerKey: _myTasksHeaderKey,
                                icon: Icons.assignment_add,
                                title: 'My Tasks',
                                count: _tasks.length,
                                isExpanded: _selectedJobType == 'MY_TASKS'
                                    ? true
                                    : _selfTasksExpanded,
                                onTap: () => setState(() {
                                  _selfTasksExpanded = !_selfTasksExpanded;
                                  if (_selfTasksExpanded) {
                                    _qrJobsExpanded = false;
                                  }
                                }),
                              body: _tasks.isEmpty
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 20,
                                      ),
                                      alignment: Alignment.center,
                                      child: const Text(
                                        'No self-created tasks yet. Tap New Task above.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AsmitaPalette.textLight,
                                        ),
                                      ),
                                    )
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: _tasks
                                          .map((task) => _taskTile(context, task))
                                          .toList(),
                                    ),
                            ),
                          ],
                        ),
                      ),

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
      child: AsmitaDutyCheckinCard(
        key: _shiftBannerKey,
        title: _isOnDuty ? 'Shift On Duty' : 'Shift Duty Check-In',
        subtitle: _isOnDuty
            ? 'Scan gate QR to check out'
            : 'Scan gate QR to check in',
        isOnDuty: _isOnDuty,
        onPressed: _openGateAttendanceScanner,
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
            child: KeyedSubtree(
              key: _qaPreApproveKey,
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
          ),
          Expanded(
            child: KeyedSubtree(
              key: _qaScanJobKey,
              child: _buildSquareActionBox(
                context,
                icon: Icons.qr_code_scanner_rounded,
                label: 'Scan Job',
                onTap: _openScanJob,
              ),
            ),
          ),
          Expanded(
            child: KeyedSubtree(
              key: _qaNewTaskKey,
              child: _buildSquareActionBox(
                context,
                icon: Icons.assignment_add,
                label: 'New Task',
                onTap: () => _showAddTaskDialog(context),
              ),
            ),
          ),
          Expanded(
            child: KeyedSubtree(
              key: _qaBillPayKey,
              child: _buildSquareActionBox(
                context,
                icon: Icons.receipt_long_rounded,
                label: 'BillPay',
                onTap: () => BbpsBillPaymentsSheet.show(context),
              ),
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

  Widget _buildAccordionItem(
    BuildContext context, {
    GlobalKey? headerKey,
    required IconData icon,
    required String title,
    required int count,
    required bool isExpanded,
    required VoidCallback onTap,
    required Widget body,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: headerKey,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isDark
                      ? const Color(0xFF7B96EC)
                      : AsmitaPalette.deepNavy,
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: (isDark
                            ? const Color(0xFF7B96EC)
                            : AsmitaPalette.deepNavy)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isDark
                          ? const Color(0xFF7B96EC)
                          : AsmitaPalette.deepNavy,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: isExpanded ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.linear,
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: AsmitaPalette.textLight,
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox(width: double.infinity),
          secondChild: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: body,
          ),
          crossFadeState: isExpanded
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 220),
          firstCurve: Curves.linear,
          secondCurve: Curves.linear,
          sizeCurve: Curves.linear,
        ),
      ],
    );
  }

  String _formatFloorLabel(String value) {
    if (value == 'ALL') return 'All';
    if (value.toLowerCase().startsWith('floor')) return value;
    return 'Floor $value';
  }

  Widget _buildJobsFilterButton(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCount =
        (_selectedFloor != 'ALL' ? 1 : 0) + (_selectedJobType != 'ALL' ? 1 : 0);
    final hasFilter = activeCount > 0;

    return InkWell(
      key: _floorFilterKey,
      onTap: () => _showJobsFilterSheet(context),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: hasFilter
              ? AsmitaPalette.deepNavy
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: hasFilter
                ? AsmitaPalette.deepNavy
                : Theme.of(context).dividerColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.tune_rounded,
              size: 14,
              color: hasFilter
                  ? Colors.white
                  : (isDark ? Colors.white70 : AsmitaPalette.textDark),
            ),
            const SizedBox(width: 5),
            Text(
              hasFilter ? 'Filter ($activeCount)' : 'Filter',
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: hasFilter
                    ? Colors.white
                    : (isDark ? Colors.white70 : AsmitaPalette.textDark),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showJobsFilterSheet(BuildContext context) {
    final floorOptions = <String>['ALL', ..._floors];
    const jobTypeOptions = <(String, String)>[
      ('ALL', 'All Jobs'),
      ('MANDATORY', 'Mandatory Cleaning'),
      ('MY_TASKS', 'My Tasks'),
    ];
    String tempFloor = _selectedFloor;
    String tempJobType = _selectedJobType;

    showAsmitaBottomSheet(
      context: context,
      title: 'Filter Jobs & Tasks',
      subtitle: 'Choose job type and floor',
      isScrollControlled: true,
      maxHeightFactor: 0.72,
      child: StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Job Type',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AsmitaPalette.textDark,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: jobTypeOptions.map((opt) {
                    final isSelected = tempJobType == opt.$1;
                    return InkWell(
                      onTap: () => setSheetState(() => tempJobType = opt.$1),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AsmitaPalette.deepNavy
                              : Theme.of(ctx).colorScheme.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? AsmitaPalette.deepNavy
                                : Theme.of(ctx).dividerColor,
                          ),
                        ),
                        child: Text(
                          opt.$2,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 12,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? Colors.white
                                : (isDark
                                    ? Colors.white70
                                    : AsmitaPalette.textDark),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                if (_floors.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    'Floor',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : AsmitaPalette.textDark,
                    ),
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: floorOptions.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 2.2,
                    ),
                    itemBuilder: (_, idx) {
                      final val = floorOptions[idx];
                      final isSelected = tempFloor == val;
                      return InkWell(
                        onTap: () => setSheetState(() => tempFloor = val),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AsmitaPalette.deepNavy
                                : Theme.of(ctx).colorScheme.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? AsmitaPalette.deepNavy
                                  : Theme.of(ctx).dividerColor,
                            ),
                          ),
                          child: Text(
                            _formatFloorLabel(val),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 11.5,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? Colors.white
                                  : (isDark
                                      ? Colors.white70
                                      : AsmitaPalette.textDark),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _selectedFloor = 'ALL';
                            _selectedJobType = 'ALL';
                          });
                          Navigator.pop(ctx);
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Reset'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _selectedFloor = tempFloor;
                            _selectedJobType = tempJobType;
                          });
                          Navigator.pop(ctx);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AsmitaPalette.deepNavy,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Apply'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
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
                        () {
                          final rawTime = status == 'COMPLETED'
                              ? (log['completed_at'] ?? log['updated_at'])
                              : (log['started_at'] ?? log['created_at']);
                          final dt = rawTime != null
                              ? DateTime.tryParse(rawTime.toString())?.toLocal()
                              : null;
                          final timeSuffix =
                              dt != null ? ' • ${_formatTime(dt)}' : '';
                          return status == 'COMPLETED'
                              ? 'Cleaned by ${log['staff_name'] ?? 'Staff'}$timeSuffix'
                              : 'In progress by ${log['staff_name'] ?? 'Staff'}$timeSuffix';
                        }(),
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

  String _formatTime(DateTime dt) {
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $period';
  }

  Widget _taskTile(BuildContext context, FacilityTaskItem task) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pendingColor = (task.priorityColor == AsmitaPalette.deepNavy)
        ? (isDark ? const Color(0xFF60A5FA) : AsmitaPalette.deepNavy)
        : task.priorityColor;
    final badgeColor = task.isCompleted ? AsmitaPalette.successGreen : pendingColor;

    final IconData priorityIcon = switch (task.priority) {
      'High Priority' => Icons.priority_high_rounded,
      'Scheduled' => Icons.event_available_rounded,
      _ => Icons.schedule_rounded,
    };

    final timeDt = task.isCompleted
        ? (task.completedAt ?? task.createdAt ?? DateTime.now())
        : (task.createdAt ?? DateTime.now());
    final timeLabel = task.isCompleted
        ? 'Completed at ${_formatTime(timeDt)}'
        : 'Pending • ${_formatTime(timeDt)}';
    final statusLabel = task.isCompleted
        ? 'Done'
        : (task.priority == 'High Priority'
            ? 'Urgent'
            : task.priority == 'Scheduled'
                ? 'Scheduled'
                : 'Pending');

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showCompleteTaskSheet(task),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              task.isCompleted && task.proofLocalFile != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Image.file(
                        task.proofLocalFile!,
                        width: 42,
                        height: 42,
                        fit: BoxFit.cover,
                      ),
                    )
                  : Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: isDark ? 0.2 : 0.1),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        task.isCompleted
                            ? Icons.verified_rounded
                            : priorityIcon,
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
                      task.title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: task.isCompleted
                            ? (isDark ? Colors.white70 : const Color(0xFF475569))
                            : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${task.category} • ${task.priority}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AsmitaPalette.textLight,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      timeLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: badgeColor,
                      ),
                    ),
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
                  statusLabel,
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
}

class _CompleteTaskSheetContent extends StatefulWidget {
  final FacilityTaskItem task;
  final void Function(
    File photo,
    String? uploadedUrl,
    String? comment,
    String? audioPath,
    int? audioSeconds,
    List<double>? volumeSamples,
  ) onCompleted;
  final VoidCallback? onMarkIncomplete;

  const _CompleteTaskSheetContent({
    required this.task,
    required this.onCompleted,
    this.onMarkIncomplete,
  });

  @override
  State<_CompleteTaskSheetContent> createState() =>
      _CompleteTaskSheetContentState();
}

class _CompleteTaskSheetContentState extends State<_CompleteTaskSheetContent> {
  late final TextEditingController _commentController;
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();

  File? _photoFile;
  String? _audioPath;
  String? _loadedAudioPath;
  int _audioSeconds = 0;
  Duration _playbackPosition = Duration.zero;
  Duration _playbackDuration = Duration.zero;
  List<double> _volumeSamples = [];
  int _noteTab = 0; // 0 = Comment (primary), 1 = Audio
  bool _isRecording = false;
  bool _isPlaying = false;
  bool _isSubmitting = false;
  Timer? _recordingTimer;
  StreamSubscription<Amplitude>? _ampSub;
  StreamSubscription<PlayerState>? _playerSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration?>? _durSub;

  final GlobalKey _photoProofKey = GlobalKey();
  final GlobalKey _noteTabsKey = GlobalKey();
  final GlobalKey _noteInputKey = GlobalKey();
  final GlobalKey _submitKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _photoFile = widget.task.proofLocalFile;
    _commentController =
        TextEditingController(text: widget.task.completionComment ?? '');
    _audioPath = widget.task.completionAudioPath;
    _audioSeconds = widget.task.completionAudioSeconds ?? 0;
    if (widget.task.completionVolumeSamples != null &&
        widget.task.completionVolumeSamples!.isNotEmpty) {
      _volumeSamples = List<double>.from(widget.task.completionVolumeSamples!);
    }
    if (_audioPath != null && File(_audioPath!).existsSync()) {
      _preloadAudioDuration(_audioPath!);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      AsmitaCoachMark.showIfFirstTime(
        context,
        storageKey: 'has_seen_coach_mark_facility_complete_task',
        steps: [
          AsmitaCoachMarkStep(
            targetKey: _photoProofKey,
            title: 'Live Photo Proof',
            description:
                'Tap here to capture a live photo of the completed cleaning task.',
          ),
          AsmitaCoachMarkStep(
            targetKey: _noteTabsKey,
            title: 'Comment or Audio Note',
            description:
                'Optionally type a short comment or switch to Audio to record a voice note.',
          ),
          AsmitaCoachMarkStep(
            targetKey: _noteInputKey,
            title: 'Task Notes',
            description:
                'Write any remarks or tap the mic to attach a voice update.',
          ),
          AsmitaCoachMarkStep(
            targetKey: _submitKey,
            title: 'Complete Task',
            description:
                'Tap here to upload your photo proof and mark the task done.',
          ),
        ],
      );
    });

    _playerSub = _audioPlayer.playerStateStream.listen((state) {
      if (!mounted) return;
      final playing = state.playing &&
          state.processingState != ProcessingState.completed;
      if (_isPlaying != playing) {
        setState(() => _isPlaying = playing);
      }
      if (state.processingState == ProcessingState.completed) {
        _audioPlayer.seek(Duration.zero);
        _audioPlayer.pause();
        setState(() {
          _isPlaying = false;
          _playbackPosition = Duration.zero;
        });
      }
    });
    _posSub = _audioPlayer.positionStream.listen((pos) {
      if (!mounted) return;
      setState(() => _playbackPosition = pos);
    });
    _durSub = _audioPlayer.durationStream.listen((dur) {
      if (!mounted || dur == null) return;
      setState(() => _playbackDuration = dur);
    });
  }

  Future<void> _preloadAudioDuration(String path) async {
    try {
      final dur = await _audioPlayer.setFilePath(path);
      _loadedAudioPath = path;
      if (mounted && dur != null) {
        setState(() => _playbackDuration = dur);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _ampSub?.cancel();
    _playerSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _commentController.dispose();
    _audioRecorder.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _capturePhoto() async {
    final File? picked = await AsmitaCameraScreen.open(
      context,
      title: widget.task.title,
      subtitle: 'Live photo proof is required to complete this task',
      frameHint: 'Align work area inside the frame',
    );
    if (picked != null && mounted) {
      setState(() => _photoFile = picked);
    }
  }

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      _recordingTimer?.cancel();
      await _ampSub?.cancel();
      _ampSub = null;
      final path = await _audioRecorder.stop();
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        if (path != null && path.isNotEmpty) {
          _audioPath = path;
          _loadedAudioPath = null;
        }
        if (_volumeSamples.isEmpty) {
          _volumeSamples = [0.15, 0.25, 0.18, 0.22, 0.15];
        }
      });
      if (_audioPath != null && File(_audioPath!).existsSync()) {
        await _preloadAudioDuration(_audioPath!);
      }
      return;
    }

    try {
      if (!await _audioRecorder.hasPermission()) {
        if (!mounted) return;
        AsmitaToast.show(
          context,
          message: 'Microphone permission is required to record audio.',
          type: AsmitaToastType.error,
        );
        return;
      }

      if (_isPlaying) {
        await _audioPlayer.stop();
      }

      final dir = await getTemporaryDirectory();
      final outPath =
          '${dir.path}/task_note_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _audioRecorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: outPath,
      );

      if (!mounted) return;
      setState(() {
        _isRecording = true;
        _audioSeconds = 0;
        _audioPath = null;
        _loadedAudioPath = null;
        _playbackPosition = Duration.zero;
        _playbackDuration = Duration.zero;
        _volumeSamples = [];
      });
      _ampSub = _audioRecorder
          .onAmplitudeChanged(const Duration(milliseconds: 75))
          .listen((amp) {
        if (!mounted || !_isRecording) return;
        // Normalize dBFS (-55..0) into 0.06..1.0 for a responsive volume line
        final level = ((amp.current + 55.0) / 55.0).clamp(0.06, 1.0);
        setState(() {
          _volumeSamples.add(level);
        });
      });
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _audioSeconds++);
        }
      });
    } catch (_) {
      if (!mounted) return;
      AsmitaToast.show(
        context,
        message: 'Could not start audio recording.',
        type: AsmitaToastType.error,
      );
    }
  }

  Future<void> _togglePlayback() async {
    if (_audioPath == null) return;
    final file = File(_audioPath!);
    if (!file.existsSync() || file.lengthSync() == 0) {
      if (!mounted) return;
      AsmitaToast.show(
        context,
        message: 'Recorded audio file is missing or empty.',
        type: AsmitaToastType.error,
      );
      return;
    }
    if (_isPlaying) {
      await _audioPlayer.pause();
      return;
    }
    try {
      if (_loadedAudioPath != _audioPath ||
          _audioPlayer.processingState == ProcessingState.idle) {
        final dur = await _audioPlayer.setFilePath(_audioPath!);
        _loadedAudioPath = _audioPath;
        if (mounted && dur != null) {
          setState(() => _playbackDuration = dur);
        }
      }
      if (_audioPlayer.processingState == ProcessingState.completed) {
        await _audioPlayer.seek(Duration.zero);
      }
      await _audioPlayer.play();
    } catch (_) {
      if (!mounted) return;
      AsmitaToast.show(
        context,
        message: 'Unable to play audio note.',
        type: AsmitaToastType.error,
      );
    }
  }

  String _formatDuration(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _submit() async {
    if (_photoFile == null) {
      AsmitaToast.show(
        context,
        message: 'Please capture a live photo proof first.',
        type: AsmitaToastType.error,
      );
      return;
    }
    if (_isRecording) {
      _recordingTimer?.cancel();
      await _ampSub?.cancel();
      _ampSub = null;
      final path = await _audioRecorder.stop();
      if (path != null && path.isNotEmpty) {
        _audioPath = path;
      }
      _isRecording = false;
    }

    setState(() => _isSubmitting = true);
    String? uploadedUrl;
    try {
      final bytes = await _photoFile!.readAsBytes();
      final b64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      uploadedUrl = await HousekeepingRepository().uploadSelfTaskProof(b64);
    } catch (_) {}

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    Navigator.pop(context);
    final trimmedComment = _commentController.text.trim();
    widget.onCompleted(
      _photoFile!,
      uploadedUrl,
      trimmedComment.isEmpty ? null : trimmedComment,
      _audioPath,
      _audioPath != null ? _audioSeconds : null,
      _audioPath != null && _volumeSamples.isNotEmpty
          ? List<double>.from(_volumeSamples)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final labelColor =
        isDark ? AsmitaPalette.textDarkModeMain : AsmitaPalette.textDark;
    final primaryColor =
        isDark ? const Color(0xFF2563EB) : AsmitaPalette.deepNavy;
    final fillColor = isDark ? AsmitaPalette.surfaceDark : Colors.white;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Live Photo Proof Upload Field
        Text(
          'Photo Proof *',
          style: textTheme.bodyMedium?.copyWith(
            fontFamily: 'Montserrat',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 8),
        KeyedSubtree(
          key: _photoProofKey,
          child: InkWell(
          onTap: _isSubmitting ? null : _capturePhoto,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: _photoFile != null ? 156 : 112,
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _photoFile != null
                    ? AsmitaPalette.successGreen.withValues(alpha: 0.6)
                    : Theme.of(context).dividerColor,
              ),
            ),
            child: _photoFile != null
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: Image.file(_photoFile!, fit: BoxFit.cover),
                      ),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.camera_alt_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Retake',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_a_photo_outlined,
                        size: 28,
                        color: primaryColor,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tap to capture live photo',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: isDark
                              ? AsmitaPalette.textDarkModeMuted
                              : AsmitaPalette.textLight,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        ),
        const SizedBox(height: 16),

        // 2. Comment / Audio Tab (Comment primary, 3 lines default height)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Note (Optional)',
              style: textTheme.bodyMedium?.copyWith(
                fontFamily: 'Montserrat',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: labelColor,
              ),
            ),
            Container(
              key: _noteTabsKey,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildNoteTabChip(
                    index: 0,
                    icon: Icons.chat_bubble_outline_rounded,
                    label: 'Comment',
                    primaryColor: primaryColor,
                    isDark: isDark,
                  ),
                  const SizedBox(width: 4),
                  _buildNoteTabChip(
                    index: 1,
                    icon: Icons.mic_none_rounded,
                    label: 'Audio',
                    primaryColor: primaryColor,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        KeyedSubtree(
          key: _noteInputKey,
          child: _noteTab == 0
              ? TextFormField(
            controller: _commentController,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            style: textTheme.bodyLarge?.copyWith(
              fontFamily: 'Poppins',
              fontSize: 14,
              color: labelColor,
            ),
            decoration: InputDecoration(
              hintText: 'Write a short comment about the work...',
              hintStyle: TextStyle(
                fontFamily: 'Poppins',
                color: isDark
                    ? AsmitaPalette.textDarkModeMuted
                    : AsmitaPalette.textLight.withValues(alpha: 0.6),
                fontSize: 14,
              ),
              filled: true,
              fillColor: fillColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Theme.of(context).dividerColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Theme.of(context).dividerColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: primaryColor, width: 1.5),
              ),
              contentPadding: const EdgeInsets.all(14),
            ),
          )
              : Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Row(
              children: [
                InkWell(
                  onTap: _audioPath != null && !_isRecording
                      ? _togglePlayback
                      : _toggleRecording,
                  borderRadius: BorderRadius.circular(24),
                  child: CircleAvatar(
                    radius: 22,
                    backgroundColor: _isRecording
                        ? AsmitaPalette.actionRed
                        : primaryColor.withValues(alpha: 0.14),
                    child: Icon(
                      _isRecording
                          ? Icons.stop_rounded
                          : _audioPath != null
                              ? (_isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded)
                              : Icons.mic_rounded,
                      color: _isRecording ? Colors.white : primaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _isRecording
                                ? 'Recording voice note...'
                                : _audioPath != null
                                    ? (_isPlaying
                                        ? 'Playing voice note'
                                        : 'Voice note attached')
                                    : 'Tap mic to record voice note',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_isRecording || _audioPath != null)
                            Text(
                              _isPlaying && _playbackDuration > Duration.zero
                                  ? '${_formatDuration(_playbackPosition.inSeconds)} / ${_formatDuration(_playbackDuration.inSeconds)}'
                                  : _formatDuration(_playbackDuration > Duration.zero
                                      ? _playbackDuration.inSeconds
                                      : _audioSeconds),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _isRecording
                                    ? AsmitaPalette.actionRed
                                    : primaryColor,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (_isRecording || _audioPath != null)
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final totalMs = _playbackDuration.inMilliseconds;
                            final posMs = _playbackPosition.inMilliseconds;
                            final progress = _isRecording
                                ? 1.0
                                : (totalMs > 0
                                    ? (posMs / totalMs).clamp(0.0, 1.0)
                                    : 0.0);
                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapDown: (!_isRecording && totalMs > 0)
                                  ? (details) {
                                      final frac = (details.localPosition.dx /
                                              constraints.maxWidth)
                                          .clamp(0.0, 1.0);
                                      _audioPlayer.seek(
                                        Duration(
                                          milliseconds: (totalMs * frac).round(),
                                        ),
                                      );
                                    }
                                  : null,
                              child: SizedBox(
                                width: double.infinity,
                                height: 28,
                                child: CustomPaint(
                                  painter: _VolumeLineGraphPainter(
                                    samples: _volumeSamples.isEmpty
                                        ? const [0.15, 0.2, 0.15]
                                        : _volumeSamples,
                                    progress: progress,
                                    activeColor: _isRecording
                                        ? AsmitaPalette.actionRed
                                        : primaryColor,
                                    inactiveColor: (_isRecording
                                            ? AsmitaPalette.actionRed
                                            : primaryColor)
                                        .withValues(alpha: 0.25),
                                    showPlayhead: !_isRecording &&
                                        (_isPlaying || posMs > 0),
                                  ),
                                ),
                              ),
                            );
                          },
                        )
                      else
                        const Text(
                          'Optional audio update instead of typing',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AsmitaPalette.textLight,
                          ),
                        ),
                    ],
                  ),
                ),
                if (_audioPath != null && !_isRecording)
                  IconButton(
                    tooltip: 'Remove audio',
                    onPressed: () async {
                      await _audioPlayer.stop();
                      if (mounted) {
                        setState(() {
                          _audioPath = null;
                          _loadedAudioPath = null;
                          _audioSeconds = 0;
                          _playbackPosition = Duration.zero;
                          _playbackDuration = Duration.zero;
                          _volumeSamples = [];
                        });
                      }
                    },
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AsmitaPalette.actionRed,
                    ),
                  ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 20),
        Row(
          children: [
            if (widget.onMarkIncomplete != null) ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isSubmitting
                      ? null
                      : () {
                          Navigator.pop(context);
                          widget.onMarkIncomplete!();
                        },
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: const Text('Mark Pending'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ] else ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _isSubmitting ? null : () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Cancel'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: KeyedSubtree(
                key: _submitKey,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_rounded, size: 18),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                widget.task.isCompleted
                                    ? 'Save Update'
                                    : 'Complete Task',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNoteTabChip({
    required int index,
    required IconData icon,
    required String label,
    required Color primaryColor,
    required bool isDark,
  }) {
    final selected = _noteTab == index;
    return InkWell(
      onTap: () => setState(() => _noteTab = index),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? const Color(0xFF1E293B) : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? primaryColor : AsmitaPalette.textLight,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? (isDark ? Colors.white : AsmitaPalette.textDark)
                    : AsmitaPalette.textLight,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VolumeLineGraphPainter extends CustomPainter {
  final List<double> samples;
  final double progress;
  final Color activeColor;
  final Color inactiveColor;
  final bool showPlayhead;

  const _VolumeLineGraphPainter({
    required this.samples,
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
    required this.showPlayhead,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty || size.width <= 0 || size.height <= 0) return;

    final int count = samples.length;
    final double bottomY = size.height - 2;
    final double usableHeight = size.height - 4;
    final double stepX = count > 1 ? size.width / (count - 1) : size.width;

    final Path fullPath = Path();
    for (int i = 0; i < count; i++) {
      final double x = count > 1 ? i * stepX : size.width / 2;
      final double amp = samples[i].clamp(0.05, 1.0);
      final double y = bottomY - (amp * usableHeight);
      if (i == 0) {
        fullPath.moveTo(x, y);
      } else {
        final double prevX = (i - 1) * stepX;
        final double prevY =
            bottomY - (samples[i - 1].clamp(0.05, 1.0) * usableHeight);
        final double midX = (prevX + x) / 2;
        fullPath.cubicTo(midX, prevY, midX, y, x, y);
      }
    }

    final Paint inactivePaint = Paint()
      ..color = inactiveColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(fullPath, inactivePaint);

    final double playX = (size.width * progress.clamp(0.0, 1.0));
    if (playX > 0) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, playX, size.height));

      final Path fillPath = Path.from(fullPath)
        ..lineTo(size.width, bottomY)
        ..lineTo(0, bottomY)
        ..close();
      final Paint fillPaint = Paint()
        ..color = activeColor.withValues(alpha: 0.14)
        ..style = PaintingStyle.fill;
      canvas.drawPath(fillPath, fillPaint);

      final Paint activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(fullPath, activePaint);
      canvas.restore();
    }

    if (showPlayhead) {
      final Paint headPaint = Paint()
        ..color = activeColor
        ..strokeWidth = 1.8;
      canvas.drawLine(
        Offset(playX, 1),
        Offset(playX, size.height - 1),
        headPaint,
      );
      canvas.drawCircle(
        Offset(playX, size.height / 2),
        3.2,
        Paint()..color = activeColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VolumeLineGraphPainter oldDelegate) {
    return oldDelegate.samples != samples ||
        oldDelegate.progress != progress ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.inactiveColor != inactiveColor ||
        oldDelegate.showPlayhead != showPlayhead;
  }
}
