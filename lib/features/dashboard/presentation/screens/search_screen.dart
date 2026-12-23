import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:intl/intl.dart' as intl;
import '../../../../core/widgets/app_skeleton.dart';
import '../../../../core/widgets/app_refresh.dart';
import '../../../../core/widgets/asmita_primary_header.dart';
import '../../../visitor_management/bloc/industrial_visit_bloc.dart';
import '../../bloc/search/search_bloc.dart';
import '../../bloc/search/search_event.dart';
import '../../bloc/search/search_state.dart';
import '../../../../core/widgets/asmita_visitor_card.dart';
import '../../../visitor_management/data/models/industrial_visit_model.dart';

class AsmitaSearchScreen extends StatefulWidget {
  final VoidCallback? onBack;
  final Function(int)? onQuickRedirect;

  const AsmitaSearchScreen({
    super.key,
    this.onBack,
    this.onQuickRedirect,
  });

  @override
  State<AsmitaSearchScreen> createState() => _AsmitaSearchScreenState();
}

class _AsmitaSearchScreenState extends State<AsmitaSearchScreen> {
  final TextEditingController _searchController = TextEditingController();

  final List<String> _recentSearches = ['Amazon', 'Plumber', 'A-204'];
  final List<String> _searchModules = ['Gate Records', 'Community', 'Services', 'Users'];
  
