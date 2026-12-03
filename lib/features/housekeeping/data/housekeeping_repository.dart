import 'package:dio/dio.dart';

import '../../../../core/di/injection_container.dart' as di;
import '../../../../core/network/dio_client.dart';

class HousekeepingScanResult {
  final bool ok;
  final String state; // STARTED, RESUME, ALREADY_IN_PROGRESS, ALREADY_COMPLETED, ERROR
  final String message;
  final Map<String, dynamic>? job;
  final Map<String, dynamic>? log;

  const HousekeepingScanResult({
    required this.ok,
    required this.state,
    required this.message,
    this.job,
    this.log,
  });
}

class HousekeepingRepository {
  Dio get _dio => di.sl<AsmitaDioClient>().dio;

  Future<Map<String, dynamic>> getMyJobs({int? propertyId}) async {
    final res = await _dio.get(
      '/app-api/housekeeping/my-jobs',
      queryParameters: {
        'property_id': ?propertyId,
      },
    );
    final data = res.data is Map ? Map<String, dynamic>.from(res.data) : <String, dynamic>{};
    return data;
  }

  Future<HousekeepingScanResult> scanJobQr(
    String qrCode, {
    int? propertyId,
  }) async {
    try {
      final res = await _dio.post(
        '/app-api/housekeeping/scan',
        data: {
          'qr_code': qrCode.trim(),
          'property_id': ?propertyId,
        },
      );
      final data = res.data is Map ? Map<String, dynamic>.from(res.data) : <String, dynamic>{};
      return HousekeepingScanResult(
        ok: data['success'] == true,
        state: (data['state'] ?? 'STARTED').toString(),
        message: (data['message'] ?? '').toString(),
        job: data['job'] is Map ? Map<String, dynamic>.from(data['job']) : null,
        log: data['log'] is Map ? Map<String, dynamic>.from(data['log']) : null,
      );
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map) {
        final map = Map<String, dynamic>.from(data);
        return HousekeepingScanResult(
          ok: false,
          state: (map['code'] ?? 'ERROR').toString(),
          message: (map['message'] ?? 'Failed to scan QR code.').toString(),
          job: map['job'] is Map ? Map<String, dynamic>.from(map['job']) : null,
          log: map['log'] is Map ? Map<String, dynamic>.from(map['log']) : null,
        );
      }
      return HousekeepingScanResult(
        ok: false,
        state: 'ERROR',
        message: e.message ?? 'Network error while scanning QR.',
      );
    }
  }

  Future<Map<String, dynamic>> completeJobLog({
    required String logId,
    required List<Map<String, dynamic>> proofs,
    String? notes,
  }) async {
    final res = await _dio.post(
      '/app-api/housekeeping/logs/$logId/complete',
      data: {
        'proofs': proofs,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return res.data is Map ? Map<String, dynamic>.from(res.data) : <String, dynamic>{};
  }

  Future<String?> uploadSelfTaskProof(String photoBase64) async {
    final res = await _dio.post(
      '/app-api/housekeeping/self-tasks/proof',
      data: {'photo_base64': photoBase64},
    );
    if (res.data is Map) {
      return res.data['photo_url']?.toString();
    }
    return null;
  }
}
