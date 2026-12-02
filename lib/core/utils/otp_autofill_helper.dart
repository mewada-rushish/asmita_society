import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:smart_auth/smart_auth.dart';

/// Listens for incoming SMS OTPs on Android via Google's SMS User Consent
/// and SMS Retriever APIs (no READ_SMS permission required).
class OtpAutofillHelper {
  final SmartAuth _smartAuth = SmartAuth.instance;
  bool _disposed = false;

  Future<void> listenForOtp({
    required void Function(String code) onCodeReceived,
    int codeLength = 6,
  }) async {
    if (kIsWeb || !Platform.isAndroid || _disposed) return;

    try {
      final res = await _smartAuth.getSmsWithUserConsentApi();
      if (_disposed) return;
      final code = _extractCode(res.data?.code ?? res.data?.sms, codeLength);
      if (code != null) {
        onCodeReceived(code);
        return;
      }
    } catch (_) {}

    if (_disposed) return;
    try {
      final res = await _smartAuth.getSmsWithRetrieverApi();
      if (_disposed) return;
      final code = _extractCode(res.data?.code ?? res.data?.sms, codeLength);
      if (code != null) {
        onCodeReceived(code);
      }
    } catch (_) {}
  }

  String? _extractCode(String? raw, int codeLength) {
    if (raw == null || raw.isEmpty) return null;
    final exactMatch = RegExp('\\b(\\d{$codeLength})\\b').firstMatch(raw);
    if (exactMatch != null) return exactMatch.group(1);
    final anyMatch = RegExp(r'\b(\d{4,6})\b').firstMatch(raw);
    return anyMatch?.group(1);
  }

  void dispose() {
    _disposed = true;
    if (!kIsWeb && Platform.isAndroid) {
      _smartAuth.removeUserConsentApiListener();
      _smartAuth.removeSmsRetrieverApiListener();
    }
  }
}
