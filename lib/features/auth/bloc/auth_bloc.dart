import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../data/repositories/auth_repository.dart';
import '../../../core/config/env_config.dart';
import '../../../core/security/secure_storage_service.dart';
import '../../../core/services/permission_manager_service.dart';
import 'auth_event.dart';
import 'auth_state.dart';
import '../data/models/auth_response.dart';
import '../data/models/user_model.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository authRepository;
  final SecureStorageService secureStorage;

  AuthBloc({
    required this.authRepository,
    required this.secureStorage,
  }) : super(AuthInitial()) {
    on<AuthCheckRequested>(_onAuthCheckRequested);
    on<AuthCheckStatusRequested>(_onCheckStatusRequested);
    on<AuthInitiateRequested>(_onInitiateRequested);
    on<AuthVerifyRequested>(_onVerifyRequested);
    on<AuthRegisterRequested>(_onRegisterRequested);
    on<AuthUpdateProfileRequested>(_onUpdateProfileRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
    on<AuthRefreshProfileRequested>(_onRefreshProfileRequested);
  }

  Future<void> _onAuthCheckRequested(
    AuthCheckRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      final token = await secureStorage.getToken();
      
      if (token != null && token.isNotEmpty) {
        final profileJsonStr = await secureStorage.read(key: 'user_profile');
        final cachedRole = await secureStorage.getUserRole() ?? 'resident';
        UserModel sessionUser;
        if (profileJsonStr != null) {
          final profileJson = jsonDecode(profileJsonStr);
          sessionUser = UserModel.fromJson(profileJson);
        } else {
          final cachedUserId = await secureStorage.getUserId() ?? 0;
          final cachedUserName = await secureStorage.getUserName() ?? 'AsmitA User';
          
          sessionUser = UserModel(
            userId: cachedUserId, 
            fullName: cachedUserName, 
            primaryRole: cachedRole, 
            accountType: 'app',
          );
        }
        
        emit(AuthAuthenticated(user: sessionUser, sessionRole: cachedRole));
        final fcmToken = await secureStorage.read(key: 'fcm_token');
        if (fcmToken != null && fcmToken.isNotEmpty) {
          authRepository.updateFcmToken(fcmToken).catchError((_) {});
        }
      } else {
        final hasOnboarded = await secureStorage.read(key: 'has_seen_onboarding') == 'true';
        if (hasOnboarded) {
          emit(AuthUnauthenticated());
        } else {
          emit(AuthNeedsOnboarding());
        }
      }
    } catch (e) {
      emit(AuthUnauthenticated());
    }
  }

  Future<void> _onCheckStatusRequested(
    AuthCheckStatusRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      final status = await authRepository.checkStatus(event.mobile);
      if (status == 'APPROVED') {
        emit(AuthApprovedNeedsLogin());
      } else {
        emit(AuthPendingApproval());
      }
    } catch (e) {
      emit(AuthError(message: _formatException(e)));
    }
  }

  Future<void> _onInitiateRequested(
    AuthInitiateRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      final success = await authRepository.initiateLogin(event.mobile);
      if (success) {
        emit(AuthOtpSent(mobile: event.mobile));
      } else {
        emit(const AuthError(message: 'Failed to initiate OTP.'));
      }
    } catch (e) {
      emit(AuthError(message: _formatException(e)));
    }
  }

  Future<void> _onVerifyRequested(
    AuthVerifyRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      final response = await authRepository.verifyOtp(event.mobile, event.otp);
      await _emitAuthenticated(response, emit);
    } on AccountDisabledException catch (e) {
      emit(
        AuthAccountDisabled(
          mobile: event.mobile,
          societyId: e.societyId,
          societyName: e.societyName,
          fullName: e.fullName,
          message: e.message,
        ),
      );
    } catch (e) {
      final errorMsg = e.toString();
      if (errorMsg.contains('REGISTRATION_REQUIRED')) {
        emit(AuthRegistrationRequired(mobile: event.mobile));
      } else if (errorMsg.contains('PENDING_APPROVAL')) {
        emit(AuthPendingApproval());
      } else {
        emit(AuthError(message: _formatException(e)));
      }
    }
  }

  Future<void> _onRegisterRequested(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    try {
      var response = await authRepository.registerUser(
        mobile: event.mobile,
        fullName: event.fullName,
        email: event.email,
        gender: event.gender,
        society: event.society,
        tower: event.tower,
        floor: event.floor,
        flat: event.flat,
        role: event.role,
        profilePicture: event.profilePicture,
        inviteToken: event.inviteToken,
        otp: event.otp,
      );
      
      // Save token if available (e.g. for pre-approved users)
      if (response.token.isNotEmpty) {
        await secureStorage.saveToken(response.token);
      }
      
      await _emitAuthenticated(response, emit);
    } catch (e) {
      final errorMsg = e.toString();
      if (errorMsg.contains('PENDING_APPROVAL')) {
        emit(AuthPendingApproval());
      } else {
        emit(AuthError(message: _formatException(e)));
      }
    }
  }

  Future<void> _onUpdateProfileRequested(
    AuthUpdateProfileRequested event,
    Emitter<AuthState> emit,
  ) async {
    final currentState = state;
    if (currentState is! AuthAuthenticated) return;
    
    emit(AuthLoading());
    try {
      final token = await secureStorage.getToken();
      final response = await authRepository.updateProfile(
        fullName: event.fullName,
        email: event.email,
        mobile: event.mobile,
        token: token,
      );
      
      if (response.data != null) {
        // We only get updated user data, keep existing token
        final updatedResponse = AuthResponse(
          status: 'success',
          token: token ?? '',
          data: response.data,
        );
        await _emitAuthenticated(updatedResponse, emit);
      } else {
        emit(const AuthError(message: 'Invalid update payload.'));
        emit(currentState);
      }
    } catch (e) {
      // Revert to old state
      emit(AuthError(message: _formatException(e)));
      emit(currentState);
    }
  }

  Future<void> _onRefreshProfileRequested(
    AuthRefreshProfileRequested event,
    Emitter<AuthState> emit,
  ) async {
    final currentState = state;
    if (currentState is! AuthAuthenticated) return;

    try {
      final previousUrl = currentState.user.profilePictureUrl?.trim();
      final updatedUser = await authRepository.fetchProfile();
      final updatedUrl = updatedUser.profilePictureUrl?.trim();

      if (previousUrl != null &&
          previousUrl.isNotEmpty &&
          previousUrl != updatedUrl) {
        final resolvedPrev = (previousUrl.startsWith('http://') ||
                previousUrl.startsWith('https://'))
            ? previousUrl
            : '${EnvConfig.baseUrl}${previousUrl.startsWith('/') ? '' : '/'}$previousUrl';
        await CachedNetworkImage.evictFromCache(resolvedPrev);
      }

      // Update secure storage
      await secureStorage.write(key: 'user_profile', value: jsonEncode(updatedUser.toJson()));
      await secureStorage.saveUserRole(updatedUser.primaryRole);

      emit(AuthAuthenticated(user: updatedUser, sessionRole: updatedUser.primaryRole));
    } catch (e) {
      // If refresh fails, we silently fail and keep current state
      // (or log it via a logger)
    }
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());

    try {
      final userId = await secureStorage.getUserId();
      final role = await secureStorage.getUserRole();

      // Run backend & FCM cleanup in parallel with a strict 2s ceiling so logout never stalls
      await Future.wait([
        authRepository.updateFcmToken(null).catchError((_) {}),
        authRepository.logout(userId, null, role).catchError((_) {}),
        FirebaseMessaging.instance.deleteToken().catchError((_) {}),
      ]).timeout(const Duration(seconds: 2), onTimeout: () => const []);
    } catch (_) {
      // Best-effort remote cleanup; always clear local session below
    } finally {
      // Clear stored credentials and cached token
      await secureStorage.clearSession();
      await secureStorage.delete(key: 'fcm_token');
      PermissionManagerService.resetSession();
      emit(AuthUnauthenticated());
    }
  }

  Future<void> _emitAuthenticated(AuthResponse response, Emitter<AuthState> emit) async {
    if (response.token.isNotEmpty && response.data != null) {
      await secureStorage.saveToken(response.token);
      await secureStorage.saveUserRole(response.role);
      await secureStorage.saveUserId(response.data!.userId);
      await secureStorage.saveUserName(response.data!.fullName);
      if (response.data!.societyId != null) {
        await secureStorage.saveSocietyId(response.data!.societyId!);
      }
      await secureStorage.write(key: 'user_profile', value: jsonEncode(response.data!.toJson()));
      emit(AuthAuthenticated(user: response.data!, sessionRole: response.role));
      final fcmToken = await secureStorage.read(key: 'fcm_token');
      if (fcmToken != null && fcmToken.isNotEmpty) {
        authRepository.updateFcmToken(fcmToken).catchError((_) {});
      }
    } else {
      emit(const AuthError(message: 'Invalid session payload.'));
    }
  }

  String _formatException(Object e) => e.toString().replaceFirst('Exception: ', '');
}