import 'dart:convert';

class FlatMapping {
  final int mappingId;
  final int flatId;
  final String flatNumber;
  final String unitType;
  final int towerId;
  final String towerName;
  final String ownershipType;

  FlatMapping({
    required this.mappingId,
    required this.flatId,
    required this.flatNumber,
    this.unitType = '',
    required this.towerId,
    required this.towerName,
    required this.ownershipType,
  });

  factory FlatMapping.fromJson(Map<String, dynamic> json) {
    final flats = json['flats'] as Map<String, dynamic>? ?? {};
    final floors = flats['floors'] as Map<String, dynamic>? ?? {};
    final towers = floors['towers'] as Map<String, dynamic>? ?? {};

    return FlatMapping(
      mappingId: json['mapping_id'] is int ? json['mapping_id'] : int.tryParse(json['mapping_id']?.toString() ?? '0') ?? 0,
      flatId: json['flat_id'] is int ? json['flat_id'] : int.tryParse(json['flat_id']?.toString() ?? '0') ?? 0,
      flatNumber: flats['flat_number']?.toString() ?? json['flat_number']?.toString() ?? '',
      unitType: flats['unit_type']?.toString() ?? json['unit_type']?.toString() ?? '',
      towerId: floors['tower_id'] is int ? floors['tower_id'] : int.tryParse(floors['tower_id']?.toString() ?? '0') ?? 0,
      towerName: towers['tower_name']?.toString() ?? json['tower_name']?.toString() ?? '',
      ownershipType: json['ownership_type']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'mapping_id': mappingId,
      'flat_id': flatId,
      'ownership_type': ownershipType,
      'flats': {
        'flat_number': flatNumber,
        'unit_type': unitType,
        'floors': {
          'tower_id': towerId,
          'towers': {
            'tower_name': towerName,
          }
        }
      }
    };
  }
}

class UserModel {
  final int userId;
  final String fullName;
  final String? systemRole;
  final String primaryRole;
  final String? secondaryRole;
  final String accountType;
  final int? societyId;
  final String? emailId;
  final String? mobileNumber;
  final String? gender;
  final String? profilePictureUrl;
  final String? societyName;
  final List<FlatMapping> flatMappings;
  final List<Map<String, dynamic>> allottedProperties;
  final Map<String, bool> permissions;
  final String? roleScope;
  final int? rolePower;
  final String? propertyType;
  final String? propertyStatus;
  final Map<String, dynamic>? roleDetails;

  UserModel({
    required this.userId,
    required this.fullName,
    this.systemRole,
    required this.primaryRole,
    this.secondaryRole,
    required this.accountType,
    this.societyId,
    this.emailId,
    this.mobileNumber,
    this.gender,
    this.profilePictureUrl,
    this.societyName,
    this.flatMappings = const [],
    this.allottedProperties = const [],
    this.permissions = const {},
    this.roleScope,
    this.rolePower,
    this.propertyType,
    this.propertyStatus,
    this.roleDetails,
  });

  bool get isUnderConstruction =>
      (propertyStatus ?? '').toLowerCase() == 'under_construction';

  /// Dynamic capability check based on backend platform settings
  bool hasPermission(String key) => permissions[key] ?? false;

  String get cabinCode {
    final c = roleDetails?['cabin_code']?.toString() ??
        roleDetails?['cabin']?.toString();
    if (c != null && c.trim().isNotEmpty) return c.trim().toUpperCase();
    if (flatMappings.isNotEmpty) {
      final num = flatMappings.first.flatNumber.trim();
      if (num.contains('-C') || num.contains('CAB') || num.contains('-c') || num.startsWith('C-') || num.startsWith('c-')) {
        return num.toUpperCase();
      }
    }
    return '';
  }

