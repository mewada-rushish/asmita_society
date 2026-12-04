import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart' as url_launcher;

import '../constants/design_system.dart';
import '../../features/auth/bloc/auth_bloc.dart';
import '../../features/auth/bloc/auth_state.dart';
import '../../features/visitor_management/data/models/industrial_visit_model.dart';
import 'asmita_coach_mark.dart';
import 'asmita_toast.dart';

class VisitorPassDetailsBody extends StatelessWidget {
  final IndustrialVisitModel visit;

  const VisitorPassDetailsBody({super.key, required this.visit});

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'V';
    if (parts.length == 1) {
      final w = parts.first;
      return w.length >= 2 ? w.substring(0, 2).toUpperCase() : w.toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  bool get _isExpired {
    final s = visit.status.apiValue;
    return s == 'EXPIRED' || s == 'CANCELLED' || s == 'REJECTED';
  }

  Color _statusDotColor() {
    final s = visit.status.apiValue;
    if (s == 'CHECKED_IN' || s == 'APPROVED' || s == 'ARRIVED' || s == 'MEETING_IN_PROGRESS') {
      return const Color(0xFF10B981);
    }
    if (s == 'SUBMITTED' || s == 'AWAITING_HOST' || s == 'ASSIGNED' || s == 'WAITING_TO_MEET' || s == 'ON_THE_WAY') {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFFEF4444);
  }

  String _statusLabel() {
    final s = visit.status.apiValue;
    switch (s) {
      case 'EXPIRED':
        return 'Expired';
      case 'APPROVED':
        return 'Active';
      case 'CHECKED_IN':
        return 'Checked In';
      case 'CHECKED_OUT':
      case 'COMPLETED':
        return 'Checked Out';
      case 'SUBMITTED':
      case 'AWAITING_HOST':
        return 'Pending';
      case 'REJECTED':
        return 'Rejected';
      default:
        return visit.status.label;
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '—';
    return DateFormat('dd MMM yyyy').format(dt.toLocal());
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '—';
    return DateFormat('hh:mm a').format(dt.toLocal());
  }

  void _showPhotoLightbox(
    BuildContext context, {
    required String imageUrl,
    required String visitorName,
  }) {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Visitor Photo',
      barrierColor: Colors.black.withValues(alpha: 0.85),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (ctx, _, _) {
        return SafeArea(
          child: Material(
            color: Colors.transparent,
            child: Stack(
              children: [
                GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(),
                  behavior: HitTestBehavior.opaque,
                  child: const SizedBox.expand(),
                ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 64),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                            width: 1.2,
                          ),
                        ),
                        child: InteractiveViewer(
                          minScale: 1.0,
                          maxScale: 4.0,
                          child: CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.contain,
                            placeholder: (_, _) => const SizedBox(
                              width: 240,
                              height: 240,
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.2,
                                ),
                              ),
                            ),
                            errorWidget: (_, _, _) => const SizedBox(
                              width: 240,
                              height: 200,
                              child: Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.white54,
                                  size: 40,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 20,
                  right: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          visitorName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: () => Navigator.of(ctx).pop(),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _canSharePass(BuildContext context) {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is! AuthAuthenticated) return false;
      return visit.hostUserId != null &&
          visit.hostUserId.toString() == authState.user.userId.toString();
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final passCode = visit.passCode?.isNotEmpty == true ? visit.passCode! : '#${visit.id}';
    final qrPayload = passCode;
    final destinationTitle = (visit.deliveryCompany?.isNotEmpty == true)
        ? visit.deliveryCompany!
        : 'AsmitA House';
    final destinationSub = [
      if (visit.floor?.isNotEmpty == true) visit.floor!,
      if (visit.departmentName?.isNotEmpty == true) visit.departmentName!,
    ].join(' • ');

    final activityDate = _formatDate(
      visit.createdAt ?? visit.createdAt ?? visit.checkInAt,
    );

    return _PassSheetTourHost(
      builder: (context, ticketKey, infoKey, activityKey, shareKey) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                physics: const ClampingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Dark Navy Boarding Pass Card
                    RepaintBoundary(
                      key: ticketKey,
                      child: _buildBoardingPassCard(
                        context,
                        passCode: passCode,
                        qrPayload: qrPayload,
                        destinationTitle: destinationTitle,
                        destinationSub: destinationSub,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 2. PASS INFORMATION Card
                    KeyedSubtree(
                      key: infoKey,
                      child: _buildInfoCard(context, isDark, passCode),
                    ),
                    const SizedBox(height: 16),

                    // 3. ACTIVITY & TIMESTAMPS Card
                    KeyedSubtree(
                      key: activityKey,
                      child: _buildActivityCard(context, isDark, activityDate),
                    ),
                  ],
                ),
              ),
            ),

            // 4. Pinned Bottom CTA (only for the pass creator/host)
            if (_canSharePass(context))
              Container(
                key: shareKey,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            border: Border(
              top: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.06),
              ),
            ),
          ),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: () async {
                final mapQuery = Uri.encodeComponent(
                  destinationSub.isNotEmpty
                      ? '$destinationTitle, $destinationSub'
                      : destinationTitle,
                );
                final mapUrl =
                    'https://www.google.com/maps/search/?api=1&query=$mapQuery';
                final summary = StringBuffer()
                  ..writeln('Visitor Pass: ${visit.cleanVisitorName}')
                  ..writeln('Pass Code: $passCode')
                  ..writeln('Status: ${_statusLabel()}')
                  ..writeln('Purpose: ${visit.purpose ?? 'Visit'}');
                if (visit.departmentName?.isNotEmpty == true) {
                  summary.writeln('Department: ${visit.departmentName}');
                }
                summary
                  ..writeln('Address: $destinationTitle${destinationSub.isNotEmpty ? ' ($destinationSub)' : ''}')
                  ..writeln('Map: $mapUrl');

                try {
                  final boundary = ticketKey.currentContext
                      ?.findRenderObject() as RenderRepaintBoundary?;
                  if (boundary != null) {
                    final image = await boundary.toImage(pixelRatio: 3.0);
                    final byteData =
                        await image.toByteData(format: ui.ImageByteFormat.png);
                    if (byteData != null) {
                      final tempDir = await getTemporaryDirectory();
                      final file = File(
                        '${tempDir.path}/visitor_pass_${visit.id}.png',
                      );
                      await file.writeAsBytes(byteData.buffer.asUint8List());
                      await Share.shareXFiles(
                        [XFile(file.path)],
                        text: summary.toString().trim(),
                      );
                      return;
                    }
                  }
                } catch (_) {}
                await Share.share(summary.toString().trim());
              },
              icon: const Icon(Icons.share_outlined, size: 18),
              label: const Text(
                'Share Pass Summary',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AsmitaPalette.deepNavy,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ),
      ],
    );
      },
    );
  }

  Widget _buildBoardingPassCard(
    BuildContext context, {
    required String passCode,
    required String qrPayload,
    required String destinationTitle,
    required String destinationSub,
  }) {
    return ClipPath(
      clipper: const _TicketCardClipper(
        borderRadius: 18,
        notchRadius: 9,
        bottomSectionHeight: 82,
      ),
      child: Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A2559), Color(0xFF16204E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF16204E).withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top Row: Avatar + VISITOR / Name + Status Pill
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            child: Row(
              children: [
                GestureDetector(
                  onTap: (visit.visitorPhotoUrl != null &&
                          visit.visitorPhotoUrl!.trim().isNotEmpty)
                      ? () => _showPhotoLightbox(
                            context,
                            imageUrl: visit.visitorPhotoUrl!,
                            visitorName: visit.cleanVisitorName,
                          )
                      : null,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11),
                      color: Colors.white.withValues(alpha: 0.12),
                      border: Border.all(
                        color: Colors.white,
                        width: 1.0,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: (visit.visitorPhotoUrl != null &&
                              visit.visitorPhotoUrl!.trim().isNotEmpty)
                          ? CachedNetworkImage(
                              imageUrl: visit.visitorPhotoUrl!,
                              width: 43,
                              height: 43,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => Center(
                                child: Text(
                                  _initials(visit.cleanVisitorName),
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            )
                          : Center(
                              child: Text(
                                _initials(visit.cleanVisitorName),
                                style: const TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'VISITOR',
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.8,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        visit.cleanVisitorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: _statusDotColor(),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _statusLabel(),
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Center QR Code
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 132,
                  height: 132,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Opacity(
                    opacity: _isExpired ? 0.35 : 1.0,
                    child: QrImageView(
                      data: qrPayload,
                      version: QrVersions.auto,
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: Color(0xFF1A2559),
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: Color(0xFF1A2559),
                      ),
                    ),
                  ),
                ),
                if (_isExpired)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDC2626),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'PASS EXPIRED',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Dashed Divider
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final dashCount = (constraints.maxWidth / 12).floor();
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(
                    dashCount,
                    (_) => Container(
                      width: 6,
                      height: 1.5,
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                );
              },
            ),
          ),

          // Bottom Row: DESTINATION | ACCESS GIVEN BY
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          'DESTINATION',
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.8,
                            color: Colors.white.withValues(alpha: 0.6),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          destinationTitle,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        if (destinationSub.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            destinationSub,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.75),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Container(
                    width: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          'ACCESS GIVEN BY',
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.8,
                            color: Colors.white.withValues(alpha: 0.6),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          visit.hostName?.isNotEmpty == true
                              ? visit.hostName!
                              : 'Security / Admin',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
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

  Widget _buildInfoCard(BuildContext context, bool isDark, String passCode) {
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE2E8F0);
    final headerBg = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : const Color(0xFFF8FAFC);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: headerBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
              border: Border(bottom: BorderSide(color: borderColor)),
            ),
            child: Text(
              'PASS INFORMATION',
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: isDark ? Colors.white70 : AsmitaPalette.deepNavy,
              ),
            ),
          ),
          _infoRow(
            context,
            isDark: isDark,
            label: 'Pass Code',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  passCode,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: passCode));
                    AsmitaToast.show(
                      context,
                      message: 'Pass code copied',
                      type: AsmitaToastType.success,
                    );
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.copy_rounded,
                      size: 16,
                      color: isDark ? Colors.white70 : AsmitaPalette.deepNavy,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: borderColor),
          _infoRow(
            context,
            isDark: isDark,
            label: 'Purpose of Visit',
            value: visit.purpose?.isNotEmpty == true ? visit.purpose! : '—',
          ),
          Divider(height: 1, color: borderColor),
          _infoRow(
            context,
            isDark: isDark,
            label: 'Department',
            value: visit.departmentName?.isNotEmpty == true ? visit.departmentName! : '—',
          ),
          Divider(height: 1, color: borderColor),
          _infoRow(
            context,
            isDark: isDark,
            label: 'Visitor Contact',
            trailing: visit.visitorMobile?.isNotEmpty == true
                ? InkWell(
                    onTap: () {
                      final uri = Uri(scheme: 'tel', path: visit.visitorMobile);
                      url_launcher.launchUrl(uri);
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.phone_in_talk_rounded,
                          size: 14,
                          color: Color(0xFF10B981),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          visit.visitorMobile!,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                  )
                : Text(
                    '—',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: isDark ? Colors.white60 : const Color(0xFF64748B),
                    ),
                  ),
          ),
          if (visit.vehiclePhotoUrl != null &&
              visit.vehiclePhotoUrl!.trim().isNotEmpty) ...[
            Divider(height: 1, color: borderColor),
            _infoRow(
              context,
              isDark: isDark,
              label: 'Vehicle Photo',
              trailing: GestureDetector(
                onTap: () => _showPhotoLightbox(
                  context,
                  imageUrl: visit.vehiclePhotoUrl!,
                  visitorName: '${visit.cleanVisitorName} • Vehicle',
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CachedNetworkImage(
                    imageUrl: visit.vehiclePhotoUrl!,
                    width: 48,
                    height: 36,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => const Icon(
                      Icons.directions_car_rounded,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoRow(
    BuildContext context, {
    required bool isDark,
    required String label,
    String? value,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white60 : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: trailing ??
                Text(
                  value ?? '—',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityCard(
    BuildContext context,
    bool isDark,
    String activityDate,
  ) {
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFE2E8F0);
    final headerBg = isDark
        ? Colors.white.withValues(alpha: 0.04)
        : const Color(0xFFF8FAFC);

    final events = <_ActivityRowData>[
      if (visit.createdAt != null)
        _ActivityRowData(
          label: 'Pass Created',
          dotColor: AsmitaPalette.deepNavy,
          dateTime: visit.createdAt,
        ),
      if (visit.checkInAt != null)
        _ActivityRowData(
          label: 'Check-In',
          dotColor: const Color(0xFF10B981),
          dateTime: visit.checkInAt,
        ),
      if (visit.checkOutAt != null)
        _ActivityRowData(
          label: 'Check-Out',
          dotColor: const Color(0xFFEF4444),
          dateTime: visit.checkOutAt,
        ),
      if (visit.passCodeExpiresAt != null)
        _ActivityRowData(
          label: _isExpired ? 'Expired At' : 'Valid Till',
          dotColor: _isExpired ? const Color(0xFFEF4444) : AsmitaPalette.deepNavy,
          dateTime: visit.passCodeExpiresAt,
        ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: headerBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
              border: Border(bottom: BorderSide(color: borderColor)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'ACTIVITY & TIMESTAMPS',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: isDark ? Colors.white70 : AsmitaPalette.deepNavy,
                  ),
                ),
                Text(
                  activityDate,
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              children: [
                for (int i = 0; i < events.length; i++)
                  _buildTrailItem(
                    isDark: isDark,
                    event: events[i],
                    isLast: i == events.length - 1,
                    lineColor: borderColor,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrailItem({
    required bool isDark,
    required _ActivityRowData event,
    required bool isLast,
    required Color lineColor,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 20,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: event.dotColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: event.dotColor.withValues(alpha: 0.25),
                        blurRadius: 4,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.8,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: lineColor,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.label,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _formatTime(event.dateTime),
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatDate(event.dateTime),
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white54 : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityRowData {
  final String label;
  final Color dotColor;
  final DateTime? dateTime;

  const _ActivityRowData({
    required this.label,
    required this.dotColor,
    required this.dateTime,
  });
}

class _TicketCardClipper extends CustomClipper<Path> {
  final double borderRadius;
  final double notchRadius;
  final double bottomSectionHeight;

  const _TicketCardClipper({
    required this.borderRadius,
    required this.notchRadius,
    required this.bottomSectionHeight,
  });

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    final r = borderRadius;
    final nr = notchRadius;
    final notchY = (h - bottomSectionHeight).clamp(r + nr, h - r - nr);

    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, notchY - nr)
      ..arcToPoint(
        Offset(w, notchY + nr),
        radius: Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, notchY + nr)
      ..arcToPoint(
        Offset(0, notchY - nr),
        radius: Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();

    return path;
  }

  @override
  bool shouldReclip(covariant _TicketCardClipper oldClipper) =>
      oldClipper.borderRadius != borderRadius ||
      oldClipper.notchRadius != notchRadius ||
      oldClipper.bottomSectionHeight != bottomSectionHeight;
}

class _PassSheetTourHost extends StatefulWidget {
  final Widget Function(
    BuildContext context,
    GlobalKey ticketKey,
    GlobalKey infoKey,
    GlobalKey activityKey,
    GlobalKey shareKey,
  ) builder;

  const _PassSheetTourHost({required this.builder});

  @override
  State<_PassSheetTourHost> createState() => _PassSheetTourHostState();
}

class _PassSheetTourHostState extends State<_PassSheetTourHost> {
  final GlobalKey _ticketKey = GlobalKey();
  final GlobalKey _infoKey = GlobalKey();
  final GlobalKey _activityKey = GlobalKey();
  final GlobalKey _shareKey = GlobalKey();
  bool _hasTriggeredTour = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showTour();
    });
  }

  Future<void> _showTour() async {
    await Future.delayed(const Duration(milliseconds: 380));
    if (!mounted || _hasTriggeredTour || AsmitaCoachMark.isShowing) return;
    if (_ticketKey.currentContext == null && _infoKey.currentContext == null) {
      return;
    }
    _hasTriggeredTour = true;
    await AsmitaCoachMark.showIfFirstTime(
      context,
      storageKey: 'has_seen_coach_mark_visitor_pass_sheet',
      steps: [
        if (_ticketKey.currentContext != null)
          AsmitaCoachMarkStep(
            targetKey: _ticketKey,
            title: 'Visitor Pass & QR',
            description:
                'View the digital pass, verification status, and scannable gate QR code.',
          ),
        if (_infoKey.currentContext != null)
          AsmitaCoachMarkStep(
            targetKey: _infoKey,
            title: 'Pass Information',
            description:
                'Review visitor contact details, company, purpose of visit, host, and vehicle number.',
          ),
        if (_activityKey.currentContext != null)
          AsmitaCoachMarkStep(
            targetKey: _activityKey,
            title: 'Activity & Timestamps',
            description:
                'Track gate check-in, check-out, approval, and schedule timestamps.',
          ),
        if (_shareKey.currentContext != null)
          AsmitaCoachMarkStep(
            targetKey: _shareKey,
            title: 'Share Pass',
            description:
                'Share the digital pass card and campus directions directly with your visitor.',
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(
      context,
      _ticketKey,
      _infoKey,
      _activityKey,
      _shareKey,
    );
  }
}
