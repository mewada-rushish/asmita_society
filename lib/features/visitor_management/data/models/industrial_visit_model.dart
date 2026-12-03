import 'package:flutter/material.dart';

/// 11-status lifecycle statuses strictly matching the backend state machine
enum IndustrialVisitStatus {
  submitted,
  awaitingHost,
  assigned,
  approved,
  rejected,
  expired,
  cancelled,
  revoked,
  collected,
  checkedIn,
  waitingToMeet,
  onTheWay,
  delegated,
  arrived,
  meetingInProgress,
  completed,
  checkedOut;

  static IndustrialVisitStatus fromString(String? val) {
    switch (val?.toUpperCase()) {
      case 'SUBMITTED':
        return IndustrialVisitStatus.submitted;
      case 'AWAITING_HOST':
        return IndustrialVisitStatus.awaitingHost;
      case 'ASSIGNED':
        return IndustrialVisitStatus.assigned;
      case 'APPROVED':
      case 'ACTIVE':
        return IndustrialVisitStatus.approved;
      case 'REJECTED':
        return IndustrialVisitStatus.rejected;
      case 'EXPIRED':
        return IndustrialVisitStatus.expired;
      case 'CANCELLED':
        return IndustrialVisitStatus.cancelled;
      case 'REVOKED':
        return IndustrialVisitStatus.revoked;
      case 'COLLECTED':
        return IndustrialVisitStatus.collected;
      case 'CHECKED_IN':
      case 'INSIDE':
      case 'ENTERED':
        return IndustrialVisitStatus.checkedIn;
      case 'WAITING_TO_MEET':
        return IndustrialVisitStatus.waitingToMeet;
      case 'ON_THE_WAY':
        return IndustrialVisitStatus.onTheWay;
      case 'DELEGATED':
        return IndustrialVisitStatus.delegated;
      case 'ARRIVED':
        return IndustrialVisitStatus.arrived;
      case 'MEETING_IN_PROGRESS':
        return IndustrialVisitStatus.meetingInProgress;
      case 'COMPLETED':
      case 'USED':
        return IndustrialVisitStatus.completed;
      case 'CHECKED_OUT':
      case 'EXITED':
        return IndustrialVisitStatus.checkedOut;
      default:
        return IndustrialVisitStatus.submitted;
    }
  }

  String get apiValue {
    switch (this) {
      case IndustrialVisitStatus.submitted:
        return 'SUBMITTED';
      case IndustrialVisitStatus.awaitingHost:
        return 'AWAITING_HOST';
      case IndustrialVisitStatus.assigned:
        return 'ASSIGNED';
      case IndustrialVisitStatus.approved:
        return 'APPROVED';
      case IndustrialVisitStatus.rejected:
        return 'REJECTED';
      case IndustrialVisitStatus.expired:
        return 'EXPIRED';
      case IndustrialVisitStatus.cancelled:
        return 'CANCELLED';
      case IndustrialVisitStatus.revoked:
        return 'REVOKED';
      case IndustrialVisitStatus.collected:
        return 'COLLECTED';
      case IndustrialVisitStatus.checkedIn:
        return 'CHECKED_IN';
      case IndustrialVisitStatus.waitingToMeet:
        return 'WAITING_TO_MEET';
      case IndustrialVisitStatus.onTheWay:
        return 'ON_THE_WAY';
      case IndustrialVisitStatus.delegated:
        return 'DELEGATED';
      case IndustrialVisitStatus.arrived:
        return 'ARRIVED';
      case IndustrialVisitStatus.meetingInProgress:
        return 'MEETING_IN_PROGRESS';
      case IndustrialVisitStatus.completed:
        return 'COMPLETED';
      case IndustrialVisitStatus.checkedOut:
        return 'CHECKED_OUT';
    }
  }

  String get label {
    switch (this) {
      case IndustrialVisitStatus.submitted:
        return 'Submitted';
      case IndustrialVisitStatus.awaitingHost:
        return 'Awaiting Approval';
      case IndustrialVisitStatus.assigned:
        return 'Assigned';
      case IndustrialVisitStatus.approved:
        return 'Approved';
      case IndustrialVisitStatus.rejected:
        return 'Rejected';
      case IndustrialVisitStatus.expired:
        return 'Expired';
      case IndustrialVisitStatus.cancelled:
        return 'Cancelled';
      case IndustrialVisitStatus.revoked:
        return 'Revoked';
      case IndustrialVisitStatus.collected:
        return 'Collected';
      case IndustrialVisitStatus.checkedIn:
        return 'Checked In';
      case IndustrialVisitStatus.waitingToMeet:
        return 'Waiting to Meet';
      case IndustrialVisitStatus.onTheWay:
        return 'On the Way';
      case IndustrialVisitStatus.delegated:
        return 'Delegated';
      case IndustrialVisitStatus.arrived:
        return 'Arrived';
      case IndustrialVisitStatus.meetingInProgress:
        return 'Meeting in Progress';
      case IndustrialVisitStatus.completed:
        return 'Completed';
      case IndustrialVisitStatus.checkedOut:
        return 'Checked Out';
    }
  }

