import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../config/env_config.dart';
import '../constants/design_system.dart';
import '../utils/property_role_resolver.dart';
import 'app_skeleton.dart';
import 'asmita_bottom_sheet.dart';
import 'asmita_toast.dart';
import '../../features/auth/bloc/auth_bloc.dart';
import '../../features/auth/bloc/auth_state.dart';
import '../../features/visitor_management/data/models/industrial_visit_model.dart';
import '../../features/visitor_management/bloc/industrial_visit_bloc.dart';
import '../../features/visitor_management/bloc/industrial_visit_event.dart';

/// Global, reusable Executive Visitor Card component.
/// Standardized across Resident, Employee, Receptionist, Guard, and Director dashboards.
class AsmitaVisitorCard extends StatelessWidget {
  /// Primary visitor name or entity (e.g. "RUSHISH MEWADA" or "Amazon Courier")
  final String title;

  /// Secondary descriptive label (e.g. "Visiting IT Department" or "Pre-approved by John")
  final String? subtitle;

  /// Category name (e.g. "delivery", "cab", "visitor", "vip")
  final String? category;

  /// Company name (e.g. "Amazon", "Uber", "Swiggy")
  final String? company;

  /// Visitor photo URL if available
  final String? photoUrl;

  /// Leading icon override (defaults to person or delivery icon)
  final IconData? icon;

  /// Gradient colors for squircle avatar
  final List<Color>? avatarGradient;

  /// Whether this is a Pre-Approved visitor
  final bool isPreApproved;

  /// Whether this is a VIP guest
  final bool isVip;

  /// Whether to display the subtitle purpose/category text next to the badge on the card header
  final bool showSubtitle;

  /// Whether the visit is outside authorized schedule
  final bool isOutsideSchedule;

  /// Formatted entry/scheduled time and date (e.g. "11:56 AM • 23 Oct 2026")
  final String? timeAndDate;

  /// Secondary meta block label (e.g. "DEPARTMENT", "ACCESS GATE", "VEHICLE", "SLOT")
  final String? metaLabel;

  /// Secondary meta block value (e.g. "IT Dept", "Main Gate", "MH01DD1878")
  final String? metaValue;

  /// Secondary meta block icon
  final IconData? metaIcon;

  /// Digital pass code (e.g. "PASS-2026-0009")
  final String? passCode;

  /// Whether a QR code token is available
  final bool hasQrCode;

  /// Status label (e.g. "PENDING", "APPROVED", "EXPIRED", "CHECKED IN")
  final String? statusLabel;

  /// Status badge background color
  final Color? statusFillColor;

  /// Status badge text/icon color
  final Color? statusTextColor;

  /// Status icon
  final IconData? statusIcon;

  /// Card tap callback
  final VoidCallback? onTap;

  /// Approve action callback
  final VoidCallback? onApprove;
  final String? approveLabel;

  /// Deny / Reject action callback
  final VoidCallback? onDeny;
  final String? denyLabel;

  /// Acknowledge action callback
  final VoidCallback? onAcknowledge;
  final bool isAcknowledged;

  /// Resend approval request callback
  final VoidCallback? onResend;

  /// Custom bottom actions or trailing widget
  final Widget? bottomActions;
  final Widget? trailing;

  const AsmitaVisitorCard({
    super.key,
    required this.title,
    this.subtitle,
    this.category,
    this.company,
    this.photoUrl,
    this.icon,
    this.avatarGradient,
    this.isPreApproved = false,
    this.isVip = false,
    this.showSubtitle = true,
    this.isOutsideSchedule = false,
    this.timeAndDate,
    this.metaLabel,
    this.metaValue,
    this.metaIcon,
    this.passCode,
    this.hasQrCode = false,
    this.statusLabel,
    this.statusFillColor,
    this.statusTextColor,
    this.statusIcon,
    this.onTap,
    this.onApprove,
    this.approveLabel,
    this.onDeny,
    this.denyLabel,
    this.onAcknowledge,
    this.isAcknowledged = false,
    this.onResend,
    this.bottomActions,
    this.trailing,
  });

  /// Factory constructor to render directly from an [IndustrialVisitModel]
  factory AsmitaVisitorCard.fromIndustrialVisit({
    Key? key,
    required IndustrialVisitModel visit,
    BuildContext? context,
    bool showSubtitle = false,
    VoidCallback? onTap,
    VoidCallback? onApprove,
    String? approveLabel,
    VoidCallback? onDeny,
    String? denyLabel,
    VoidCallback? onAcknowledge,
    bool isAcknowledged = false,
    VoidCallback? onResend,
    Widget? bottomActions,
    Widget? trailing,
  }) {
    final isDark = context != null && Theme.of(context).brightness == Brightness.dark;

    final String title = visit.isDelivery
        ? '${visit.deliveryCompany ?? "Courier"} Delivery'
        : (visit.cleanVisitorName.isNotEmpty ? visit.cleanVisitorName : 'Guest Visitor');

    final String subtitle = visit.deliveryCompany ??
        (visit.cleanPurpose.isNotEmpty
            ? visit.cleanPurpose
            : (visit.isDelivery
                ? 'Package Delivery'
                : (visit.departmentName != null
                    ? 'Visiting ${visit.departmentName}'
                    : 'Guest Visit')));

    // Time & Date format
    final DateTime? dt = visit.checkInAt ?? visit.checkOutAt ?? visit.createdAt;
    String timeAndDate = 'Scheduled Visit';
    if (dt != null) {
      final now = DateTime.now();
      final loc = dt.toLocal();
      final isToday = loc.year == now.year && loc.month == now.month && loc.day == now.day;
      final timeStr = DateFormat('hh:mm a').format(loc);
      timeAndDate = isToday
          ? '$timeStr • Today'
          : '$timeStr • ${DateFormat('dd MMM yyyy').format(loc)}';
    }

    // Meta cell logic
    final bool hasVehicle = visit.vehicleNumber != null && visit.vehicleNumber!.trim().isNotEmpty;
    final String metaLabel = hasVehicle
        ? 'VEHICLE'
        : (visit.departmentName != null && visit.departmentName!.trim().isNotEmpty
            ? 'DEPARTMENT'
            : 'ACCESS GATE');
    final String metaValue = hasVehicle
        ? visit.vehicleNumber!
        : (visit.departmentName ?? 'General Campus');
    final IconData metaIcon = hasVehicle
        ? Icons.directions_car_filled_rounded
        : (visit.departmentName != null ? Icons.business_rounded : Icons.meeting_room_rounded);

    return AsmitaVisitorCard(
      key: key,
      title: title,
      subtitle: subtitle,
      category: visit.isDelivery ? 'delivery' : (hasVehicle ? 'cab' : 'visitor'),
      company: visit.deliveryCompany,
      photoUrl: visit.visitorPhotoUrl,
      icon: visit.isDelivery
          ? Icons.local_shipping_rounded
          : (visit.isCheckedIn
              ? Icons.how_to_reg_rounded
              : Icons.person_rounded),
      isPreApproved: visit.isPreApproved,
      isVip: visit.isVip,
      showSubtitle: false,
      timeAndDate: timeAndDate,
      metaLabel: metaLabel,
      metaValue: metaValue,
      metaIcon: metaIcon,
      passCode: (visit.passCode != null && visit.passCode!.isNotEmpty)
          ? visit.passCode
          : visit.requestNumber,
      hasQrCode: visit.statusToken != null && visit.statusToken!.isNotEmpty,
      statusLabel: visit.status.label,
      statusFillColor: visit.status.fillColor(isDark),
      statusTextColor: visit.status.textColor(isDark),
      statusIcon: visit.status.iconData,
      onTap: onTap ?? (context != null ? () => showVisitDetailsSheet(context, visit) : null),
      onApprove: onApprove,
      approveLabel: approveLabel,
      onDeny: onDeny,
      denyLabel: denyLabel,
      onAcknowledge: onAcknowledge,
      isAcknowledged: isAcknowledged,
      onResend: onResend,
      bottomActions: bottomActions,
      trailing: trailing,
    );
  }

