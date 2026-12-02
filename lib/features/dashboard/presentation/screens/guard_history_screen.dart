import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/widgets/asmita_visitor_card.dart';
import '../../../visitor_management/data/models/industrial_visit_model.dart';

import '../../../../core/constants/design_system.dart';
import '../../../../core/widgets/app_skeleton.dart';
import '../../../../core/widgets/asmita_primary_header.dart';
import '../../../../core/widgets/asmita_animated_refresh.dart';
import '../../../visitor_management/bloc/guard_gate_bloc.dart';
import '../../../visitor_management/bloc/guard_gate_event.dart';
import '../../../visitor_management/bloc/guard_gate_state.dart';

class GuardHistoryScreen extends StatefulWidget {
  const GuardHistoryScreen({super.key});

  @override
  State<GuardHistoryScreen> createState() => _GuardHistoryScreenState();
}

class _GuardHistoryScreenState extends State<GuardHistoryScreen> {
  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  void _loadHistory() {
    context.read<GuardGateBloc>().add(LoadGuardHistory());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          AsmitaPrimaryHeader(
            subtitleOverride: 'Gate History',
            showBackButton: true,
            allowPropertySwitching: false,
          ),
          Expanded(
            child: BlocBuilder<GuardGateBloc, GuardGateState>(
              builder: (context, state) {
                if (state.status == GuardGateStatus.loading && state.historyRecords.isEmpty) {
                  return _buildHistorySkeleton(context);
                }

                if (state.status == GuardGateStatus.error && state.historyRecords.isEmpty) {
                  final isDark = Theme.of(context).brightness == Brightness.dark;
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline, size: 48, color: isDark ? AsmitaPalette.textDarkModeMuted : Colors.grey),
                        const SizedBox(height: 16),
                        Text(
                          state.errorMessage ?? 'Failed to load history',
                          style: TextStyle(color: isDark ? AsmitaPalette.textDarkModeMuted : Colors.grey),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _loadHistory,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).colorScheme.primary,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  );
                }

                if (state.historyRecords.isEmpty) {
                  final isDark = Theme.of(context).brightness == Brightness.dark;
                  return CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    slivers: [
                      AsmitaAnimatedRefresh(
                        onRefresh: () async {
                          _loadHistory();
                          await Future.delayed(const Duration(seconds: 1));
                        },
                      ),
                      SliverFillRemaining(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 100),
                          child: Center(
                            child: Text(
                              'No visitor records found.',
                              style: TextStyle(color: isDark ? AsmitaPalette.textDarkModeMuted : Colors.grey),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }

                return CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                  slivers: [
                    AsmitaAnimatedRefresh(
                      onRefresh: () async {
                        _loadHistory();
                        await Future.delayed(const Duration(seconds: 1));
                      },
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.all(16).copyWith(bottom: 180),
                      sliver: SliverList.builder(
                        itemCount: state.historyRecords.length,
                        itemBuilder: (context, index) {
                          final item = Map<String, dynamic>.from(
                            state.historyRecords[index] as Map,
                          );
                          final visit = IndustrialVisitModel.fromJson(item);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: AsmitaVisitorCard.fromIndustrialVisit(
                              visit: visit,
                              onTap: () => AsmitaVisitorCard.showVisitDetailsSheet(
                                context,
                                visit,
                              ),
                            ),
                          );
                        },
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

  Widget _buildHistorySkeleton(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AsmitaSkeleton(
      isLoading: true,
      child: ListView.builder(
        padding: const EdgeInsets.all(16).copyWith(bottom: 180),
        itemCount: 6,
        physics: const NeverScrollableScrollPhysics(),
        itemBuilder: (context, index) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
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
                      : Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                AsmitaSkeleton.circle(size: 48),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AsmitaSkeleton.text(width: 130, height: 15, borderRadius: 4),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          AsmitaSkeleton.pill(width: 70, height: 20),
                          const SizedBox(width: 8),
                          AsmitaSkeleton.circle(size: 4),
                          const SizedBox(width: 8),
                          AsmitaSkeleton.text(width: 65, height: 12, borderRadius: 3),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AsmitaSkeleton.bone(width: 12, height: 12, borderRadius: 2),
                        const SizedBox(width: 4),
                        AsmitaSkeleton.text(width: 50, height: 12, borderRadius: 3),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AsmitaSkeleton.bone(width: 12, height: 12, borderRadius: 2),
                        const SizedBox(width: 4),
                        AsmitaSkeleton.text(width: 50, height: 12, borderRadius: 3),
                      ],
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
}