  String _selectedModule = 'Gate Records';
  bool _hintsExpanded = false;
  bool _hasSearched = false;
  String _currentSearchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _executeSearch(String query) {
    if (query.trim().isEmpty) return;
    setState(() {
      _currentSearchQuery = query.trim();
      _hasSearched = true;
      if (!_recentSearches.contains(_currentSearchQuery)) {
        _recentSearches.insert(0, _currentSearchQuery);
        if (_recentSearches.length > 3) _recentSearches.removeLast();
      }
    });

    context.read<SearchBloc>().add(SearchInitiated(
      query: _currentSearchQuery,
      module: _selectedModule,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search Input Row Container Block
            AsmitaPrimaryHeader(
              subtitleOverride: 'Search',
              showBackButton: true,
              onBackPressed: () {
                if (widget.onBack != null) {
                  widget.onBack!();
                } else {
                  Navigator.of(context).maybePop();
                }
              },
            ),
            Container(
              padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Theme.of(context).dividerColor, width: 1.2),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          Icon(Icons.search_rounded, color: Theme.of(context).iconTheme.color, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              autofocus: true,
                              textInputAction: TextInputAction.search,
                              onSubmitted: _executeSearch,
                              style: TextStyle(fontFamily: 'Poppins', fontSize: 14, color: Theme.of(context).textTheme.bodyLarge?.color),
                              decoration: InputDecoration(
                                hintText: 'Search services, utilities or logs...',
                                hintStyle: TextStyle(color: Theme.of(context).hintColor, fontSize: 13, fontWeight: FontWeight.w400),
                                border: InputBorder.none,
                                filled: false,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                          if (_searchController.text.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _searchController.clear();
                                  _hasSearched = false;
                                });
                                context.read<SearchBloc>().add(SearchCleared());
                              },
                              child: Icon(Icons.cancel_rounded, color: Theme.of(context).iconTheme.color, size: 18),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            
            Divider(color: Theme.of(context).dividerColor, height: 1),

            Expanded(
              child: _hasSearched ? _buildSearchResults() : _buildSearchInitialState(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchInitialState() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE2E8F0);
    final primaryColor = Theme.of(context).colorScheme.primary;

    final scopeMeta = _scopeMetadata(_selectedModule);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        // 1. Recent Searches Card
        if (_recentSearches.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recent Searches',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : primaryColor,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _recentSearches.clear()),
                      child: const Text(
                        'Clear',
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _recentSearches.map((item) {
                    return InkWell(
                      onTap: () {
                        _searchController.text = item;
                        _executeSearch(item);
                      },
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.access_time_rounded,
                              size: 14,
                              color: isDark
                                  ? Colors.white60
                                  : const Color(0xFF64748B),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              item,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 2. Search in? Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Search in?',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : primaryColor,
                    ),
                  ),
                  Text(
                    'Active: $_selectedModule',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white70 : primaryColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: borderColor),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.all(4),
                    child: Row(
                    children: _searchModules.map((item) {
                      final isSelected = _selectedModule == item;
                      return GestureDetector(
                        onTap: () => setState(() {
                          _selectedModule = item;
                          _hintsExpanded = false;
                        }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? primaryColor
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Text(
                            item,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 11.5,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: isSelected
                                  ? Colors.white
                                  : (isDark
                                        ? Colors.white70
                                        : const Color(0xFF334155)),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. QUICK SCOPE & HINTS Card
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(15),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'QUICK SCOPE & HINTS',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: Colors.white,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _selectedModule,
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      scopeMeta.title,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      scopeMeta.description,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 12,
                        height: 1.45,
                        color: isDark
                            ? Colors.white70
                            : const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Divider(height: 1, color: borderColor),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          'Try:',
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.white54
                                : const Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final hints = scopeMeta.hints;
                              if (_hintsExpanded || hints.length <= 1) {
                                return Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: hints
                                      .map(
                                        (hint) => _buildHintChip(
                                          hint,
                                          isDark: isDark,
                                          borderColor: borderColor,
                                          primaryColor: primaryColor,
                                        ),
                                      )
                                      .toList(),
                                );
                              }

                              const badgeReserve = 44.0;
                              double usedWidth = 0;
                              int visibleCount = 0;
                              for (int i = 0; i < hints.length; i++) {
                                final tp = TextPainter(
                                  text: TextSpan(
                                    text: hints[i],
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  textDirection: TextDirection.ltr,
                                )..layout();
                                final chipW = tp.width + 22;
                                final needed =
                                    usedWidth +
                                    (visibleCount > 0 ? 8 : 0) +
                                    chipW;
                                final remainingAfter = hints.length - (i + 1);
                                final maxAllowed = remainingAfter > 0
                                    ? constraints.maxWidth - badgeReserve
                                    : constraints.maxWidth;
                                if (needed <= maxAllowed || visibleCount == 0) {
                                  usedWidth = needed;
                                  visibleCount++;
                                } else {
                                  break;
                                }
                              }

                              final hiddenCount = hints.length - visibleCount;
                              return Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (int i = 0; i < visibleCount; i++)
                                    _buildHintChip(
                                      hints[i],
                                      isDark: isDark,
                                      borderColor: borderColor,
                                      primaryColor: primaryColor,
                                    ),
                                  if (hiddenCount > 0)
                                    InkWell(
                                      onTap: () => setState(
                                        () => _hintsExpanded = true,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: primaryColor.withValues(
                                            alpha: isDark ? 0.25 : 0.1,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: primaryColor.withValues(
                                              alpha: 0.35,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          '+$hiddenCount',
                                          style: TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? Colors.white
                                                : primaryColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4. Quick Latest Records Card
        _buildQuickRecordsCard(
          isDark: isDark,
          cardBg: cardBg,
          borderColor: borderColor,
          primaryColor: primaryColor,
        ),
      ],
    );
  }

  Widget _buildQuickRecordsCard({
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color primaryColor,
  }) {
    if (_selectedModule != 'Gate Records') {
      return const SizedBox.shrink();
    }

    List<IndustrialVisitModel> visits = const [];
    try {
      final visitState = context.watch<IndustrialVisitBloc>().state;
      visits = visitState.visits.take(3).toList();
    } catch (_) {}

    if (visits.isEmpty) return const SizedBox.shrink();

    final headerBg = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : const Color(0xFFF8FAFC);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: headerBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(15),
              ),
              border: Border(bottom: BorderSide(color: borderColor)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'QUICK GATE RECORDS (${visits.length})',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: isDark ? Colors.white70 : primaryColor,
                  ),
                ),
                Text(
                  _selectedModule,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white54 : const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          for (int i = 0; i < visits.length; i++) ...[
            if (i > 0) Divider(height: 1, color: borderColor),
            _buildQuickRecordRow(visits[i], isDark: isDark),
          ],
        ],
      ),
    );
  }

  Widget _buildQuickRecordRow(
    IndustrialVisitModel visit, {
    required bool isDark,
  }) {
    final passCode = visit.passCode?.isNotEmpty == true ? visit.passCode! : '';
    final title = passCode.isNotEmpty
        ? '${visit.cleanVisitorName} • $passCode'
        : visit.cleanVisitorName;
    final subParts = <String>[
      if (visit.floor?.isNotEmpty == true) visit.floor!,
      if (visit.departmentName?.isNotEmpty == true) visit.departmentName!,
      if (visit.hostName?.isNotEmpty == true) 'Host: ${visit.hostName!}',
    ];
    final dt = visit.createdAt ?? visit.checkInAt;
    final timeStr = dt != null
        ? intl.DateFormat('dd MMM yyyy, hh:mm a').format(dt.toLocal())
        : '';

    final statusUpper = visit.status.name.toUpperCase();
    final isPositive =
        statusUpper == 'CHECKED_IN' ||
        statusUpper == 'INSIDE' ||
        statusUpper == 'APPROVED' ||
        statusUpper == 'ACTIVE';
    final pillBg = isPositive
        ? const Color(0xFFECFDF5)
        : const Color(0xFFFEF2F2);
    final pillFg = isPositive
        ? const Color(0xFF059669)
        : const Color(0xFFEF4444);

    return InkWell(
      onTap: () => AsmitaVisitorCard.showVisitDetailsSheet(context, visit),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: pillBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    visit.status.name[0].toUpperCase() +
                        visit.status.name.substring(1).toLowerCase(),
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: pillFg,
                    ),
                  ),
                ),
              ],
            ),
            if (subParts.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                subParts.join(' • '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 11.5,
                  color: isDark ? Colors.white70 : const Color(0xFF64748B),
                ),
              ),
            ],
            if (timeStr.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                timeStr,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 11,
                  color: isDark ? Colors.white54 : const Color(0xFF94A3B8),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHintChip(
    String hint, {
    required bool isDark,
    required Color borderColor,
    required Color primaryColor,
  }) {
    return InkWell(
      onTap: () {
        _searchController.text = hint;
        _executeSearch(hint);
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          hint,
          style: TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.white : primaryColor,
          ),
        ),
      ),
    );
  }

  ({String title, String description, List<String> hints}) _scopeMetadata(
    String module,
  ) {
    switch (module) {
      case 'Community':
        return (
          title: 'Community Posts & Notices',
          description:
              'Search announcements, society circulars, discussions, and pinned updates.',
          hints: const ['Maintenance', 'Notice', 'Meeting', 'Parking'],
        );
      case 'Services':
        return (
          title: 'Services & Amenities',
          description:
              'Find utility services, facility bookings, and maintenance categories.',
          hints: const ['Plumber', 'Electrician', 'Clubhouse', 'Cleaning'],
        );
      case 'Users':
        return (
          title: 'Users & Staff Directory',
          description:
              'Look up residents, hosts, department contacts, and campus extensions.',
          hints: const ['Development', 'Security', 'Reception', 'Admin'],
        );
      case 'Gate Records':
      default:
        return (
          title: 'Gate Records & Visitor Passes',
          description:
              'Look up active or expired visitor passes, entry codes (e.g., WP-804374), delivery logs, or flat check-ins.',
          hints: const ['WP-804374', 'Test 2', 'Amazon', 'A-204'],
        );
    }
  }

  Widget _buildSearchSkeleton() {
    return AsmitaSkeleton(
      isLoading: true,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          children: List.generate(3, (index) {
            if (_selectedModule == 'Gate Records') {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: AsmitaSkeleton.visitorCard(showActions: false),
              );
            }
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Theme.of(context).dividerColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  AsmitaSkeleton.circle(size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AsmitaSkeleton.text(width: 130, height: 14),
                        const SizedBox(height: 6),
                        AsmitaSkeleton.text(width: 170, height: 11),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            AsmitaSkeleton.bone(width: 58, height: 18, borderRadius: 6),
                            const SizedBox(width: 8),
                            AsmitaSkeleton.bone(width: 72, height: 18, borderRadius: 6),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  AsmitaSkeleton.bone(width: 34, height: 34, borderRadius: 8),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildSearchResults() {
    return BlocBuilder<SearchBloc, SearchState>(
      builder: (context, state) {
        if (state is SearchLoading) {
          return _buildSearchSkeleton();
        }

        if (state is SearchError) {
          return Center(
            child: Text(
              state.message,
              style: TextStyle(
                fontFamily: 'Montserrat',
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
          );
        }

        if (state is SearchLoaded) {
          final results = state.results;

          return CustomScrollView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              AppRefresh.sliver(
                onRefresh: () async {
                  _executeSearch(_currentSearchQuery);
                },
              ),
              SliverPadding(
                padding: const EdgeInsets.all(20),
                sliver: SliverList.list(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3)),
                      ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.info_outline_rounded, color: Theme.of(context).colorScheme.primary, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Searched for "$_currentSearchQuery" in $_selectedModule',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (results.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Text(
                      'No results found',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                    ),
                  ),
                )
              else
                ...results.map((rawItem) {
                  if (_selectedModule == 'Gate Records') {
                    final visit = IndustrialVisitModel.fromJson(
                      Map<String, dynamic>.from(rawItem as Map),
                    );
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: AsmitaVisitorCard.fromIndustrialVisit(
                        visit: visit,
                        onTap: () => AsmitaVisitorCard.showVisitDetailsSheet(
                          context,
                          visit,
                        ),
                      ),
                    );
                  } else if (_selectedModule == 'Users') {
                    final name = rawItem['full_name'] ?? rawItem['name'] ?? 'Staff Member';
                    final phone = (rawItem['mobile_number'] ?? rawItem['phone'] ?? '').toString();
                    
                    // Parse extension and role from role_details JSON or direct fields
                    dynamic roleDetails = rawItem['role_details'];
                    String ext = '';
                    String designation = rawItem['primary_role'] ?? rawItem['role'] ?? 'Staff';
                    String department = rawItem['department_name'] ?? rawItem['department'] ?? '';
                    
                    if (roleDetails is Map) {
                      ext = (roleDetails['extension'] ?? roleDetails['ext'] ?? '').toString();
                      if (roleDetails['designation'] != null) {
                        designation = roleDetails['designation'].toString();
                      }
                      if (roleDetails['department'] != null && department.isEmpty) {
                        department = roleDetails['department'].toString();
                      }
                    }
                    if (ext.isEmpty) {
                      ext = (rawItem['extension'] ?? rawItem['ext'] ?? '').toString();
                    }

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Theme.of(context).dividerColor),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.02),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                            child: Text(
                              name.isNotEmpty ? name[0].toUpperCase() : 'U',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name.toString(),
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  department.isNotEmpty ? '$designation • $department' : designation,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 11,
                                    color: Theme.of(context).textTheme.bodySmall?.color,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    if (ext.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.dialer_sip_rounded,
                                              size: 10,
                                              color: Theme.of(context).colorScheme.primary,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Ext: $ext',
                                              style: TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: Theme.of(context).colorScheme.primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    if (phone.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.phone_iphone_rounded,
                                              size: 10,
                                              color: Theme.of(context).textTheme.bodySmall?.color,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              phone,
                                              style: TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: Theme.of(context).textTheme.bodySmall?.color,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (phone.isNotEmpty)
                            IconButton(
                              onPressed: () async {
                                final uri = Uri.parse('tel:$phone');
                                if (await canLaunchUrl(uri)) {
                                  await launchUrl(uri);
                                }
                              },
                              icon: const Icon(
                                Icons.phone_in_talk_rounded,
                                size: 18,
                                color: Color(0xFF10B981),
                              ),
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.12),
                                padding: const EdgeInsets.all(8),
                              ),
                            ),
                        ],
                      ),
                    );
                  } else {
                    // Fallback card for Services & Community
                    final title = rawItem['name'] ?? rawItem['title'] ?? rawItem['visitor_name'] ?? rawItem['sender_name'] ?? 'Result';
                    final subtitle = rawItem['description'] ?? rawItem['message'] ?? rawItem['subtitle'] ?? '';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Theme.of(context).dividerColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title.toString(),
                            style: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600, fontSize: 13.5),
                          ),
                          if (subtitle.toString().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              subtitle.toString(),
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11.5,
                                color: Theme.of(context).textTheme.bodySmall?.color,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    );
                  }
                }),
              ],
            ),
          ),
        ],
      );
    }

        return const SizedBox.shrink();
      },
    );
  }
}