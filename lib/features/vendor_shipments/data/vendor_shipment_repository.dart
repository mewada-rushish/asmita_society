import 'package:dio/dio.dart';
import '../../../core/config/env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/security/secure_storage_service.dart';

class VendorShipmentRepository {
  final Dio _dio;

  VendorShipmentRepository({Dio? dio})
      : _dio = dio ?? AsmitaDioClient(SecureStorageService()).dio;

  Future<List<Map<String, dynamic>>> fetchShipments({
    int? societyId,
    String status = 'ALL',
    String? search,
  }) async {
    final res = await _dio.get(
      EnvConfig.vendorShipments,
      queryParameters: {
        'society_id': ?societyId,
        'status': status,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      },
    );
    final data = res.data;
    if (data is Map && data['data'] is List) {
      return (data['data'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  }

  Future<Map<String, dynamic>> checkInShipment({
    required int societyId,
    String? vendorName,
    String? driverName,
    String? driverPhone,
    required String vehicleNumber,
    String? vehiclePhotoUrl,
    String? driverPhotoUrl,
    required String materialType,
    required double quantityValue,
    required String quantityUnit,
    required String photoBeforeUnloadingUrl,
    String? challanPoNumber,
    String? challanPhotoUrl,
    String? notes,
  }) async {
    final res = await _dio.post(
      EnvConfig.vendorShipmentCheckIn,
      data: {
        'society_id': societyId,
        if (vendorName != null && vendorName.trim().isNotEmpty)
          'vendor_name': vendorName.trim(),
        if (driverName != null && driverName.trim().isNotEmpty)
          'driver_name': driverName.trim(),
        if (driverPhone != null && driverPhone.trim().isNotEmpty)
          'driver_phone': driverPhone.trim(),
        'vehicle_number': vehicleNumber.trim().toUpperCase(),
        if (vehiclePhotoUrl != null && vehiclePhotoUrl.trim().isNotEmpty)
          'vehicle_photo_url': vehiclePhotoUrl.trim(),
        if (driverPhotoUrl != null && driverPhotoUrl.trim().isNotEmpty)
          'driver_photo_url': driverPhotoUrl.trim(),
        'material_type': materialType.trim(),
        'quantity_value': quantityValue,
        'quantity_unit': quantityUnit.trim(),
        'photo_before_unloading_url': photoBeforeUnloadingUrl.trim(),
        if (challanPoNumber != null && challanPoNumber.trim().isNotEmpty)
          'challan_po_number': challanPoNumber.trim(),
        if (challanPhotoUrl != null && challanPhotoUrl.trim().isNotEmpty)
          'challan_photo_url': challanPhotoUrl.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> submitMeasurement({
    required int shipmentId,
    required double measuredQuantityValue,
    required String measuredQuantityUnit,
    required String photoAfterMeasuringUrl,
    String? notes,
  }) async {
    final res = await _dio.patch(
      EnvConfig.vendorShipmentMeasure(shipmentId),
      data: {
        'measured_quantity_value': measuredQuantityValue,
        'measured_quantity_unit': measuredQuantityUnit.trim(),
        'photo_after_measuring_url': photoAfterMeasuringUrl.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<Map<String, dynamic>> markExit(int shipmentId) async {
    final res = await _dio.patch(EnvConfig.vendorShipmentExit(shipmentId));
    return Map<String, dynamic>.from(res.data as Map);
  }
}