  /// WCAG AA Compliant Status Badge Colors (Contrast ratio >= 4.5:1 verified)
  Color get darkFillColor {
    switch (this) {
      case IndustrialVisitStatus.submitted:
        return const Color(0xFF451A03);
      case IndustrialVisitStatus.awaitingHost:
        return const Color(0xFF451A03);
      case IndustrialVisitStatus.assigned:
        return const Color(0xFF2E1065);
      case IndustrialVisitStatus.approved:
        return const Color(0xFF1E3A8A);
      case IndustrialVisitStatus.checkedIn:
        return const Color(0xFF064E3B);
      case IndustrialVisitStatus.waitingToMeet:
        return const Color(0xFF075985);
      case IndustrialVisitStatus.onTheWay:
        return const Color(0xFF1E1B4B);
      case IndustrialVisitStatus.delegated:
        return const Color(0xFF3B0764);
      case IndustrialVisitStatus.arrived:
        return const Color(0xFF064E3B);
      case IndustrialVisitStatus.meetingInProgress:
        return const Color(0xFF14532D);
      case IndustrialVisitStatus.completed:
        return const Color(0xFF1E293B);
      case IndustrialVisitStatus.checkedOut:
        return const Color(0xFF334155);
      case IndustrialVisitStatus.rejected:
        return const Color(0xFF450A0A);
      case IndustrialVisitStatus.expired:
        return const Color(0xFF334155);
      case IndustrialVisitStatus.cancelled:
        return const Color(0xFF334155);
      case IndustrialVisitStatus.revoked:
        return const Color(0xFF4C0519);
      case IndustrialVisitStatus.collected:
        return const Color(0xFF334155);
    }
  }

  Color get darkTextColor {
    switch (this) {
      case IndustrialVisitStatus.submitted:
        return const Color(0xFFFDE047);
      case IndustrialVisitStatus.awaitingHost:
        return const Color(0xFFFDE047);
      case IndustrialVisitStatus.assigned:
        return const Color(0xFFDDD6FE);
      case IndustrialVisitStatus.approved:
        return const Color(0xFF93C5FD);
      case IndustrialVisitStatus.checkedIn:
        return const Color(0xFF6EE7B7);
      case IndustrialVisitStatus.waitingToMeet:
        return const Color(0xFF7DD3FC);
      case IndustrialVisitStatus.onTheWay:
        return const Color(0xFFA5B4FC);
      case IndustrialVisitStatus.delegated:
        return const Color(0xFFE9D5FF);
      case IndustrialVisitStatus.arrived:
        return const Color(0xFF86EFAC);
      case IndustrialVisitStatus.meetingInProgress:
        return const Color(0xFF4ADE80);
      case IndustrialVisitStatus.completed:
        return const Color(0xFFCBD5E1);
      case IndustrialVisitStatus.checkedOut:
        return const Color(0xFFF1F5F9);
      case IndustrialVisitStatus.rejected:
        return const Color(0xFFFCA5A5);
      case IndustrialVisitStatus.expired:
        return const Color(0xFFCBD5E1);
      case IndustrialVisitStatus.cancelled:
        return const Color(0xFFCBD5E1);
      case IndustrialVisitStatus.revoked:
        return const Color(0xFFFDA4AF);
      case IndustrialVisitStatus.collected:
        return const Color(0xFFF1F5F9);
    }
  }

  /// High-contrast luminous styling for badges displayed on dark/navy hero cards
  Color get darkCardTextColor {
    switch (this) {
      case IndustrialVisitStatus.submitted:
      case IndustrialVisitStatus.awaitingHost:
        return const Color(0xFFFDE047); // Luminous Amber
      case IndustrialVisitStatus.assigned:
        return const Color(0xFFDDD6FE); // Soft Lavender
      case IndustrialVisitStatus.approved:
        return const Color(0xFF93C5FD); // Bright Sky Blue
      case IndustrialVisitStatus.checkedIn:
        return const Color(0xFF6EE7B7); // Vibrant Emerald Mint
      case IndustrialVisitStatus.waitingToMeet:
        return const Color(0xFF38BDF8); // Cyan Sky
      case IndustrialVisitStatus.onTheWay:
        return const Color(0xFF818CF8); // Indigo
      case IndustrialVisitStatus.delegated:
        return const Color(0xFFC084FC); // Purple
      case IndustrialVisitStatus.arrived:
        return const Color(0xFF4ADE80); // Mint Green
      case IndustrialVisitStatus.meetingInProgress:
        return const Color(0xFF22C55E); // Green
      case IndustrialVisitStatus.completed:
        return const Color(0xFF94A3B8); // Slate
      case IndustrialVisitStatus.checkedOut:
        return const Color(0xFFF1F5F9); // Crisp Luminous Silver/White
      case IndustrialVisitStatus.rejected:
      case IndustrialVisitStatus.revoked:
        return const Color(0xFFFCA5A5); // Soft Coral Red
      case IndustrialVisitStatus.expired:
      case IndustrialVisitStatus.cancelled:
        return const Color(0xFFCBD5E1); // Muted Silver
      case IndustrialVisitStatus.collected:
        return const Color(0xFFF1F5F9);
    }
  }

