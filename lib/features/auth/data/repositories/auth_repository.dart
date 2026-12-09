import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import '../../../../core/config/env_config.dart';
import '../models/auth_response.dart';
import '../models/invite_token_info.dart';
import '../models/user_model.dart';

/// Repository responsible for authentication, OTP verification, and user onboarding.
/// Communicates with the backend API via a secure Dio instance.
class AuthRepository {
  final Dio dio;

  AuthRepository({required this.dio});

  /// Resolves invite token details to pre-fill registration.
  Future<InviteTokenInfo> getInviteTokenInfo(String token) async {
    try {
      final response = await dio.get(EnvConfig.inviteTokenInfo(token));
      final data = _ensureMap(response.data);
      if (data['success'] == true) {
        return InviteTokenInfo.fromJson(data);
      }
      throw Exception(data['message'] ?? 'Invalid or expired invite token');
    } on DioException catch (e) {
      throw _parseError(e, 'Failed to resolve invite token');
    }
  }

  /// Checks whether an active onboarding invite exists for the given mobile number.
  Future<InviteTokenInfo?> checkPendingInviteByPhone(String mobile) async {
    try {
      final cleanMobile = mobile.replaceAll(RegExp(r'\D'), '');
      final formatted = cleanMobile.length >= 10
          ? cleanMobile.substring(cleanMobile.length - 10)
          : cleanMobile;
      if (formatted.length != 10) return null;

      final response = await dio.get(EnvConfig.inviteLookupByPhone(formatted));
      final data = _ensureMap(response.data);
      if (data['success'] == true && data['has_invite'] == true) {
        return InviteTokenInfo.fromJson(data);
      }
      return null;
    } on DioException catch (_) {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Initiates an OTP login request.
  Future<bool> initiateLogin(String mobile) async {
    try {
      final response = await dio.post(
        EnvConfig.loginInitiate,
        data: {'mobile': mobile},
      );

      final data = _ensureMap(response.data);
      return response.statusCode == 200 && data['status'] == 'success';
    } on DioException catch (e) {
      throw _parseError(e, 'Failed to initiate login.');
    }
  }

  /// Verifies the OTP.
  /// Intercepts 401 errors to check for 'REGISTRATION_REQUIRED' business signals.
  Future<AuthResponse> verifyOtp(String mobile, String otp) async {
    try {
      final response = await dio.post(
        EnvConfig.loginVerify,
        data: {'mobile': mobile, 'otp': otp},
      );

      final data = _ensureMap(response.data);
      if (data['status'] == 'account_disabled') {
        throw AccountDisabledException(
          societyId: data['society_id'] is int
              ? data['society_id'] as int
              : int.tryParse(data['society_id']?.toString() ?? ''),
          societyName: data['society_name']?.toString(),
          fullName: data['full_name']?.toString(),
          message: data['message']?.toString(),
        );
      }
      if (data['status'] == 'registration_required' || data['is_new_user'] == true) {
        throw Exception('REGISTRATION_REQUIRED');
      }

      if (data['status'] == 'success') {
        return AuthResponse.fromJson(data);
      } else if (data['status'] == 'pending_approval') {
        throw Exception('PENDING_APPROVAL');
      }

      final message = data['message'] ?? 'Invalid verification response';
      throw Exception(message);
    } on DioException catch (e) {
      if (e.response?.statusCode == 403) {
        final data = _ensureMap(e.response?.data);
        if (data.isNotEmpty && data['status'] == 'account_disabled') {
          throw AccountDisabledException(
            societyId: data['society_id'] is int
                ? data['society_id'] as int
                : int.tryParse(data['society_id']?.toString() ?? ''),
            societyName: data['society_name']?.toString(),
            fullName: data['full_name']?.toString(),
            message: data['message']?.toString(),
          );
        }
      }
      // Logic to handle 401 as a registration signal rather than a network failure
      if (e.response?.statusCode == 401) {
        final data = _ensureMap(e.response?.data);
        if (data.isNotEmpty && (data['status'] == 'registration_required' || data['is_new_user'] == true)) {
          throw Exception('REGISTRATION_REQUIRED');
        }
      }
      
      throw _parseError(e, 'Invalid OTP or session expired.');
    }
  }

  /// Submits a request for a fresh invite link or account reactivation.
  Future<Map<String, dynamic>> requestNewInvite({
    required String mobile,
    int? societyId,
    required String requestType,
    String? fullName,
    String? reasonNote,
  }) async {
    try {
      final response = await dio.post(
        EnvConfig.requestNewInvite,
        data: {
          'mobile': mobile,
          'society_id': ?societyId,
          'request_type': requestType,
          if (fullName != null && fullName.trim().isNotEmpty) 'full_name': fullName.trim(),
          if (reasonNote != null && reasonNote.trim().isNotEmpty) 'reason_note': reasonNote.trim(),
        },
      );
      return _ensureMap(response.data);
    } on DioException catch (e) {
      throw _parseError(e, 'Failed to submit invite request.');
    }
  }

  /// Checks the user's approval status
  Future<String> checkStatus(String mobile) async {
    try {
      final response = await dio.post(
        EnvConfig.loginStatus,
        data: {'mobile': mobile},
      );

      final data = _ensureMap(response.data);
      if (data['success'] == true && data['status'] != null) {
        return data['status'] as String;
      }
      throw Exception('Failed to check status');
    } on DioException catch (e) {
      throw _parseError(e, 'Unable to check status');
    }
  }

  /// Completes the onboarding process for new users.
  Future<AuthResponse> registerUser({
    required String mobile,
    required String fullName,
    required String email,
    required String gender,
    required String society,
    required String tower,
    required String floor,
    required String flat,
    required String role,
    dynamic profilePicture,
    String? inviteToken,
    String? otp,
  }) async {
    try {
      final mapData = <String, dynamic>{
        'mobile_number': mobile,
        'full_name': fullName,
        'email_id': email,
        'gender': gender,
        'society_id': society,
        'tower_id': tower,
        'floor_id': floor,
        'flat_id': flat,
        'ownership_type': role,
      };

      if (inviteToken != null && inviteToken.trim().isNotEmpty) {
        mapData['invite_token'] = inviteToken.trim();
      }
      if (otp != null && otp.trim().isNotEmpty) {
        mapData['otp'] = otp.trim();
      }

      final formData = FormData.fromMap(mapData);

      if (profilePicture != null) {
        if (profilePicture is String) {
          formData.files.add(MapEntry(
            'profile_picture',
            await MultipartFile.fromFile(profilePicture),
          ));
        } else if (profilePicture is File) {
          if (profilePicture.existsSync()) {
            formData.files.add(MapEntry(
              'profile_picture',
              await MultipartFile.fromFile(
                profilePicture.path,
                filename: profilePicture.path.split('/').last,
              ),
            ));
          } else {
            throw Exception('Selected profile picture could not be found on your device. Please pick the image again.');
          }
        }
      }

      final response = await dio.post(
        EnvConfig.register,
        data: formData,
      );

      final data = _ensureMap(response.data);
      
      if (data['status'] == 'success') {
        return AuthResponse.fromJson(data);
      } else if (data['status'] == 'pending_approval') {
        throw Exception('PENDING_APPROVAL');
      }

      final message = data['message'] ?? 'Registration failed.';
      throw Exception(message);
    } on DioException catch (e) {
      throw _parseError(e, 'Registration request failed.');
    }
  }

  /// Uploads a profile picture to the backend.
  Future<String> uploadProfilePicture(dynamic file, {String? token}) async {
    try {
      final String filePath = file.path;
      final formData = FormData.fromMap({
        'profile_picture': await MultipartFile.fromFile(filePath),
      });

      // Assuming the token is injected via an interceptor
      final options = token != null 
          ? Options(headers: {'Authorization': 'Bearer $token'}) 
          : null;

      final response = await dio.post(
        '${EnvConfig.baseUrl}/app-api/users/upload-profile-picture',
        data: formData,
        options: options,
      );

      final data = _ensureMap(response.data);
      if (data['success'] == true && data['profile_picture_url'] != null) {
        return data['profile_picture_url'];
      }
      
      throw Exception('Failed to get profile picture URL');
    } on DioException catch (e) {
      throw _parseError(e, 'Failed to upload profile picture.');
    }
  }

  /// Fetches the latest user profile from the backend
  Future<UserModel> fetchProfile() async {
    try {
      final response = await dio.get(EnvConfig.usersMe);
      final data = _ensureMap(response.data);
      
      if (data['success'] == true && data['user'] != null) {
        final Map<String, dynamic> userData = Map<String, dynamic>.from(_ensureMap(data['user']));
        
        // The /users/me endpoint returns flat_mappings and society at the root level
        if (data.containsKey('flat_mappings')) {
          userData['flat_mappings'] = data['flat_mappings'];
        }
        if (data.containsKey('society') && data['society'] != null) {
          final societyData = _ensureMap(data['society']);
          if (societyData.containsKey('society_name')) {
            userData['society_name'] = societyData['society_name'];
          }
        }
        
        return UserModel.fromJson(userData);
      }
      
      throw Exception(data['message'] ?? 'Failed to fetch profile');
    } on DioException catch (e) {
      throw _parseError(e, 'Failed to fetch profile.');
    }
  }

  /// Updates the user's profile information
  Future<AuthResponse> updateProfile({
    required String fullName,
    required String email,
    required String mobile,
    String? token,
  }) async {
    try {
      final options = token != null 
          ? Options(headers: {'Authorization': 'Bearer $token'}) 
          : null;

      final response = await dio.put(
        '${EnvConfig.baseUrl}/app-api/users/me/update',
        data: {
          'full_name': fullName,
          'email_id': email,
          'mobile_number': mobile,
        },
        options: options,
      );

      final data = _ensureMap(response.data);
      if (data['success'] == true && data['user'] != null) {
        // We can create an AuthResponse from the user data or at least return the user part
        // Since AuthResponse needs user and society, let's just return what we have mapped
        return AuthResponse.fromJson({
          'status': 'success',
          'user': data['user'],
        });
      }
      
      throw Exception(data['message'] ?? 'Failed to update profile');
    } on DioException catch (e) {
      throw _parseError(e, 'Failed to update profile.');
    }
  }

  /// Inform the backend that the session is terminating
  Future<void> logout(int? userId, String? systemRole, String? primaryRole) async {
    try {
      await dio.post(
        EnvConfig.logout,
        data: {
          'user_id': userId,
          'system_role': systemRole,
          'primary_role': primaryRole,
        },
      );
    } catch (_) {
      // Ignore network errors during logout, we will clear session locally anyway
    }
  }

  /// Updates or clears the FCM token for push notifications
  Future<void> updateFcmToken(String? fcmToken) async {
    try {
      await dio.put(
        '${EnvConfig.baseUrl}/app-api/users/me/fcm-token',
        data: {
          'fcm_token': fcmToken,
        },
      );
    } catch (e) {
      // Ignore network errors for token update to not block app flow
    }
  }

  /// Changes the user's password
  Future<void> changePassword(String currentPassword, String newPassword) async {
    try {
      final response = await dio.put(
        '${EnvConfig.baseUrl}/app-api/users/me/change-password',
        data: {
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
      );
      final data = _ensureMap(response.data);
      if (data['success'] != true) {
        throw Exception(data['message'] ?? 'Failed to change password');
      }
    } on DioException catch (e) {
      throw _parseError(e, 'Failed to change password.');
    }
  }

  /// Soft deletes the user's account
  Future<void> deleteAccount() async {
    try {
      final response = await dio.delete(
        '${EnvConfig.baseUrl}/app-api/users/me/delete-account',
      );
      final data = _ensureMap(response.data);
      if (data['success'] != true) {
        throw Exception(data['message'] ?? 'Failed to delete account');
      }
    } on DioException catch (e) {
      throw _parseError(e, 'Failed to delete account.');
    }
  }

  /// Safely converts response data into a Map, even if it arrived as a String or List.
  Map<String, dynamic> _ensureMap(dynamic data) {
    if (data == null) return {};
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String && data.isNotEmpty) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return {};
  }

  /// Centralized error parser to handle Dio exceptions consistently.
  Exception _parseError(DioException e, String defaultMessage) {
    final data = _ensureMap(e.response?.data);
    final message = data['message'] ?? e.message;
    return Exception(message ?? defaultMessage);
  }
}

class AccountDisabledException implements Exception {
  final int? societyId;
  final String? societyName;
  final String? fullName;
  final String? message;

  const AccountDisabledException({
    this.societyId,
    this.societyName,
    this.fullName,
    this.message,
  });

  @override
  String toString() =>
      message ?? 'Your account is currently disabled.';
}