  /// Universal photo avatar widget replicating the robust multi-format loader
  /// from Visitor History and Visits & Passes screens.
  static Widget buildVisitorPhotoAvatar(
    IndustrialVisitModel visit, {
    double size = 48,
  }) {
    final photo = visit.visitorPhotoUrl?.trim();
    final isDelivery = visit.isDelivery;
    final displayName = visit.cleanVisitorName.isNotEmpty
        ? visit.cleanVisitorName
        : (isDelivery ? (visit.deliveryCompany ?? 'Delivery') : 'Visitor');
    final initial = displayName.trim().isNotEmpty
        ? displayName.trim()[0].toUpperCase()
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
        child: isDelivery && (photo == null || photo.isEmpty)
            ? Icon(
                Icons.local_shipping_rounded,
                size: size * 0.5,
                color: Colors.white,
              )
            : Text(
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
        final base64Str = commaIndex != -1 ? photo.substring(commaIndex + 1) : photo;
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
        placeholder: (context, url) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: AsmitaSkeleton.bone(
              width: size,
              height: size,
              borderRadius: size / 2,
            ),
          ),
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

  /// Global helper to display the executive visitor slide-up pass details modal
  static void showVisitDetailsSheet(
    BuildContext context,
    IndustrialVisitModel visit,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isPending = visit.isPending;
    final expiryTime = visit.passCodeExpiresAt;
    final isExpired =
        visit.status == IndustrialVisitStatus.expired ||
        (expiryTime != null && expiryTime.isBefore(DateTime.now()));
    final isWithin30Min = expiryTime != null
        ? DateTime.now().difference(expiryTime).inMinutes.abs() <= 30
        : (visit.createdAt != null &&
            DateTime.now().difference(visit.createdAt!).inMinutes.abs() <= 30);
    final canResend = isExpired && isWithin30Min;

    String userRole = '';
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      final rawRole = authState.sessionRole.isNotEmpty == true
          ? authState.sessionRole
          : (authState.user.systemRole?.isNotEmpty == true
              ? authState.user.systemRole
              : authState.user.primaryRole);
      userRole = PropertyRoleResolver.normalizeRole(
        rawRole,
        scope: authState.user.roleScope,
        power: authState.user.rolePower,
        isIndustrial: true,
      );
    }
    final isSecurityOrReceptionist = PropertyRoleResolver.canCheckInOut(
      authState is AuthAuthenticated ? authState.user : null,
      role: userRole,
    );

    showAsmitaBottomSheet(
      context: context,
      title: 'Visitor Pass Details',
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Executive Boarding Pass / Digital Pass Header Card
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), AsmitaPalette.deepNavy],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.15),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AsmitaPalette.deepNavy.withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Upper Row: Avatar, Visitor Name, Category & Status Pill
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        buildVisitorPhotoAvatar(visit, size: 48),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                visit.cleanVisitorName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                  color: Colors.white,
                                  letterSpacing: 0.2,
                                  height: 1.2,
                                ),
                              ),
                              if (visit.isVip) ...[
                                const SizedBox(height: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFF59E0B),
                                        Color(0xFFD97706),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(
                                          0xFFF59E0B,
                                        ).withValues(alpha: 0.35),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.workspace_premium_rounded,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                      SizedBox(width: 3),
                                      Text(
                                        'VIP',
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Status Badge in header (Solid white background capsule pill)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                visit.status.iconData,
                                size: 12,
                                color: visit.status.lightTextColor,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                visit.status.label,
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: visit.status.lightTextColor,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Perforated ticket dash divider
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: List.generate(
                        24,
                        (index) => Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Container(
                              height: 1.5,
                              color: index.isEven
                                  ? Colors.white.withValues(alpha: 0.22)
                                  : Colors.transparent,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Lower Section: Full-Width Digital Pass Code Strip
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.vpn_key_rounded,
                                      size: 11,
                                      color: Colors.white60,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'PASS CODE',
                                      style: TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white.withValues(
                                          alpha: 0.7,
                                        ),
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  visit.passCode ?? visit.requestNumber,
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (visit.passCode != null)
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () {
                                  Clipboard.setData(
                                    ClipboardData(text: visit.passCode!),
                                  );
                                  HapticFeedback.lightImpact();
                                  AsmitaToast.show(
                                    context,
                                    message:
                                        'Pass code ${visit.passCode} copied!',
                                    type: AsmitaToastType.success,
                                  );
                                },
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.25,
                                      ),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.copy_rounded,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                      SizedBox(width: 5),
                                      Text(
                                        'Copy',
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 2. Structured Information Card
            Container(
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1E293B).withValues(alpha: 0.35)
                    : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Theme.of(
                    context,
                  ).dividerColor.withValues(alpha: isDark ? 0.3 : 0.8),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDetailRow(
                    context,
                    icon: Icons.flag_rounded,
                    label: 'Current Status',
                    customValue: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: visit.status.fillColor(isDark),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            visit.status.iconData,
                            size: 13,
                            color: visit.status.textColor(isDark),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            visit.status.label,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: visit.status.textColor(isDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (visit.cleanPurpose.isNotEmpty) ...[
                    _buildRowDivider(context),
                    _buildDetailRow(
                      context,
                      icon: Icons.info_outline_rounded,
                      label: 'Purpose of Visit',
                      value: visit.cleanPurpose,
                    ),
                  ],
                  if (visit.floor != null && visit.floor!.isNotEmpty) ...[
                    _buildRowDivider(context),
                    _buildDetailRow(
                      context,
                      icon: Icons.layers_rounded,
                      label: 'Floor',
                      value: visit.floor!.startsWith('Floor')
                          ? visit.floor!
                          : 'Floor ${visit.floor}',
                    ),
                  ],
                  _buildRowDivider(context),
                  _buildDetailRow(
                    context,
                    icon: Icons.business_rounded,
                    label: 'Department',
                    value: visit.departmentName ?? 'General Campus',
                  ),
                  if (visit.hostName != null && visit.hostName!.isNotEmpty) ...[
                    _buildRowDivider(context),
                    _buildDetailRow(
                      context,
                      icon: Icons.person_outline_rounded,
                      label: 'Host Person',
                      value: visit.hostName!,
                    ),
                  ],
                  if (visit.visitorMobile != null &&
                      visit.visitorMobile!.isNotEmpty) ...[
                    _buildRowDivider(context),
                    _buildDetailRow(
                      context,
                      icon: Icons.phone_outlined,
                      label: 'Visitor Contact',
                      value: visit.visitorMobile!,
                      trailing: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            Clipboard.setData(
                              ClipboardData(text: visit.visitorMobile!),
                            );
                            HapticFeedback.lightImpact();
                            AsmitaToast.show(
                              context,
                              message:
                                  'Phone number ${visit.visitorMobile} copied!',
                              type: AsmitaToastType.info,
                            );
                          },
                          borderRadius: BorderRadius.circular(6),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            child: Icon(
                              Icons.phone_in_talk_rounded,
                              size: 16,
                              color: AsmitaPalette.successGreen,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (visit.vehicleNumber != null &&
                      visit.vehicleNumber!.isNotEmpty) ...[
                    _buildRowDivider(context),
                    _buildDetailRow(
                      context,
                      icon: Icons.directions_car_outlined,
                      label: 'Vehicle Plate',
                      customValue: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                        child: Text(
                          visit.vehicleNumber!,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ),
                  ],
                  // Date row (date separated cleanly from times)
                  if ((visit.checkInAt ?? visit.createdAt ?? visit.checkOutAt) != null) ...[
                    _buildRowDivider(context),
                    _buildDetailRow(
                      context,
                      icon: Icons.calendar_today_rounded,
                      label: 'Date',
                      value: DateFormat('dd MMM yyyy').format(
                        (visit.checkInAt ?? visit.createdAt ?? visit.checkOutAt)!.toLocal(),
                      ),
                    ),
                  ],
                  // 1. Scheduled Time (only if pre-scheduled/pre-approved and not checked in yet)
                  if (visit.checkInAt == null && visit.createdAt != null) ...[
                    _buildRowDivider(context),
                    _buildDetailRow(
                      context,
                      icon: Icons.access_time_rounded,
                      label: 'Scheduled Time',
                      value: DateFormat('hh:mm a').format(visit.createdAt!.toLocal()),
                    ),
                  ],
                  // 2. Check In Time (when visitor entered - time only)
                  if (visit.checkInAt != null) ...[
                    _buildRowDivider(context),
                    _buildDetailRow(
                      context,
                      icon: Icons.login_rounded,
                      label: 'Check In Time',
                      value: DateFormat('hh:mm a').format(visit.checkInAt!.toLocal()),
                    ),
                  ] else if (!visit.isPreApproved && visit.createdAt != null) ...[
                    _buildRowDivider(context),
                    _buildDetailRow(
                      context,
                      icon: Icons.login_rounded,
                      label: 'Check In Time',
                      value: DateFormat('hh:mm a').format(visit.createdAt!.toLocal()),
                    ),
                  ],
                  // 3. Check Out Time (when visitor exited - time only)
                  if (visit.checkOutAt != null) ...[
                    _buildRowDivider(context),
                    _buildDetailRow(
                      context,
                      icon: Icons.logout_rounded,
                      label: 'Check Out Time',
                      value: DateFormat('hh:mm a').format(visit.checkOutAt!.toLocal()),
                    ),
                  ],
                  if (visit.notes != null && visit.notes!.isNotEmpty) ...[
                    _buildRowDivider(context),
                    _buildDetailRow(
                      context,
                      icon: Icons.notes_rounded,
                      label: 'Notes / Remarks',
                      value: visit.notes!,
                    ),
                  ],
                ],
              ),
            ),

            // 3. High-Assurance Gate Pass QR Section
            if (visit.statusToken != null && visit.statusToken!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1E293B).withValues(alpha: 0.35)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).dividerColor.withValues(alpha: isDark ? 0.3 : 0.8),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 16,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'GATE PASS QR VERIFICATION',
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Show this QR code at the security checkpoint to scan and verify',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        color: isDark
                            ? AsmitaPalette.textDarkModeMuted
                            : AsmitaPalette.textLight,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AsmitaPalette.borderGrey),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Opacity(
                            opacity: isExpired ? 0.35 : 1.0,
                            child: QrImageView(
                              data: visit.statusToken!,
                              version: QrVersions.auto,
                              size: 140.0,
                              eyeStyle: const QrEyeStyle(
                                eyeShape: QrEyeShape.square,
                                color: AsmitaPalette.deepNavy,
                              ),
                              dataModuleStyle: const QrDataModuleStyle(
                                dataModuleShape: QrDataModuleShape.square,
                                color: AsmitaPalette.deepNavy,
                              ),
                            ),
                          ),
                        ),
                        if (isExpired)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AsmitaPalette.actionRed.withValues(
                                alpha: 0.9,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.history_toggle_off_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'PASS EXPIRED',
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                    color: Colors.white,
                                    letterSpacing: 0.5,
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
            ],

            const SizedBox(height: 18),

            // 4. Action Buttons (Approve/Deny, Forward, Check In, Wait, Check Out, Share)
            if (isPending && _canUserApproveVisit(context, visit)) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        context.read<IndustrialVisitBloc>().add(
                          DecideVisitEvent(visitId: visit.id, action: 'DENY'),
                        );
                      },
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text(
                        'Deny Entry',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AsmitaPalette.actionRed,
                        side: const BorderSide(
                          color: AsmitaPalette.actionRed,
                          width: 1.5,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        context.read<IndustrialVisitBloc>().add(
                          DecideVisitEvent(
                            visitId: visit.id,
                            action: 'APPROVE',
                          ),
                        );
                      },
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text(
                        'Approve Entry',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AsmitaPalette.successGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ] else if (isSecurityOrReceptionist) ...[
              // Operational CTA Row for Approved, Forwarded, Waiting, or Checked In visitors (strictly guard & receptionist)
              if (visit.status == IndustrialVisitStatus.approved ||
                  visit.status == IndustrialVisitStatus.onTheWay ||
                  visit.status == IndustrialVisitStatus.waitingToMeet ||
                  visit.isCheckedIn) ...[
                Row(
                  children: [
                    // Wait Button (available when not already waiting and not checked out)
                    if (visit.status != IndustrialVisitStatus.waitingToMeet &&
                        !visit.isCheckedIn) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            try {
                              context.read<IndustrialVisitBloc>().add(
                                DecideVisitEvent(
                                  visitId: visit.id,
                                  action: 'WAITING_TO_MEET',
                                ),
                              );
                              AsmitaToast.show(
                                context,
                                message: 'Visitor marked as Waiting.',
                                type: AsmitaToastType.info,
                              );
                            } catch (_) {}
                          },
                          icon: const Icon(
                            Icons.hourglass_top_rounded,
                            size: 16,
                            color: Color(0xFFD97706),
                          ),
                          label: const Text(
                            'Wait',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Color(0xFFD97706),
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: Color(0xFFD97706),
                              width: 1.2,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],

                    // Forward CTA (when Approved & destination floor has receptionist)
                    if (visit.status == IndustrialVisitStatus.approved &&
                        visit.hasFloorReceptionist)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            try {
                              context.read<IndustrialVisitBloc>().add(
                                SendToLobbyEvent(
                                  visitId: visit.id,
                                  floor: visit.floor,
                                ),
                              );
                              AsmitaToast.show(
                                context,
                                message:
                                    'Visitor forwarded to floor receptionist.',
                                type: AsmitaToastType.success,
                              );
                            } catch (_) {}
                          },
                          icon: const Icon(
                            Icons.forward_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          label: const Text(
                            'Forward',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0284C7),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),

                    // Check In CTA (when Approved without floor rec, or when Forwarded / Waiting)
                    if ((visit.status == IndustrialVisitStatus.approved &&
                            !visit.hasFloorReceptionist) ||
                        visit.status == IndustrialVisitStatus.onTheWay ||
                        visit.status == IndustrialVisitStatus.waitingToMeet)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            try {
                              context.read<IndustrialVisitBloc>().add(
                                CheckInPassEvent(
                                  visitId: visit.id,
                                  gateId: 1,
                                  passCode: visit.passCode,
                                ),
                              );
                              AsmitaToast.show(
                                context,
                                message: 'Visitor checked in successfully.',
                                type: AsmitaToastType.success,
                              );
                            } catch (_) {}
                          },
                          icon: const Icon(
                            Icons.how_to_reg_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          label: const Text(
                            'Check In',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AsmitaPalette.successGreen,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),

                    // Check Out CTA (when Checked In)
                    if (visit.isCheckedIn)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            try {
                              context.read<IndustrialVisitBloc>().add(
                                CheckOutPassEvent(visitId: visit.id, gateId: 1),
                              );
                              AsmitaToast.show(
                                context,
                                message: 'Visitor checked out successfully.',
                                type: AsmitaToastType.success,
                              );
                            } catch (_) {}
                          },
                          icon: const Icon(
                            Icons.logout_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          label: const Text(
                            'Check Out',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFDC2626),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],

            // Share Pass Summary
            if (visit.passCode != null) ...[
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: () async {
                  HapticFeedback.lightImpact();
                  final summary =
                      'Visitor Pass for ${visit.visitorName}\n'
                      'Pass Code: #${visit.passCode}\n'
                      'Status: ${visit.status.label}\n'
                      'Department: ${visit.departmentName ?? "General Campus"}\n'
                      'Host: ${visit.hostName ?? "General"}';
                  try {
                    final painter = QrPainter(
                      data: visit.passCode!,
                      version: QrVersions.auto,
                      gapless: true,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: Colors.black,
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: Colors.black,
                      ),
                    );
                    final picRecorder = ui.PictureRecorder();
                    final canvas = Canvas(picRecorder);
                    canvas.drawRect(
                      const Rect.fromLTWH(0, 0, 512, 512),
                      Paint()..color = Colors.white,
                    );
                    canvas.save();
                    canvas.translate(32, 32);
                    painter.paint(canvas, const Size(448, 448));
                    canvas.restore();
                    final img = await picRecorder.endRecording().toImage(512, 512);
                    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
                    if (byteData != null) {
                      final dir = await getTemporaryDirectory();
                      final file = File('${dir.path}/visitor_pass_${visit.passCode}.png');
                      await file.writeAsBytes(byteData.buffer.asUint8List());
                      await SharePlus.instance.share(
                        ShareParams(
                          files: [XFile(file.path)],
                          text: summary,
                          subject: 'Visitor Pass - ${visit.visitorName}',
                        ),
                      );
                      return;
                    }
                  } catch (_) {}
                  await SharePlus.instance.share(
                    ShareParams(
                      text: summary,
                      subject: 'Visitor Pass - ${visit.visitorName}',
                    ),
                  );
                },
                icon: const Icon(Icons.share_outlined, size: 16),
                label: const Text(
                  'Share Pass Summary',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],

            // Resend Approval for Expired Passes (Only within 30 minutes of expiry, strictly for intake security guard or receptionist)
            if (canResend && isSecurityOrReceptionist) ...[
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _resendApproval(context, visit);
                },
                icon: const Icon(Icons.send_rounded, size: 18),
                label: const Text(
                  'Resend Approval to Host',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF2563EB)
                      : AsmitaPalette.deepNavy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                ),
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  static bool _canUserApproveVisit(
    BuildContext context,
    IndustrialVisitModel visit,
  ) {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is! AuthAuthenticated) return false;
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

      // Receptionists and Guards never approve/deny host visitor passes
      if (role == 'receptionist' || role == 'guard') {
        return false;
      }

      // Host themselves, assigned user, or designated current approver (delegatee) can approve
      if (visit.hostUserId != null && visit.hostUserId == user.userId) {
        return true;
      }
      if (visit.assignedToUserId != null &&
          visit.assignedToUserId == user.userId) {
        return true;
      }
      if (visit.currentApproverUserId != null &&
          visit.currentApproverUserId == user.userId) {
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

  static void _resendApproval(BuildContext context, IndustrialVisitModel visit) {
    try {
      context.read<IndustrialVisitBloc>().add(
        DecideVisitEvent(visitId: visit.id, action: 'RESEND'),
      );
      AsmitaToast.show(
        context,
        message: 'Approval request resent to host',
        type: AsmitaToastType.success,
      );
    } catch (_) {
      AsmitaToast.show(
        context,
        message: 'Failed to resend request',
        type: AsmitaToastType.error,
      );
    }
  }

  static Widget _buildRowDivider(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 0.6,
      indent: 44,
      endIndent: 12,
      color: Theme.of(context).dividerColor.withValues(alpha: 0.5),
    );
  }

  static Widget _buildDetailRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    String? value,
    Widget? customValue,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 16,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 135),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontFamily: 'Montserrat',
                color: AsmitaPalette.textLight,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (trailing != null) ...[
                  trailing,
                  const SizedBox(width: 6),
                ],
                if (customValue != null)
                  Flexible(child: customValue)
                else if (value != null)
                  Flexible(
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Factory constructor to render directly from a Visitor History map [item]
  factory AsmitaVisitorCard.fromMap({
    Key? key,
    required Map<String, dynamic> item,
    VoidCallback? onTap,
    Widget? bottomActions,
    Widget? trailing,
  }) {
    final passCode = item['passCode']?.toString();
    final qrCode = item['qrCode']?.toString();
    final bool hasQr = qrCode != null && qrCode.isNotEmpty;

    // Time & Date format
    String entryTime = item['entryTime'] as String? ?? '';
    String date = item['date'] as String? ?? '';
    if (entryTime == '--:--' || entryTime == '--') entryTime = '';

    if (entryTime.isEmpty || date.isEmpty || date == 'Today') {
      final rawDt = item['check_in_at'] ??
          item['checkin_at'] ??
          item['checked_in_at'] ??
          item['created_at'] ??
          item['valid_from'] ??
          item['date'];
      if (rawDt != null) {
        final parsed = DateTime.tryParse(rawDt.toString())?.toLocal();
        if (parsed != null) {
          final now = DateTime.now();
          final isToday = parsed.year == now.year &&
              parsed.month == now.month &&
              parsed.day == now.day;
          if (entryTime.isEmpty) {
            entryTime = DateFormat('hh:mm a').format(parsed);
          }
          if (date.isEmpty || date == 'Today') {
            date = isToday ? 'Today' : DateFormat('dd MMM yyyy').format(parsed);
          }
        }
      }
    }

    final timeAndDate = entryTime.isNotEmpty && date.isNotEmpty
        ? '$entryTime • $date'
        : (entryTime.isNotEmpty ? entryTime : (date.isNotEmpty ? date : 'Scheduled Visit'));

    // Slot vs Vehicle vs Gate
    final bool isFrequent = item['inviteSubType'] == 'FREQUENT' &&
        item['startTime'] != null &&
        item['endTime'] != null;
    final bool hasVehicle = item['vehicleNumber'] != null &&
        item['vehicleNumber'].toString().trim().isNotEmpty;

    final String metaLabel = isFrequent
        ? 'SLOT'
        : (hasVehicle ? 'VEHICLE' : 'ACCESS GATE');

    final String metaValue = isFrequent
        ? '${_formatSlotTime(item['startTime'])} - ${_formatSlotTime(item['endTime'])}'
        : (hasVehicle
            ? item['vehicleNumber'].toString()
            : (item['gate'] as String? ?? 'Main Gate'));

    final IconData metaIcon = isFrequent
        ? Icons.timelapse_rounded
        : (hasVehicle
            ? Icons.directions_car_filled_rounded
            : Icons.meeting_room_rounded);

    final rawTitle = item['titleText'] as String? ?? item['name'] as String? ?? 'Visitor';
    final rawSubtitle = item['subtitleText'] as String?;
    final bool isVip = item['is_vip'] == true ||
        item['isVip'] == true ||
        rawTitle.contains(RegExp(r'[\(\[]VIP[\)\]]', caseSensitive: false)) ||
        (rawSubtitle?.contains(RegExp(r'[\(\[]VIP[\)\]]', caseSensitive: false)) ?? false);
    final cleanTitle = rawTitle.replaceAll(RegExp(r'\s*[\(\[]VIP[\)\]]', caseSensitive: false), '').trim();
    final cleanSubtitle = rawSubtitle?.replaceAll(RegExp(r'\s*[\(\[]VIP[\)\]]', caseSensitive: false), '').trim();

    return AsmitaVisitorCard(
      key: key,
      title: cleanTitle.isNotEmpty ? cleanTitle : 'Visitor',
      subtitle: cleanSubtitle,
      category: item['category']?.toString(),
      company: item['company']?.toString(),
      icon: item['icon'] as IconData?,
      isPreApproved: item['isPreApproved'] == true,
      isVip: isVip,
      isOutsideSchedule: item['isOutsideSchedule'] == true,
      timeAndDate: timeAndDate,
      metaLabel: metaLabel,
      metaValue: metaValue,
      metaIcon: metaIcon,
      passCode: passCode,
      hasQrCode: hasQr,
      photoUrl: item['photoUrl'] as String? ?? item['photo_url'] as String? ?? item['visitor_photo_url'] as String?,
      statusLabel: item['status'] as String?,
      onTap: onTap,
      bottomActions: bottomActions,
      trailing: trailing,
    );
  }

  static String _formatSlotTime(dynamic rawTime) {
    if (rawTime == null) return '--';
    String timeStr = rawTime.toString();
    try {
      if (timeStr.contains('T')) {
        timeStr = timeStr.split('T')[1];
      }
      final parts = timeStr.split(':');
      if (parts.length >= 2) {
        int hour = int.tryParse(parts[0]) ?? 0;
        int minute = int.tryParse(parts[1]) ?? 0;
        final time = TimeOfDay(hour: hour, minute: minute);
        final now = DateTime.now();
        return DateFormat.jm().format(
          DateTime(now.year, now.month, now.day, time.hour, time.minute),
        );
      }
    } catch (_) {}
    return timeStr;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasPass = passCode != null && passCode!.trim().isNotEmpty;
    final List<Color> gradientColors = avatarGradient ?? _determineAvatarGradient();

    final statusConfig = _resolveStatusConfig(
      rawStatus: statusLabel,
      isDark: isDark,
      overrideFill: statusFillColor,
      overrideText: statusTextColor,
      overrideIcon: statusIcon,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isOutsideSchedule
              ? AsmitaPalette.actionRed.withValues(alpha: 0.5)
              : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          width: isOutsideSchedule ? 1.5 : 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: isOutsideSchedule
                ? AsmitaPalette.actionRed.withValues(alpha: isDark ? 0.15 : 0.08)
                : (isDark ? Colors.black.withValues(alpha: 0.35) : const Color(0x0A0F172A)),
            blurRadius: 18,
            offset: const Offset(0, 6),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: isDark ? Colors.transparent : const Color(0x050F172A),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Top Row: Avatar + Title & Subtitle + Status / Action
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Squircle Avatar
                    _buildAvatar(context, isDark, gradientColors),
                    const SizedBox(width: 14),

                    // Title & Subtitle
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                              letterSpacing: -0.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                              if (isVip || isPreApproved) ...[
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    if (isVip) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? const Color(0xFF78350F).withValues(alpha: 0.35)
                                              : const Color(0xFFFEF3C7),
                                          borderRadius: BorderRadius.circular(5),
                                          border: Border.all(
                                            color: isDark
                                                ? const Color(0xFFB45309).withValues(alpha: 0.6)
                                                : const Color(0xFFFDE68A),
                                            width: 0.8,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.workspace_premium_rounded, size: 10, color: Color(0xFFD97706)),
                                            const SizedBox(width: 3),
                                            Text(
                                              'VIP PASS',
                                              style: TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontSize: 9,
                                                fontWeight: FontWeight.w800,
                                                color: isDark
                                                    ? const Color(0xFFFDE68A)
                                                    : const Color(0xFFB45309),
                                                letterSpacing: 0.4,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                    ] else if (isPreApproved) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? const Color(0xFF064E3B).withValues(alpha: 0.35)
                                              : const Color(0xFFECFDF5),
                                          borderRadius: BorderRadius.circular(5),
                                          border: Border.all(
                                            color: isDark
                                                ? const Color(0xFF059669).withValues(alpha: 0.6)
                                                : const Color(0xFFA7F3D0),
                                            width: 0.8,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.verified_outlined, size: 10, color: Color(0xFF059669)),
                                            const SizedBox(width: 3),
                                            Text(
                                              'PRE-APPROVED',
                                              style: TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontSize: 9,
                                                fontWeight: FontWeight.w800,
                                                color: isDark
                                                    ? const Color(0xFFA7F3D0)
                                                    : const Color(0xFF047857),
                                                letterSpacing: 0.4,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                  ],
                                ),
                              ],
                              if (showSubtitle && subtitle != null && subtitle!.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  subtitle!,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: isDark
                                        ? AsmitaPalette.textDarkModeMuted
                                        : const Color(0xFF64748B),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                          if (isOutsideSchedule) ...[
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF450A0A)
                                    : const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: isDark
                                      ? const Color(0xFF7F1D1D)
                                      : const Color(0xFFFECACA),
                                ),
                              ),
                              child: const Text(
                                '⚠️ Outside Schedule',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 10,
                                  color: Color(0xFFDC2626),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(width: 10),

                    // Right Affordance: Status pill, QR button, trailing widget, or chevron
                    _buildRightAffordance(context, isDark),
                  ],
                ),

                // 2. Inset Executive Meta Matrix (2 Rows)
                Container(
                  margin: const EdgeInsets.only(top: 13),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0F172A).withValues(alpha: 0.65)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF334155).withValues(alpha: 0.6)
                          : const Color(0xFFE2E8F0),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Row 1: Time & Date (Left) | Vehicle / Department / Gate (Right)
                      Row(
                        children: [
                          // Cell 1: Time & Date
                          Expanded(
                            child: Row(
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 14,
                                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'TIME & DATE',
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                      Text(
                                        (timeAndDate != null && timeAndDate!.isNotEmpty) ? timeAndDate! : 'Pending Arrival',
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Vertical Divider
                          Container(
                            width: 1,
                            height: 24,
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                          ),

                          // Cell 2: Meta Location / Vehicle / Gate
                          Expanded(
                            child: Row(
                              children: [
                                Icon(
                                  metaIcon ?? Icons.meeting_room_rounded,
                                  size: 14,
                                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        metaLabel ?? 'ACCESS GATE',
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                      Text(
                                        (metaValue != null && metaValue!.isNotEmpty) ? metaValue! : 'Main Gate',
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // Horizontal Hairline Divider between Row 1 and Row 2
                      Container(
                        height: 1,
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        color: isDark
                            ? const Color(0xFF334155).withValues(alpha: 0.5)
                            : const Color(0xFFE2E8F0),
                      ),

                      // Row 2: Security Pass Code Key (Left) | Status Cell (Right)
                      Row(
                        children: [
                          // Cell 3: Security Pass Code Key
                          Expanded(
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: hasPass
                                    ? () {
                                        Clipboard.setData(ClipboardData(text: passCode!));
                                        HapticFeedback.selectionClick();
                                        AsmitaToast.show(
                                          context,
                                          message: 'Pass code #$passCode copied to clipboard',
                                          type: AsmitaToastType.success,
                                        );
                                      }
                                    : null,
                                borderRadius: BorderRadius.circular(6),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.vpn_key_rounded,
                                      size: 14,
                                      color: isDark ? const Color(0xFF93C5FD) : AsmitaPalette.deepNavy,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'SECURITY KEY',
                                            style: TextStyle(
                                              fontFamily: 'Montserrat',
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w700,
                                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (hasPass) ...[
                                                Text(
                                                  '#',
                                                  style: TextStyle(
                                                    fontFamily: 'Montserrat',
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: 0.4,
                                                    color: isDark ? const Color(0xFF93C5FD) : AsmitaPalette.deepNavy,
                                                  ),
                                                ),
                                                Flexible(
                                                  child: Text(
                                                    passCode!,
                                                    style: TextStyle(
                                                      fontFamily: 'Montserrat',
                                                      fontSize: 11.5,
                                                      fontWeight: FontWeight.w800,
                                                      letterSpacing: 0.4,
                                                      color: isDark ? const Color(0xFF93C5FD) : AsmitaPalette.deepNavy,
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Icon(
                                                  Icons.copy_rounded,
                                                  size: 10,
                                                  color: isDark
                                                      ? const Color(0xFF93C5FD).withValues(alpha: 0.7)
                                                      : AsmitaPalette.deepNavy.withValues(alpha: 0.6),
                                                ),
                                              ] else ...[
                                                Text(
                                                  'PASS PENDING',
                                                  style: TextStyle(
                                                    fontFamily: 'Montserrat',
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // Vertical Divider
                          Container(
                            width: 1,
                            height: 24,
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                          ),

                          // Cell 4: Status Cell (Dynamic Icon, BG color, Text color)
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'STATUS',
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: statusConfig.bgColor,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: statusConfig.borderColor,
                                            width: 0.8,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              statusConfig.icon,
                                              size: 11,
                                              color: statusConfig.textColor,
                                            ),
                                            const SizedBox(width: 4.5),
                                            Flexible(
                                              child: Text(
                                                statusConfig.label,
                                                style: TextStyle(
                                                  fontFamily: 'Montserrat',
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: statusConfig.textColor,
                                                  letterSpacing: 0.2,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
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

                // 3. Unified Executive Action Bar (Single Sleek Row)
                if (onApprove != null || onDeny != null || onAcknowledge != null) ...[
                  const SizedBox(height: 12),
                  _buildActionBar(context, isDark),
                ],

                // 4. Custom Bottom Actions slot
                if (bottomActions != null) ...[
                  const SizedBox(height: 12),
                  bottomActions!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(BuildContext context, bool isDark, List<Color> gradientColors) {
    Widget avatarContent;

    final trimmedPhoto = photoUrl?.trim();
    if (trimmedPhoto != null && trimmedPhoto.isNotEmpty) {
      if (trimmedPhoto.startsWith('data:image')) {
        try {
          final commaIndex = trimmedPhoto.indexOf(',');
          final base64Str = commaIndex != -1 ? trimmedPhoto.substring(commaIndex + 1) : trimmedPhoto;
          final bytes = base64Decode(base64Str);
          avatarContent = ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              width: 48,
              height: 48,
              errorBuilder: (_, _, _) => _buildAvatarFallback(),
            ),
          );
        } catch (_) {
          avatarContent = _buildAvatarFallback();
        }
      } else if (!trimmedPhoto.startsWith('http://') &&
          !trimmedPhoto.startsWith('https://') &&
          !trimmedPhoto.startsWith('/') &&
          trimmedPhoto.length > 200) {
        try {
          final bytes = base64Decode(trimmedPhoto);
          avatarContent = ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              width: 48,
              height: 48,
              errorBuilder: (_, _, _) => _buildAvatarFallback(),
            ),
          );
        } catch (_) {
          avatarContent = _buildAvatarFallback();
        }
      } else {
        String fullUrl = trimmedPhoto;
        if (trimmedPhoto.startsWith('/')) {
          fullUrl = '${EnvConfig.baseUrl}$trimmedPhoto';
        }
        avatarContent = ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: CachedNetworkImage(
            imageUrl: fullUrl,
            fit: BoxFit.cover,
            width: 48,
            height: 48,
            placeholder: (context, url) => Container(
              width: 48,
              height: 48,
              color: Colors.white.withValues(alpha: 0.1),
            ),
            errorWidget: (context, url, error) => _buildAvatarFallback(),
          ),
        );
      }
    } else {
      avatarContent = _buildAvatarFallback();
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradientColors,
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: gradientColors.last.withValues(alpha: isDark ? 0.35 : 0.25),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
              width: 1.2,
            ),
          ),
          child: Center(child: avatarContent),
        ),
        if (isPreApproved)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).colorScheme.surface,
                  width: 1.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: const Icon(
                Icons.star_rounded,
                size: 11,
                color: Colors.white,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAvatarFallback() {
    if (icon != null) {
      return Icon(icon, color: Colors.white, size: 22);
    }
    final initial = title.trim().isNotEmpty ? title.trim()[0].toUpperCase() : 'V';
    return Text(
      initial,
      style: const TextStyle(
        fontFamily: 'Montserrat',
        fontWeight: FontWeight.bold,
        fontSize: 20,
        color: Colors.white,
      ),
    );
  }

  Widget _buildRightAffordance(BuildContext context, bool isDark) {
    if (trailing != null) return trailing!;

    bool canResendRole = false;
    try {
      final authState = context.read<AuthBloc?>()?.state;
      if (authState is AuthAuthenticated) {
        final rawRole = authState.sessionRole.isNotEmpty == true
            ? authState.sessionRole
            : (authState.user.systemRole?.isNotEmpty == true
                ? authState.user.systemRole
                : authState.user.primaryRole);
        canResendRole = PropertyRoleResolver.canResendToHost(authState.user, role: rawRole);
      }
    } catch (_) {}

    final allowResend = onResend != null && canResendRole;

    if (hasQrCode || allowResend) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (allowResend) ...[
            Semantics(
              label: 'Resend approval request',
              button: true,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const ValueKey('visit_card_resend_action'),
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    onResend!();
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AsmitaPalette.deepNavyDark
                          : AsmitaPalette.deepNavy,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (isDark
                                  ? AsmitaPalette.deepNavyDark
                                  : AsmitaPalette.deepNavy)
                              .withValues(alpha: isDark ? 0.35 : 0.2),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.send_rounded,
                      size: 15,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (onAcknowledge != null) ...[
            Semantics(
              label: isAcknowledged ? 'Acknowledged' : 'Acknowledge visitor status',
              button: true,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onAcknowledge!();
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: isAcknowledged
                          ? (isDark ? const Color(0xFF064E3B).withValues(alpha: 0.4) : const Color(0xFFECFDF5))
                          : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isAcknowledged
                            ? (isDark ? const Color(0xFF059669) : const Color(0xFFA7F3D0))
                            : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                        width: 1,
                      ),
                    ),
                    child: Icon(
                      isAcknowledged ? Icons.thumb_up_rounded : Icons.thumb_up_alt_outlined,
                      size: 15,
                      color: isAcknowledged
                          ? (isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
                          : (isDark ? const Color(0xFF93C5FD) : AsmitaPalette.deepNavy),
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (hasQrCode)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.qr_code_2_rounded,
                    size: 16,
                    color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E3A8A),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'QR',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E3A8A),
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    }

    if (isPreApproved) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF78350F).withValues(alpha: 0.35)
              : const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDark
                ? const Color(0xFFB45309).withValues(alpha: 0.5)
                : const Color(0xFFFDE68A),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.verified_rounded, size: 12, color: Color(0xFFD97706)),
            const SizedBox(width: 3.5),
            Text(
              'VIP',
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: isDark ? const Color(0xFFFDE68A) : const Color(0xFFB45309),
              ),
            ),
          ],
        ),
      );
    }

    if (onTap != null) {
      return Icon(
        Icons.arrow_forward_ios_rounded,
        size: 13,
        color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildActionBar(BuildContext context, bool isDark) {
    final hasDeny = onDeny != null;
    final hasAck = onAcknowledge != null;
    final hasApprove = onApprove != null;

    final actionCount = (hasDeny ? 1 : 0) + (hasAck ? 1 : 0) + (hasApprove ? 1 : 0);
    if (actionCount == 0) return const SizedBox.shrink();

    return Row(
      children: [
        // 1. Destructive Deny Action
        if (hasDeny) ...[
          Expanded(
            flex: 1,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('visit_card_destructive_action'),
                onTap: () {
                  HapticFeedback.lightImpact();
                  onDeny!();
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(horizontal: actionCount == 3 ? 6 : 8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF4C0519).withValues(alpha: 0.35)
                        : const Color(0xFFFFF1F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFFE2E8F0).withValues(alpha: 0.3)
                          : const Color(0xFFFECDD3),
                      width: 1.0,
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.close_rounded,
                          size: 15,
                          color: AsmitaPalette.actionRed,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          denyLabel ?? (actionCount == 3 ? 'Deny' : 'Deny Entry'),
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AsmitaPalette.actionRed,
                            letterSpacing: 0.2,
                          ),
                          maxLines: 1,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],

        // Spacing
        if (hasDeny && (hasAck || hasApprove)) SizedBox(width: actionCount == 3 ? 6 : 8),

        // 2. Secondary Acknowledge Action
        if (hasAck) ...[
          Expanded(
            flex: 1,
            child: isAcknowledged
                ? Container(
                    height: 40,
                    alignment: Alignment.center,
                    padding: EdgeInsets.symmetric(horizontal: actionCount == 3 ? 6 : 8),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF064E3B).withValues(alpha: 0.35)
                          : const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF059669).withValues(alpha: 0.4)
                            : const Color(0xFFA7F3D0),
                        width: 1.0,
                      ),
                    ),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 14,
                            color: Color(0xFF047857),
                          ),
                          SizedBox(width: 4),
                          Text(
                            "Ack'd",
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF047857),
                              letterSpacing: 0.2,
                            ),
                            maxLines: 1,
                          ),
                        ],
                      ),
                    ),
                  )
                : Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const ValueKey('visit_card_secondary_action'),
                      onTap: () {
                        HapticFeedback.lightImpact();
                        onAcknowledge!();
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 40,
                        alignment: Alignment.center,
                        padding: EdgeInsets.symmetric(horizontal: actionCount == 3 ? 6 : 8),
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
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.touch_app_outlined,
                                size: 15,
                                color: isDark
                                    ? const Color(0xFF93C5FD)
                                    : AsmitaPalette.deepNavy,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                actionCount == 3 ? 'Ack' : 'Acknowledge Visit',
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? const Color(0xFF93C5FD)
                                      : AsmitaPalette.deepNavy,
                                  letterSpacing: 0.2,
                                ),
                                maxLines: 1,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ],

        // Spacing
        if (hasAck && hasApprove) SizedBox(width: actionCount == 3 ? 6 : 8),

        // 3. Primary Approve Action (Hero Luxury Navy Gradient)
        if (hasApprove) ...[
          Expanded(
            flex: 1,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('visit_card_primary_action'),
                onTap: () {
                  HapticFeedback.mediumImpact();
                  onApprove!();
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(horizontal: actionCount == 3 ? 6 : 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? const [Color(0xFF4F6EF7), Color(0xFF3B5BDB)]
                          : const [Color(0xFF27347B), Color(0xFF1A2352)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: isDark
                            ? const Color(0xFF4F6EF7).withValues(alpha: 0.35)
                            : const Color(0xFF27347B).withValues(alpha: 0.28),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          approveLabel ?? (actionCount == 3 ? 'Approve' : 'Approve Entry'),
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.2,
                          ),
                          maxLines: 1,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  static String _formatStatusLabel(String? status) {
    if (status == null || status.trim().isEmpty) return 'Active';
    final clean = status.trim().replaceAll('_', ' ').toUpperCase();
    if (clean.contains('CHECKED OUT') || clean.contains('EXIT') || clean.contains('OUT')) {
      return 'Checked Out';
    }
    if (clean.contains('CHECKED IN') || clean.contains('ENTER') || clean.contains('INSIDE')) {
      return 'Checked In';
    }
    if (clean.contains('AWAIT') || clean.contains('WAIT')) {
      return 'Awaiting Host';
    }
    if (clean.contains('PRE')) {
      return 'Pre-Approved';
    }
    if (clean.contains('APPROV') || clean.contains('ALLOW')) {
      return 'Approved';
    }
    if (clean.contains('REJECT') || clean.contains('DENI')) {
      return 'Rejected';
    }
    if (clean.contains('REVOK')) {
      return 'Revoked';
    }
    if (clean.contains('EXPIR') || clean.contains('OVERSTAY')) {
      return 'Expired';
    }
    if (clean.contains('CANCEL')) {
      return 'Cancelled';
    }
    if (clean.contains('COLLECT')) {
      return 'Collected';
    }
    if (clean.contains('MEET')) {
      return 'In Meeting';
    }
    if (clean.contains('ASSIGN')) {
      return 'Assigned';
    }
    if (clean.contains('COMPLET') || clean.contains('USED')) {
      return 'Completed';
    }
    if (clean.contains('PENDING') || clean.contains('SUBMIT')) {
      return 'Pending';
    }
    return status.trim().replaceAll('_', ' ').split(' ').map((w) {
      if (w.isEmpty) return '';
      return '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}';
    }).join(' ');
  }

  _StatusThemeConfig _resolveStatusConfig({
    required String? rawStatus,
    required bool isDark,
    Color? overrideFill,
    Color? overrideText,
    IconData? overrideIcon,
  }) {
    final clean = (rawStatus ?? 'PENDING').trim().toUpperCase();

    // 1. Pending / Awaiting Host / Escalated / Submitted
    if (clean.contains('PENDING') ||
        clean.contains('AWAIT') ||
        clean.contains('WAIT') ||
        clean.contains('SUBMIT')) {
      return _StatusThemeConfig(
        label: _formatStatusLabel(rawStatus ?? 'Awaiting Host'),
        icon: Icons.hourglass_top_rounded,
        bgColor: isDark
            ? const Color(0xFF451A03).withValues(alpha: 0.5)
            : const Color(0xFFFEF3C7),
        borderColor: isDark
            ? const Color(0xFFD97706).withValues(alpha: 0.4)
            : const Color(0xFFFDE68A),
        textColor: isDark ? const Color(0xFFFDE047) : const Color(0xFFB45309),
      );
    }

    // 2. Approved / Pre-Approved / Allow In
    if (clean.contains('APPROV') ||
        clean.contains('ALLOW') ||
        clean.contains('PRE_')) {
      return _StatusThemeConfig(
        label: clean.contains('PRE') ? 'Pre-Approved' : 'Approved',
        icon: Icons.check_circle_rounded,
        bgColor: isDark
            ? const Color(0xFF064E3B).withValues(alpha: 0.5)
            : const Color(0xFFECFDF5),
        borderColor: isDark
            ? const Color(0xFF059669).withValues(alpha: 0.4)
            : const Color(0xFFA7F3D0),
        textColor: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
      );
    }

    // 3. Checked In / Active on Premises / Inside
    if (clean.contains('CHECKED_IN') ||
        clean.contains('CHECKED IN') ||
        clean.contains('INSIDE')) {
      return _StatusThemeConfig(
        label: 'Checked In',
        icon: Icons.sensor_door_rounded,
        bgColor: isDark
            ? const Color(0xFF134E4A).withValues(alpha: 0.5)
            : const Color(0xFFF0FDFA),
        borderColor: isDark
            ? const Color(0xFF0D9488).withValues(alpha: 0.4)
            : const Color(0xFF99F6E4),
        textColor: isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E),
      );
    }

    // 4. Checked Out / Completed / Exited
    if (clean.contains('OUT') ||
        clean.contains('EXIT') ||
        clean.contains('COMPLET')) {
      return _StatusThemeConfig(
        label: 'Checked Out',
        icon: Icons.logout_rounded,
        bgColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderColor: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
        textColor: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
      );
    }

    // 5. Denied / Rejected / Revoked / Blocked
    if (clean.contains('REJECT') ||
        clean.contains('DENI') ||
        clean.contains('REVOK') ||
        clean.contains('BLOCK')) {
      return _StatusThemeConfig(
        label: clean.contains('REVOK') ? 'Revoked' : 'Rejected',
        icon: Icons.cancel_rounded,
        bgColor: isDark
            ? const Color(0xFF4C0519).withValues(alpha: 0.5)
            : const Color(0xFFFFF1F2),
        borderColor: isDark
            ? const Color(0xFFE11D48).withValues(alpha: 0.3)
            : const Color(0xFFFECDD3),
        textColor: isDark ? const Color(0xFFFDA4AF) : const Color(0xFFBE123C),
      );
    }

    // 6. Expired / Overstay
    if (clean.contains('EXPIR') || clean.contains('OVERSTAY')) {
      return _StatusThemeConfig(
        label: 'Expired',
        icon: Icons.timer_off_rounded,
        bgColor: isDark ? const Color(0xFF1F2937) : const Color(0xFFF3F4F6),
        borderColor: isDark ? const Color(0xFF374151) : const Color(0xFFE5E7EB),
        textColor: isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280),
      );
    }

    // 7. Assigned / Host Acknowledged
    if (clean.contains('ASSIGN') || clean.contains('HOST_ACK')) {
      return _StatusThemeConfig(
        label: 'Assigned',
        icon: Icons.person_add_alt_1_rounded,
        bgColor: isDark
            ? const Color(0xFF2E1065).withValues(alpha: 0.5)
            : const Color(0xFFEDE9FE),
        borderColor: isDark
            ? const Color(0xFF7C3AED).withValues(alpha: 0.4)
            : const Color(0xFFDDD6FE),
        textColor: isDark ? const Color(0xFFC4B5FD) : const Color(0xFF5B21B6),
      );
    }

    // Explicit override fallback
    if (overrideFill != null && overrideText != null) {
      return _StatusThemeConfig(
        label: _formatStatusLabel(rawStatus ?? 'Active'),
        icon: overrideIcon ?? Icons.info_outline_rounded,
        bgColor: overrideFill,
        borderColor: overrideText.withValues(alpha: 0.25),
        textColor: overrideText,
      );
    }

    // Default neutral fallback
    return _StatusThemeConfig(
      label: _formatStatusLabel(rawStatus ?? 'Active'),
      icon: overrideIcon ?? Icons.info_outline_rounded,
      bgColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
      borderColor: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
      textColor: isDark ? Colors.white70 : AsmitaPalette.textDark,
    );
  }

  List<Color> _determineAvatarGradient() {
    final cat = (category ?? '').toLowerCase();
    final comp = (company ?? '').toLowerCase();

    if (cat == 'delivery') {
      return const [Color(0xFFD97706), Color(0xFFF59E0B)];
    } else if (comp.contains('uber') || cat.contains('cab')) {
      return const [Color(0xFF334155), Color(0xFF1E293B)];
    } else if (isPreApproved) {
      return const [Color(0xFF1E293B), Color(0xFF27347B)];
    } else {
      return const [Color(0xFF1E3A8A), Color(0xFF2563EB)];
    }
  }
}

class _StatusThemeConfig {
  final String label;
  final IconData icon;
  final Color bgColor;
  final Color borderColor;
  final Color textColor;

  const _StatusThemeConfig({
    required this.label,
    required this.icon,
    required this.bgColor,
    required this.borderColor,
    required this.textColor,
  });
}