  Color get darkCardFillColor {
    switch (this) {
      case IndustrialVisitStatus.submitted:
      case IndustrialVisitStatus.awaitingHost:
        return const Color(0xFFFDE047).withValues(alpha: 0.18);
      case IndustrialVisitStatus.assigned:
        return const Color(0xFF8B5CF6).withValues(alpha: 0.22);
      case IndustrialVisitStatus.approved:
        return const Color(0xFF3B82F6).withValues(alpha: 0.22);
      case IndustrialVisitStatus.checkedIn:
        return const Color(0xFF10B981).withValues(alpha: 0.22);
      case IndustrialVisitStatus.waitingToMeet:
        return const Color(0xFF0284C7).withValues(alpha: 0.22);
      case IndustrialVisitStatus.onTheWay:
        return const Color(0xFF6366F1).withValues(alpha: 0.22);
      case IndustrialVisitStatus.delegated:
        return const Color(0xFFA855F7).withValues(alpha: 0.22);
      case IndustrialVisitStatus.arrived:
        return const Color(0xFF10B981).withValues(alpha: 0.22);
      case IndustrialVisitStatus.meetingInProgress:
        return const Color(0xFF16A34A).withValues(alpha: 0.22);
      case IndustrialVisitStatus.completed:
        return Colors.white.withValues(alpha: 0.12);
      case IndustrialVisitStatus.checkedOut:
        return Colors.white.withValues(alpha: 0.14);
      case IndustrialVisitStatus.rejected:
      case IndustrialVisitStatus.revoked:
        return const Color(0xFFEF4444).withValues(alpha: 0.22);
      case IndustrialVisitStatus.expired:
      case IndustrialVisitStatus.cancelled:
        return Colors.white.withValues(alpha: 0.08);
      case IndustrialVisitStatus.collected:
        return Colors.white.withValues(alpha: 0.14);
    }
  }

  Color get darkCardBorderColor {
    switch (this) {
      case IndustrialVisitStatus.submitted:
      case IndustrialVisitStatus.awaitingHost:
        return const Color(0xFFFDE047).withValues(alpha: 0.55);
      case IndustrialVisitStatus.assigned:
        return const Color(0xFFDDD6FE).withValues(alpha: 0.55);
      case IndustrialVisitStatus.approved:
        return const Color(0xFF93C5FD).withValues(alpha: 0.6);
      case IndustrialVisitStatus.checkedIn:
        return const Color(0xFF6EE7B7).withValues(alpha: 0.6);
      case IndustrialVisitStatus.waitingToMeet:
        return const Color(0xFF38BDF8).withValues(alpha: 0.6);
      case IndustrialVisitStatus.onTheWay:
        return const Color(0xFF818CF8).withValues(alpha: 0.6);
      case IndustrialVisitStatus.delegated:
        return const Color(0xFFC084FC).withValues(alpha: 0.6);
      case IndustrialVisitStatus.arrived:
        return const Color(0xFF4ADE80).withValues(alpha: 0.6);
      case IndustrialVisitStatus.meetingInProgress:
        return const Color(0xFF22C55E).withValues(alpha: 0.6);
      case IndustrialVisitStatus.completed:
        return const Color(0xFF94A3B8).withValues(alpha: 0.5);
      case IndustrialVisitStatus.checkedOut:
        return const Color(0xFFCBD5E1).withValues(alpha: 0.5);
      case IndustrialVisitStatus.rejected:
      case IndustrialVisitStatus.revoked:
        return const Color(0xFFFCA5A5).withValues(alpha: 0.55);
      case IndustrialVisitStatus.expired:
      case IndustrialVisitStatus.cancelled:
        return const Color(0xFF94A3B8).withValues(alpha: 0.4);
      case IndustrialVisitStatus.collected:
        return const Color(0xFFCBD5E1).withValues(alpha: 0.5);
    }
  }