  String get deskCode {
    final d = roleDetails?['desk_code']?.toString() ??
        roleDetails?['desk_number']?.toString() ??
        roleDetails?['desk_id']?.toString() ??
        roleDetails?['workstation_code']?.toString() ??
        roleDetails?['seat_code']?.toString() ??
        roleDetails?['desk']?.toString();
    if (d != null && d.trim().isNotEmpty) return d.trim().toUpperCase();

    // Check mapped unit / flat number
    if (flatMappings.isNotEmpty) {
      final num = flatMappings.first.flatNumber.trim();
      if (!num.contains('-C') && !num.startsWith('C-') && !num.startsWith('c-') && !num.contains('CAB')) {
        return num.toUpperCase();
      }
      // If unit is a cabin with seat specifier (e.g., C-201-S1 or CAB-01-D1), extract seat code
      final seatMatch = RegExp(r'[-_](S\d+|D\d+|SEAT\d+|DSK\d+)$', caseSensitive: false).firstMatch(num);
      if (seatMatch != null) {
        return seatMatch.group(1)!.toUpperCase();
      }
    }

    // Fallback: Check if cabinCode has a seat suffix (e.g. C-201-S1 -> S1 or C-201-S1)
    final cabin = roleDetails?['cabin_code']?.toString() ?? roleDetails?['cabin']?.toString() ?? '';
    if (cabin.isNotEmpty) {
      final seatMatch = RegExp(r'[-_](S\d+|D\d+|SEAT\d+|DSK\d+)$', caseSensitive: false).firstMatch(cabin);
      if (seatMatch != null) {
        return seatMatch.group(1)!.toUpperCase();
      }
      return cabin.toUpperCase();
    }

    return '';
  }
  String get designation =>
      roleDetails?['designation']?.toString() ??
      roleDetails?['leadership_role']?.toString() ??
      primaryRole;
  int? get departmentId {
    if (roleDetails?['department_id'] != null) {
      return int.tryParse(roleDetails!['department_id'].toString());
    }
    return null;
  }
  String get buildingName {
    if (flatMappings.isNotEmpty && flatMappings.first.towerName.isNotEmpty) {
      return flatMappings.first.towerName;
    }
    final b = roleDetails?['building_name']?.toString() ??
        roleDetails?['tower_name']?.toString() ??
        roleDetails?['building']?.toString();
    if (b != null && b.isNotEmpty) return b;
    return 'Main HQ';
  }

  String get departmentName {
    final dept = roleDetails?['department']?.toString() ??
        roleDetails?['department_name']?.toString();
    if (dept != null &&
        dept.trim().isNotEmpty &&
        dept.trim().toLowerCase() != 'general' &&
        dept.trim().toLowerCase() != 'department') {
      return dept.trim();
    }
    if (flatMappings.isNotEmpty) {
      final uType = flatMappings.first.unitType.trim();
      if (uType.isNotEmpty &&
          uType.toLowerCase() != 'general' &&
          uType.toLowerCase() != 'desk' &&
          uType.toLowerCase() != 'cabin' &&
          uType.toLowerCase() != 'department') {
        return uType;
      }
    }
    return 'Administration';
  }

  String get floorWing {
    final fw = roleDetails?['floor_wing']?.toString();
    if (fw != null && fw.trim().isNotEmpty) return fw.trim();
    final fl = roleDetails?['floor']?.toString() ??
        roleDetails?['floor_number']?.toString();
    if (fl != null && fl.trim().isNotEmpty) {
      final s = fl.trim().toLowerCase().replaceAll('floor', '').trim();
      final suffix = s == '1' ? 'st' : (s == '2' ? 'nd' : (s == '3' ? 'rd' : 'th'));
      return '$s$suffix Floor';
    }
    return 'Main HQ';
  }

  String get extensionNumber =>
      roleDetails?['extension']?.toString() ??
      roleDetails?['ext']?.toString() ??
      '';

  String get reportsToName =>
      roleDetails?['reports_to_name']?.toString() ??
      roleDetails?['manager_name']?.toString() ??
      '';

  String get reportsToDesignation =>
      roleDetails?['reports_to_designation']?.toString() ??
      roleDetails?['manager_designation']?.toString() ??
      '';

  String get delegatedToName =>
      roleDetails?['delegated_to_name']?.toString() ??
      roleDetails?['delegatee_name']?.toString() ??
      '';

  String get delegatedToDesignation =>
      roleDetails?['delegated_to_designation']?.toString() ??
      '';

