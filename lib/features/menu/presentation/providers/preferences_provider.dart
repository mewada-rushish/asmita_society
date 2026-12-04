import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/preferences_repository.dart';
import '../../data/models/user_preferences_model.dart';
import 'package:asmita_society/core/network/dio_client.dart';
import 'package:asmita_society/core/security/secure_storage_service.dart';

final preferencesRepositoryProvider = Provider<PreferencesRepository>((ref) {
  return PreferencesRepository(
    dio: AsmitaDioClient(SecureStorageService()).dio,
  );
});

final preferencesProvider = AsyncNotifierProvider<PreferencesNotifier, UserPreferencesModel?>(() {
  return PreferencesNotifier();
});

class PreferencesNotifier extends AsyncNotifier<UserPreferencesModel?> {
  PreferencesRepository get _repository => ref.read(preferencesRepositoryProvider);
  final SecureStorageService _secureStorage = SecureStorageService();

  @override
  FutureOr<UserPreferencesModel?> build() {
    // 1. Synchronously load cached settings from Hive/memory so Settings opens instantly
    final initial = _repository.getInitialPreferences();

    // 2. Asynchronously sync fresh preferences from remote in the background
    unawaited(_syncRemotePreferences());

    return initial;
  }

  Future<void> _syncRemotePreferences() async {
    try {
      final prefs = await _repository.getPreferences();
      if (prefs != null) {
        final current = state.value ?? _repository.getInitialPreferences();
        final merged = UserPreferencesModel(
          id: prefs.id,
          pushNotifications: prefs.pushNotifications,
          emailAlerts: prefs.emailAlerts,
          language: prefs.language,
          appTheme: prefs.appTheme,
          biometricLogin: prefs.biometricLogin,
          approvalSound: current.approvalSound,
          notificationSound: current.notificationSound,
        );
        _repository.saveToLocalCache(merged);
        state = AsyncValue.data(merged);
      }
    } catch (e) {
      debugPrint('Background preferences sync error: $e');
    }
  }

  Future<void> fetchPreferences() async {
    state = const AsyncValue.loading();
    try {
      final prefs = await _repository.getPreferences();
      final localApprovalSound = await _secureStorage.getApprovalSound();
      final localNotifSound = await _secureStorage.getNotificationSound();
      state = AsyncValue.data(
        UserPreferencesModel(
          id: prefs?.id ?? 0,
          pushNotifications: prefs?.pushNotifications ?? true,
          emailAlerts: prefs?.emailAlerts ?? false,
          language: prefs?.language ?? 'English',
          appTheme: prefs?.appTheme ?? 'System Default',
          biometricLogin: prefs?.biometricLogin ?? false,
          approvalSound: localApprovalSound,
          notificationSound: localNotifSound,
        ),
      );
    } catch (e, stackTrace) {
      state = AsyncValue.error(e, stackTrace);
    }
  }

  Future<bool> updatePreference({
    bool? pushNotifications,
    bool? emailAlerts,
    String? language,
    String? appTheme,
    bool? biometricLogin,
    String? approvalSound,
    String? notificationSound,
  }) async {
    final current = state.value;
    if (current == null) return false;

    final updated = UserPreferencesModel(
      id: current.id,
      pushNotifications: pushNotifications ?? current.pushNotifications,
      emailAlerts: emailAlerts ?? current.emailAlerts,
      language: language ?? current.language,
      appTheme: appTheme ?? current.appTheme,
      biometricLogin: biometricLogin ?? current.biometricLogin,
      approvalSound: approvalSound ?? current.approvalSound,
      notificationSound: notificationSound ?? current.notificationSound,
    );

    // Instant Optimistic UI Update + synchronous local cache before disk/network I/O
    state = AsyncValue.data(updated);
    _repository.saveToLocalCache(updated);

    final success = await _repository.updatePreferences({
      'push_notifications': updated.pushNotifications,
      'email_alerts': updated.emailAlerts,
      'language': updated.language,
      'app_theme': updated.appTheme,
      'biometric_login': updated.biometricLogin,
      'approval_sound': updated.approvalSound,
      'notification_sound': updated.notificationSound,
    });

    if (!success) {
      // Keep optimistic preference stored locally
    }
    return true;
  }
}