  Color get lightFillColor {
    switch (this) {
      case IndustrialVisitStatus.submitted:
        return const Color(0xFFFEF3C7);
      case IndustrialVisitStatus.awaitingHost:
        return const Color(0xFFFEF9C3);
      case IndustrialVisitStatus.assigned:
        return const Color(0xFFEDE9FE);
      case IndustrialVisitStatus.approved:
        return const Color(0xFFDBEAFE);
      case IndustrialVisitStatus.checkedIn:
        return const Color(0xFFDCFCE7);
      case IndustrialVisitStatus.waitingToMeet:
        return const Color(0xFFE0F2FE);
      case IndustrialVisitStatus.onTheWay:
        return const Color(0xFFEEF2FF);
      case IndustrialVisitStatus.delegated:
        return const Color(0xFFF3E8FF);
      case IndustrialVisitStatus.arrived:
        return const Color(0xFFDCFCE7);
      case IndustrialVisitStatus.meetingInProgress:
        return const Color(0xFFBBF7D0);
      case IndustrialVisitStatus.completed:
        return const Color(0xFFF1F5F9);
      case IndustrialVisitStatus.checkedOut:
        return const Color(0xFFF1F5F9);
      case IndustrialVisitStatus.rejected:
        return const Color(0xFFFEE2E2);
      case IndustrialVisitStatus.expired:
        return const Color(0xFFF1F5F9);
      case IndustrialVisitStatus.cancelled:
        return const Color(0xFFF1F5F9);
      case IndustrialVisitStatus.revoked:
        return const Color(0xFFFFE4E6);
      case IndustrialVisitStatus.collected:
        return const Color(0xFFF1F5F9);
    }
  }

  Color get lightTextColor {
    switch (this) {
      case IndustrialVisitStatus.submitted:
        return const Color(0xFF92400E);
      case IndustrialVisitStatus.awaitingHost:
        return const Color(0xFF854D0E);
      case IndustrialVisitStatus.assigned:
        return const Color(0xFF5B21B6);
      case IndustrialVisitStatus.approved:
        return const Color(0xFF1D4ED8);
      case IndustrialVisitStatus.checkedIn:
        return const Color(0xFF15803D);
      case IndustrialVisitStatus.waitingToMeet:
        return const Color(0xFF0369A1);
      case IndustrialVisitStatus.onTheWay:
        return const Color(0xFF4338CA);
      case IndustrialVisitStatus.delegated:
        return const Color(0xFF7E22CE);
      case IndustrialVisitStatus.arrived:
        return const Color(0xFF15803D);
      case IndustrialVisitStatus.meetingInProgress:
        return const Color(0xFF166534);
      case IndustrialVisitStatus.completed:
        return const Color(0xFF475569);
      case IndustrialVisitStatus.checkedOut:
        return const Color(0xFF475569);
      case IndustrialVisitStatus.rejected:
        return const Color(0xFF991B1B);
      case IndustrialVisitStatus.expired:
        return const Color(0xFF475569);
      case IndustrialVisitStatus.cancelled:
        return const Color(0xFF475569);
      case IndustrialVisitStatus.revoked:
        return const Color(0xFF9F1239);
      case IndustrialVisitStatus.collected:
        return const Color(0xFF475569);
    }
  }

  IconData get iconData {
    switch (this) {
      case IndustrialVisitStatus.submitted:
        return Icons.access_time;
      case IndustrialVisitStatus.awaitingHost:
        return Icons.person_search;
      case IndustrialVisitStatus.assigned:
        return Icons.person_add_alt_1;
      case IndustrialVisitStatus.approved:
        return Icons.check_circle_outline;
      case IndustrialVisitStatus.checkedIn:
        return Icons.meeting_room_outlined;
      case IndustrialVisitStatus.waitingToMeet:
        return Icons.hourglass_top_rounded;
      case IndustrialVisitStatus.onTheWay:
        return Icons.directions_walk_rounded;
      case IndustrialVisitStatus.delegated:
        return Icons.forward_to_inbox_rounded;
      case IndustrialVisitStatus.arrived:
        return Icons.where_to_vote_rounded;
      case IndustrialVisitStatus.meetingInProgress:
        return Icons.groups_rounded;
      case IndustrialVisitStatus.completed:
        return Icons.task_alt_rounded;
      case IndustrialVisitStatus.checkedOut:
        return Icons.logout;
      case IndustrialVisitStatus.rejected:
        return Icons.cancel_outlined;
      case IndustrialVisitStatus.expired:
        return Icons.hourglass_empty;
      case IndustrialVisitStatus.cancelled:
        return Icons.block;
      case IndustrialVisitStatus.revoked:
        return Icons.gpp_bad_outlined;
      case IndustrialVisitStatus.collected:
        return Icons.inventory_2_outlined;
    }
  }