  bool get canManageVisitors => hasPermission('canManageVisitors');
  bool get canManageServiceBookings => hasPermission('canManageServiceBookings');
  bool get canManagePayments => hasPermission('canManagePayments');
  bool get canManageNotices => hasPermission('canManageNotices');
  bool get canManageMembers => hasPermission('canManageMembers');
  bool get canManageUsers => hasPermission('canManageUsers');
  bool get canManageDomesticStaff => hasPermission('canManageDomesticStaff');
  bool get canManageVehicleTracking => hasPermission('canManageVehicleTracking');
  bool get canManageFormsPolicies => hasPermission('canManageFormsPolicies');
  bool get canManageFeedback => hasPermission('canManageFeedback');
  bool get canManagePolling => hasPermission('canManagePolling');
  bool get canDelegate => hasPermission('canDelegate');
  bool get canIssuePasses => canManageVisitors;
  bool get isActive {
    if (roleDetails != null) {
      if (roleDetails!['is_active'] == false) return false;
      final duty = roleDetails!['duty_status']?.toString().toLowerCase();
      if (duty == 'inactive' || duty == 'off-duty' || duty == 'offline') return false;
    }
    return true;
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    var mappings = <FlatMapping>[];
    if (json['user_flat_mapping'] != null && json['user_flat_mapping'] is List) {
      mappings = (json['user_flat_mapping'] as List).map((m) => FlatMapping.fromJson(m)).toList();
    } else if (json['flat_mappings'] != null && json['flat_mappings'] is List) {
      mappings = (json['flat_mappings'] as List).map((m) => FlatMapping.fromJson(m)).toList();
    }

    final parsedPermissions = <String, bool>{};
    final permsRaw = json['permissions'] ?? json['role_permissions'];
    if (permsRaw is Map) {
      permsRaw.forEach((k, v) {
        parsedPermissions[k.toString()] = v == true;
      });
    }

    return UserModel(
      userId: json['user_id'] != null 
          ? (json['user_id'] is int ? json['user_id'] as int : int.tryParse(json['user_id'].toString()) ?? 0)
          : (json['id'] != null ? (json['id'] is int ? json['id'] as int : int.tryParse(json['id'].toString()) ?? 0) : 0),
      fullName: json['full_name']?.toString() ?? '',
      systemRole: json['system_role']?.toString(),
      primaryRole: json['primary_role']?.toString() ?? 'resident',
      secondaryRole: json['secondary_role']?.toString(),
      accountType: json['account_type']?.toString() ?? 'app',
      societyId: json['society_id'] is int
          ? json['society_id'] as int
          : int.tryParse(json['society_id']?.toString() ?? ''),
      emailId: json['email_id']?.toString(),
      mobileNumber: json['mobile_number']?.toString(),
      gender: json['gender']?.toString(),
      profilePictureUrl: json['profile_picture_url']?.toString(),
      societyName: json['society_name']?.toString(),
      flatMappings: mappings,
      allottedProperties: (json['allotted_properties'] is List)
          ? (json['allotted_properties'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : const [],
      permissions: parsedPermissions,
      roleScope: json['role_scope']?.toString() ?? json['scope']?.toString(),
      rolePower: json['role_power'] is int
          ? json['role_power'] as int
          : int.tryParse(json['role_power']?.toString() ?? json['power']?.toString() ?? ''),
      propertyType: json['property_type']?.toString() ?? json['property_profile']?.toString(),
      propertyStatus: json['property_status']?.toString() ??
          (json['society'] is Map ? json['society']['property_status']?.toString() : null),
      roleDetails: json['role_details'] is Map
          ? Map<String, dynamic>.from(json['role_details'] as Map)
          : (json['role_details'] is String && (json['role_details'] as String).isNotEmpty
              ? () {
                  try {
                    final dec = jsonDecode(json['role_details'] as String);
                    return dec is Map ? Map<String, dynamic>.from(dec) : null;
                  } catch (_) {
                    return null;
                  }
                }()
              : null),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'full_name': fullName,
      'system_role': systemRole,
      'primary_role': primaryRole,
      'secondary_role': secondaryRole,
      'account_type': accountType,
      'society_id': societyId,
      'email_id': emailId,
      'mobile_number': mobileNumber,
      'gender': gender,
      'profile_picture_url': profilePictureUrl,
      'society_name': societyName,
      'user_flat_mapping': flatMappings.map((m) => m.toJson()).toList(),
      'permissions': permissions,
      'role_scope': roleScope,
      'role_power': rolePower,
      'property_type': propertyType,
      'property_status': propertyStatus,
      'role_details': roleDetails,
    };
  }

  UserModel copyWith({
    int? userId,
    String? fullName,
    String? systemRole,
    String? primaryRole,
    String? secondaryRole,
    String? accountType,
    int? societyId,
    String? emailId,
    String? mobileNumber,
    String? gender,
    String? profilePictureUrl,
    String? societyName,
    List<FlatMapping>? flatMappings,
    Map<String, bool>? permissions,
    String? roleScope,
    int? rolePower,
    String? propertyType,
  }) {
    return UserModel(
      userId: userId ?? this.userId,
      fullName: fullName ?? this.fullName,
      systemRole: systemRole ?? this.systemRole,
      primaryRole: primaryRole ?? this.primaryRole,
      secondaryRole: secondaryRole ?? this.secondaryRole,
      accountType: accountType ?? this.accountType,
      societyId: societyId ?? this.societyId,
      emailId: emailId ?? this.emailId,
      mobileNumber: mobileNumber ?? this.mobileNumber,
      gender: gender ?? this.gender,
      profilePictureUrl: profilePictureUrl ?? this.profilePictureUrl,
      societyName: societyName ?? this.societyName,
      flatMappings: flatMappings ?? this.flatMappings,
      permissions: permissions ?? this.permissions,
      roleScope: roleScope ?? this.roleScope,
      rolePower: rolePower ?? this.rolePower,
      propertyType: propertyType ?? this.propertyType,
    );
  }
}