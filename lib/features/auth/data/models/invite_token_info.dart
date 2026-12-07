import 'package:equatable/equatable.dart';

/// Data class representing resolved invite token details for registration prefill.
class InviteTokenInfo extends Equatable {
  final bool success;
  final bool hasInvite;
  final String? inviteStatus;
  final int societyId;
  final String societyName;
  final String targetRole;
  final int? departmentId;
  final String? departmentName;
  final String? recipientPhone;
  final String? recipientName;
  final String? recipientEmail;
  final String? recipientGender;

  const InviteTokenInfo({
    required this.success,
    this.hasInvite = true,
    this.inviteStatus,
    required this.societyId,
    required this.societyName,
    required this.targetRole,
    this.departmentId,
    this.departmentName,
    this.recipientPhone,
    this.recipientName,
    this.recipientEmail,
    this.recipientGender,
  });

  factory InviteTokenInfo.fromJson(Map<String, dynamic> json) {
    int parsedSocietyId = 0;
    if (json['society_id'] is int) {
      parsedSocietyId = json['society_id'] as int;
    } else if (json['society_id'] != null) {
      parsedSocietyId = int.tryParse(json['society_id'].toString()) ?? 0;
    }

    int? parsedDepartmentId;
    if (json['department_id'] is int) {
      parsedDepartmentId = json['department_id'] as int;
    } else if (json['department_id'] != null) {
      parsedDepartmentId = int.tryParse(json['department_id'].toString());
    }

    final phoneStr = json['recipient_phone']?.toString().trim();
    final nameStr = json['recipient_name']?.toString().trim();
    final deptNameStr = json['department_name']?.toString().trim();
    final emailStr = json['recipient_email']?.toString().trim();
    final genderStr = json['recipient_gender']?.toString().trim();

    final bool hasInviteVal = json['has_invite'] != null
        ? json['has_invite'] == true
        : (json['success'] == true && parsedSocietyId > 0);
    final statusStr = json['invite_status']?.toString().trim();

    return InviteTokenInfo(
      success: json['success'] == true,
      hasInvite: hasInviteVal,
      inviteStatus: (statusStr != null && statusStr.isNotEmpty) ? statusStr : null,
      societyId: parsedSocietyId,
      societyName: json['society_name']?.toString().trim() ?? '',
      targetRole: json['target_role']?.toString().trim() ?? 'Corporate Employee',
      departmentId: parsedDepartmentId,
      departmentName: (deptNameStr != null && deptNameStr.isNotEmpty) ? deptNameStr : null,
      recipientPhone: (phoneStr != null && phoneStr.isNotEmpty) ? phoneStr : null,
      recipientName: (nameStr != null && nameStr.isNotEmpty) ? nameStr : null,
      recipientEmail: (emailStr != null && emailStr.isNotEmpty) ? emailStr : null,
      recipientGender: (genderStr != null && genderStr.isNotEmpty) ? genderStr : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'success': success,
      'has_invite': hasInvite,
      if (inviteStatus != null) 'invite_status': inviteStatus,
      'society_id': societyId,
      'society_name': societyName,
      'target_role': targetRole,
      if (departmentId != null) 'department_id': departmentId,
      if (departmentName != null) 'department_name': departmentName,
      if (recipientPhone != null) 'recipient_phone': recipientPhone,
      if (recipientName != null) 'recipient_name': recipientName,
      if (recipientEmail != null) 'recipient_email': recipientEmail,
      if (recipientGender != null) 'recipient_gender': recipientGender,
    };
  }

  InviteTokenInfo copyWith({
    bool? success,
    bool? hasInvite,
    String? inviteStatus,
    int? societyId,
    String? societyName,
    String? targetRole,
    int? departmentId,
    String? departmentName,
    String? recipientPhone,
    String? recipientName,
    String? recipientEmail,
    String? recipientGender,
  }) {
    return InviteTokenInfo(
      success: success ?? this.success,
      hasInvite: hasInvite ?? this.hasInvite,
      inviteStatus: inviteStatus ?? this.inviteStatus,
      societyId: societyId ?? this.societyId,
      societyName: societyName ?? this.societyName,
      targetRole: targetRole ?? this.targetRole,
      departmentId: departmentId ?? this.departmentId,
      departmentName: departmentName ?? this.departmentName,
      recipientPhone: recipientPhone ?? this.recipientPhone,
      recipientName: recipientName ?? this.recipientName,
      recipientEmail: recipientEmail ?? this.recipientEmail,
      recipientGender: recipientGender ?? this.recipientGender,
    );
  }

  @override
  List<Object?> get props => [
        success,
        hasInvite,
        inviteStatus,
        societyId,
        societyName,
        targetRole,
        departmentId,
        departmentName,
        recipientPhone,
        recipientName,
        recipientEmail,
        recipientGender,
      ];
}