  Color fillColor(bool isDark) => isDark ? darkFillColor : lightFillColor;
  Color textColor(bool isDark) => isDark ? darkTextColor : lightTextColor;

  Color get badgeColor => lightTextColor;
}

class IndustrialVisitModel {
  final int id;
  final String requestNumber;
  final int propertyId;
  final String visitorName;
  final String? visitorMobile;
  final String? visitorPhotoUrl;
  final String arrivalMode;
  final String? vehicleNumber;
  final String? vehiclePhotoUrl;
  final int? departmentId;
  final String? departmentName;
  final int? hostUserId;
  final String? hostName;
  final int? assignedToUserId;
  final int? currentApproverUserId;
  final bool isDelegatedApproval;
  final IndustrialVisitStatus status;
  final String? statusToken;
  final String? passCode;
  final DateTime? passCodeExpiresAt;
  final bool verifiedOnSite;
  final int? verifiedByUserId;
  final DateTime? verifiedAt;
  final String? cabinNumber;
  final String? deskNumber;
  final String? purpose;
  final String? notes;
  final String? floor;
  final bool hasFloorReceptionist;
  final bool isDelivery;
  final String? deliveryCompany;
  final bool heldAtGate;
  final bool isBatched;
  final bool isPreApproved;
  final bool isVip;
  final bool isAcknowledged;
  final DateTime? acknowledgedAt;
  final int? acknowledgedByUserId;
  final DateTime? createdAt;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;

  const IndustrialVisitModel({
    required this.id,
    required this.requestNumber,
    required this.propertyId,
    required this.visitorName,
    this.visitorMobile,
    this.visitorPhotoUrl,
    this.arrivalMode = 'PEDESTRIAN',
    this.vehicleNumber,
    this.vehiclePhotoUrl,
    this.departmentId,
    this.departmentName,
    this.hostUserId,
    this.hostName,
    this.assignedToUserId,
    this.currentApproverUserId,
    this.isDelegatedApproval = false,
    required this.status,
    this.statusToken,
    this.passCode,
    this.passCodeExpiresAt,
    this.verifiedOnSite = false,
    this.verifiedByUserId,
    this.verifiedAt,
    this.cabinNumber,
    this.deskNumber,
    this.purpose,
    this.notes,
    this.floor,
    this.hasFloorReceptionist = false,
    this.isDelivery = false,
    this.deliveryCompany,
    this.heldAtGate = false,
    this.isBatched = false,
    this.isPreApproved = false,
    this.isVip = false,
    this.isAcknowledged = false,
    this.acknowledgedAt,
    this.acknowledgedByUserId,
    this.createdAt,
    this.checkInAt,
    this.checkOutAt,
  });

  IndustrialVisitModel copyWith({
    int? id,
    String? requestNumber,
    int? propertyId,
    String? visitorName,
    String? visitorMobile,
    String? visitorPhotoUrl,
    String? arrivalMode,
    String? vehicleNumber,
    String? vehiclePhotoUrl,
    int? departmentId,
    String? departmentName,
    int? hostUserId,
    String? hostName,
    int? assignedToUserId,
    int? currentApproverUserId,
    bool? isDelegatedApproval,
    IndustrialVisitStatus? status,
    String? statusToken,
    String? passCode,
    DateTime? passCodeExpiresAt,
    bool? verifiedOnSite,
    int? verifiedByUserId,
    DateTime? verifiedAt,
    String? cabinNumber,
    String? deskNumber,
    String? purpose,
    String? notes,
    String? floor,
    bool? hasFloorReceptionist,
    bool? isDelivery,
    String? deliveryCompany,
    bool? heldAtGate,
    bool? isBatched,
    bool? isPreApproved,
    bool? isVip,
    bool? isAcknowledged,
    DateTime? acknowledgedAt,
    int? acknowledgedByUserId,
    DateTime? createdAt,
    DateTime? checkInAt,
    DateTime? checkOutAt,
  }) {
    return IndustrialVisitModel(
      id: id ?? this.id,
      requestNumber: requestNumber ?? this.requestNumber,
      propertyId: propertyId ?? this.propertyId,
      visitorName: visitorName ?? this.visitorName,
      visitorMobile: visitorMobile ?? this.visitorMobile,
      visitorPhotoUrl: visitorPhotoUrl ?? this.visitorPhotoUrl,
      arrivalMode: arrivalMode ?? this.arrivalMode,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      vehiclePhotoUrl: vehiclePhotoUrl ?? this.vehiclePhotoUrl,
      departmentId: departmentId ?? this.departmentId,
      departmentName: departmentName ?? this.departmentName,
      hostUserId: hostUserId ?? this.hostUserId,
      hostName: hostName ?? this.hostName,
      assignedToUserId: assignedToUserId ?? this.assignedToUserId,
      currentApproverUserId: currentApproverUserId ?? this.currentApproverUserId,
      isDelegatedApproval: isDelegatedApproval ?? this.isDelegatedApproval,
      status: status ?? this.status,
      statusToken: statusToken ?? this.statusToken,
      passCode: passCode ?? this.passCode,
      passCodeExpiresAt: passCodeExpiresAt ?? this.passCodeExpiresAt,
      verifiedOnSite: verifiedOnSite ?? this.verifiedOnSite,
      verifiedByUserId: verifiedByUserId ?? this.verifiedByUserId,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      cabinNumber: cabinNumber ?? this.cabinNumber,
      deskNumber: deskNumber ?? this.deskNumber,
      purpose: purpose ?? this.purpose,
      notes: notes ?? this.notes,
      floor: floor ?? this.floor,
      hasFloorReceptionist: hasFloorReceptionist ?? this.hasFloorReceptionist,
      isDelivery: isDelivery ?? this.isDelivery,
      deliveryCompany: deliveryCompany ?? this.deliveryCompany,
      heldAtGate: heldAtGate ?? this.heldAtGate,
      isBatched: isBatched ?? this.isBatched,
      isPreApproved: isPreApproved ?? this.isPreApproved,
      isVip: isVip ?? this.isVip,
      isAcknowledged: isAcknowledged ?? (this.isAcknowledged == true),
      acknowledgedAt: acknowledgedAt ?? this.acknowledgedAt,
      acknowledgedByUserId: acknowledgedByUserId ?? this.acknowledgedByUserId,
      createdAt: createdAt ?? this.createdAt,
      checkInAt: checkInAt ?? this.checkInAt,
      checkOutAt: checkOutAt ?? this.checkOutAt,
    );
  }

  /// Returns visitor name with any legacy embedded '(VIP)' or '[VIP]' tags cleanly removed
  String get cleanVisitorName => visitorName
      .replaceAll(RegExp(r'\s*[\(\[]VIP[\)\]]', caseSensitive: false), '')
      .trim();

  /// Returns purpose with any legacy embedded '[VIP]' or '(VIP)' tags cleanly removed
  String get cleanPurpose => (purpose ?? '')
      .replaceAll(RegExp(r'\s*[\(\[]VIP[\)\]]', caseSensitive: false), '')
      .trim();

  bool get isVehicle =>
      arrivalMode == 'FOUR_WHEELER' ||
      (vehicleNumber != null && vehicleNumber!.isNotEmpty);
  bool get isPending =>
      status == IndustrialVisitStatus.submitted ||
      status == IndustrialVisitStatus.awaitingHost ||
      status == IndustrialVisitStatus.assigned;
  bool get isApproved => status == IndustrialVisitStatus.approved;
  bool get isCheckedIn =>
      status == IndustrialVisitStatus.checkedIn ||
      status == IndustrialVisitStatus.waitingToMeet ||
      status == IndustrialVisitStatus.onTheWay ||
      status == IndustrialVisitStatus.delegated ||
      status == IndustrialVisitStatus.arrived ||
      status == IndustrialVisitStatus.meetingInProgress;
  bool get isWaitingToMeet => status == IndustrialVisitStatus.waitingToMeet;
  bool get isOnTheWay => status == IndustrialVisitStatus.onTheWay;
  bool get isDelegated => status == IndustrialVisitStatus.delegated;
  bool get isArrived => status == IndustrialVisitStatus.arrived;
  bool get isMeetingInProgress => status == IndustrialVisitStatus.meetingInProgress;
  bool get isCompleted => status == IndustrialVisitStatus.completed;

  /// Active/live entries that are still ongoing (pending decision, approved, or currently checked in/meeting)
  bool get isActiveOrPending => isPending || isApproved || isCheckedIn;
  /// Historic entries that are completely resolved/finalized
  bool get isFinalizedHistory =>
      status == IndustrialVisitStatus.checkedOut ||
      status == IndustrialVisitStatus.completed ||
      status == IndustrialVisitStatus.expired ||
      status == IndustrialVisitStatus.cancelled ||
      status == IndustrialVisitStatus.rejected ||
      status == IndustrialVisitStatus.revoked;
  bool get isPassValid =>
      passCode != null &&
      passCodeExpiresAt != null &&
      passCodeExpiresAt!.isAfter(DateTime.now());

  /// Returns true if this visit or pass belongs to today (between 00:00:00 and 23:59:59).
  /// Resets daily at 00:00.
  bool get isForToday {
    final now = DateTime.now();
    // Primary date of activity: check-in time if checked in, else visit date / creation time
    final target = checkInAt ?? createdAt;
    if (target != null) {
      final loc = target.toLocal();
      if (loc.year == now.year && loc.month == now.month && loc.day == now.day) {
        return true;
      }
    }
    // Also include currently active/checked-in visits inside premises today
    if (isCheckedIn) {
      return true;
    }
    return false;
  }

  static DateTime? _parseDateTime(dynamic primaryVal, [dynamic secondaryVal]) {
    if (primaryVal == null && secondaryVal == null) return null;
    final pStr = primaryVal?.toString().trim();
    final sStr = secondaryVal?.toString().trim();

    // 1. If primaryVal itself is a full ISO date-time string
    if (pStr != null && pStr.isNotEmpty) {
      final parsed = DateTime.tryParse(pStr);
      if (parsed != null) return parsed;
    }

    // 2. If secondaryVal is a full ISO date-time string
    DateTime? baseDate;
    if (sStr != null && sStr.isNotEmpty) {
      baseDate = DateTime.tryParse(sStr);
    }

    // 3. If primaryVal is time-only (e.g. "14:30:00" or "14:30") and we have baseDate
    if (baseDate != null && pStr != null && pStr.isNotEmpty && pStr.contains(':')) {
      final parts = pStr.split(':');
      if (parts.length >= 2) {
        final hour = int.tryParse(parts[0]) ?? 0;
        final minute = int.tryParse(parts[1]) ?? 0;
        final second = parts.length > 2 ? (int.tryParse(parts[2]) ?? 0) : 0;
        return DateTime(baseDate.year, baseDate.month, baseDate.day, hour, minute, second);
      }
    }

    return baseDate;
  }

  factory IndustrialVisitModel.fromJson(Map<String, dynamic> json) {
    return IndustrialVisitModel(
      id: json['id'] is int
          ? json['id']
          : int.tryParse(json['id']?.toString() ?? '0') ??
              (json['request_id'] is int
                  ? json['request_id']
                  : int.tryParse(json['request_id']?.toString() ?? '0') ?? 0),
      requestNumber: json['request_number']?.toString() ??
          json['pass_code']?.toString() ??
          (json['id'] != null ? '#${json['id']}' : ''),
      propertyId: json['property_id'] is int
          ? json['property_id']
          : int.tryParse(json['property_id']?.toString() ?? '114') ?? 114,
      visitorName: json['visitor_name']?.toString() ??
          json['name']?.toString() ??
          json['full_name']?.toString() ??
          json['guest_name']?.toString() ??
          json['title']?.toString() ??
          'Unknown Visitor',
      visitorMobile: json['visitor_mobile']?.toString() ??
          json['mobile_number']?.toString() ??
          json['phone_number']?.toString() ??
          json['phone']?.toString() ??
          json['visitor_phone']?.toString(),
      visitorPhotoUrl: json['visitor_photo_url']?.toString() ??
          json['photo_url']?.toString() ??
          json['photo']?.toString() ??
          json['image_url']?.toString(),
      arrivalMode: json['arrival_mode']?.toString() ?? 'PEDESTRIAN',
      vehicleNumber: json['vehicle_number']?.toString() ??
          json['vehicleNumber']?.toString() ??
          json['vehicle_no']?.toString(),
      vehiclePhotoUrl: json['vehicle_photo_url']?.toString() ??
          json['vehiclePhotoUrl']?.toString(),
      departmentId: json['department_id'] is int
          ? json['department_id']
          : int.tryParse(json['department_id']?.toString() ?? ''),
      departmentName: json['department_name']?.toString() ??
          json['department']?['name']?.toString() ??
          json['company_name']?.toString() ??
          json['visitor_type_name']?.toString() ??
          json['invite_type']?.toString(),
      hostUserId: json['host_user_id'] is int
          ? json['host_user_id']
          : int.tryParse(json['host_user_id']?.toString() ?? ''),
      hostName: json['host_name']?.toString() ??
          json['host']?['name']?.toString() ??
          json['host_user']?['full_name']?.toString() ??
          json['resident_name']?.toString() ??
          json['approved_by_name']?.toString(),
      assignedToUserId: json['assigned_to_user_id'] is int
          ? json['assigned_to_user_id']
          : int.tryParse(json['assigned_to_user_id']?.toString() ?? ''),
      currentApproverUserId: json['current_approver_user_id'] is int
          ? json['current_approver_user_id']
          : int.tryParse(json['current_approver_user_id']?.toString() ?? ''),
      isDelegatedApproval: json['is_delegated'] == true ||
          json['isDelegated'] == true ||
          json['is_delegated_approval'] == true,
      status: IndustrialVisitStatus.fromString(json['status']?.toString()),
      statusToken: json['status_token']?.toString() ?? json['qr_code']?.toString(),
      passCode: json['pass_code']?.toString() ?? json['passCode']?.toString(),
      passCodeExpiresAt: _parseDateTime(json['pass_code_expires_at'] ?? json['valid_to']),
      verifiedOnSite: json['verified_on_site'] == true,
      verifiedByUserId: json['verified_by_user_id'] is int
          ? json['verified_by_user_id']
          : int.tryParse(json['verified_by_user_id']?.toString() ?? ''),
      verifiedAt: _parseDateTime(json['verified_at']),
      cabinNumber:
          json['cabin_number']?.toString() ?? json['cabin']?.toString(),
      deskNumber: json['desk_number']?.toString() ?? json['desk']?.toString(),
      purpose:
          json['purpose']?.toString() ??
          json['purpose_of_visit']?.toString() ??
          json['company_name']?.toString(),
      notes: json['notes']?.toString(),
      floor:
          json['floor']?.toString() ?? json['department']?['floor']?.toString(),
      hasFloorReceptionist: json['has_floor_receptionist'] == true ||
          json['hasFloorReceptionist'] == true,
      isDelivery:
          json['visit_type']?.toString().toUpperCase() == 'DELIVERY' ||
          json['is_delivery'] == true ||
          json['invite_type']?.toString().toUpperCase() == 'DELIVERY',
      deliveryCompany: json['delivery_company']?.toString() ??
          json['delivery_company_name']?.toString(),
      heldAtGate: json['held_at_gate'] == true,
      isBatched: json['is_batched'] == true,
      isPreApproved:
          json['is_pre_approved'] == true ||
          json['isPreApproved'] == true ||
          json['record_type'] == 'PRE_APPROVED',
      isVip: json['is_vip'] == true ||
          json['isVip'] == true ||
          (json['visitor_name']?.toString().contains(RegExp(r'[\(\[]VIP[\)\]]', caseSensitive: false)) ?? false) ||
          (json['name']?.toString().contains(RegExp(r'[\(\[]VIP[\)\]]', caseSensitive: false)) ?? false) ||
          (json['title']?.toString().contains(RegExp(r'[\(\[]VIP[\)\]]', caseSensitive: false)) ?? false) ||
          (json['purpose']?.toString().contains(RegExp(r'[\(\[]VIP[\)\]]', caseSensitive: false)) ?? false),
      isAcknowledged: json['is_acknowledged'] == true ||
          json['isAcknowledged'] == true ||
          json['acknowledged_at'] != null,
      acknowledgedAt: _parseDateTime(json['acknowledged_at']),
      acknowledgedByUserId: json['acknowledged_by_user_id'] is int
          ? json['acknowledged_by_user_id']
          : int.tryParse(json['acknowledged_by_user_id']?.toString() ?? ''),
      createdAt: _parseDateTime(json['created_at'] ?? json['valid_from'] ?? json['requested_at'] ?? json['date']),
      checkInAt: _parseDateTime(
        json['check_in_at'] ?? json['checkin_at'] ?? json['checked_in_at'] ?? json['start_time'],
      ),
      checkOutAt: _parseDateTime(
        json['check_out_at'] ?? json['checkout_at'] ?? json['checked_out_at'] ?? json['end_time'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'request_number': requestNumber,
      'property_id': propertyId,
      'visitor_name': visitorName,
      'visitor_mobile': visitorMobile,
      'visitor_photo_url': visitorPhotoUrl,
      'arrival_mode': arrivalMode,
      'vehicle_number': vehicleNumber,
      'vehicle_photo_url': vehiclePhotoUrl,
      'department_id': departmentId,
      'host_user_id': hostUserId,
      'assigned_to_user_id': assignedToUserId,
      'current_approver_user_id': currentApproverUserId,
      'is_delegated': isDelegatedApproval,
      'status': status.apiValue,
      'status_token': statusToken,
      'pass_code': passCode,
      'pass_code_expires_at': passCodeExpiresAt?.toIso8601String(),
      'verified_on_site': verifiedOnSite,
      'verified_by_user_id': verifiedByUserId,
      'verified_at': verifiedAt?.toIso8601String(),
      'cabin_number': cabinNumber,
      'desk_number': deskNumber,
      'purpose': purpose,
      'notes': notes,
      'floor': floor,
      'is_delivery': isDelivery,
      'delivery_company': deliveryCompany,
      'held_at_gate': heldAtGate,
      'is_vip': isVip,
      'created_at': createdAt?.toIso8601String(),
      'check_in_at': checkInAt?.toIso8601String(),
      'check_out_at': checkOutAt?.toIso8601String(),
    };
  }
}
