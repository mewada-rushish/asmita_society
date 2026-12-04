import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';

class AmenityModel extends Equatable {
  final int amenityId;
  final int? societyId;
  final String name;
  final String? description;
  final int? capacity;
  final String? rules;
  final String type;
  final List<Map<String, dynamic>> customFields;
  final List<AmenityTimeSlot> bookedSlots;
  final List<Map<String, dynamic>> bookingOptions;
  final int minBookingSize;
  final int? maxBookingSize;
  final double outsiderFee;
  final String? openingTime;
  final String? closingTime;
  final int? slotDurationMinutes;
  final int? maxBookingHours;
  final int? advanceBookingDays;
  final double? bookingFee;
  final String? towerName;
  final String? floor;

  const AmenityModel({
    required this.amenityId,
    this.societyId,
    required this.name,
    this.description,
    this.capacity,
    this.rules,
    this.type = 'activity',
    this.customFields = const [],
    this.bookedSlots = const [],
    this.bookingOptions = const [],
    this.minBookingSize = 1,
    this.maxBookingSize,
    this.outsiderFee = 0.0,
    this.openingTime,
    this.closingTime,
    this.slotDurationMinutes = 60,
    this.maxBookingHours,
    this.advanceBookingDays,
    this.bookingFee = 0.0,
    this.towerName,
    this.floor,
  });

  factory AmenityModel.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> parsedOptions = [];
    if (json['booking_options'] != null) {
      try {
        if (json['booking_options'] is String) {
          final decoded = jsonDecode(json['booking_options']);
          if (decoded is List) {
            parsedOptions = decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          }
        } else if (json['booking_options'] is List) {
          parsedOptions = (json['booking_options'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      } catch (e) {
        debugPrint('Error parsing booking_options: $e');
      }
    }

    List<Map<String, dynamic>> parsedCustomFields = [];
    Map<String, dynamic>? customFieldsMap;
    if (json['custom_fields'] != null) {
      try {
        if (json['custom_fields'] is String) {
          final decoded = jsonDecode(json['custom_fields']);
          if (decoded is List) {
            parsedCustomFields = decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          } else if (decoded is Map) {
            customFieldsMap = Map<String, dynamic>.from(decoded);
          }
        } else if (json['custom_fields'] is List) {
          parsedCustomFields = (json['custom_fields'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        } else if (json['custom_fields'] is Map) {
          customFieldsMap = Map<String, dynamic>.from(json['custom_fields'] as Map);
        }
      } catch (e) {
        debugPrint('Error parsing custom_fields: $e');
      }
    }

    return AmenityModel(
      amenityId: json['amenity_id'] ?? json['id'] ?? 0,
      societyId: json['society_id'],
      name: json['name'] ?? '',
      description: json['description'],
      capacity: json['capacity'],
      rules: json['rules'],
      type: json['type'] ?? 'activity',
      customFields: parsedCustomFields,
      bookingOptions: parsedOptions,
      bookedSlots: (json['bookings'] as List<dynamic>?)
              ?.map((e) => AmenityTimeSlot.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList() ??
          [],
      minBookingSize: json['min_booking_size'] != null ? int.tryParse(json['min_booking_size'].toString()) ?? 1 : 1,
      maxBookingSize: json['max_booking_size'] != null ? int.tryParse(json['max_booking_size'].toString()) : null,
      outsiderFee: json['outsider_fee'] != null ? double.tryParse(json['outsider_fee'].toString()) ?? 0.0 : 0.0,
      openingTime: json['opening_time']?.toString(),
      closingTime: json['closing_time']?.toString(),
      slotDurationMinutes: json['slot_duration_minutes'] != null ? (int.tryParse(json['slot_duration_minutes'].toString()) ?? 60) : 60,
      maxBookingHours: json['max_booking_hours'] != null ? int.tryParse(json['max_booking_hours'].toString()) : null,
      advanceBookingDays: json['advance_booking_days'] != null ? int.tryParse(json['advance_booking_days'].toString()) : null,
      bookingFee: json['booking_fee'] != null ? double.tryParse(json['booking_fee'].toString()) ?? 0.0 : 0.0,
      towerName: (json['tower_name'] ?? customFieldsMap?['tower_name'])?.toString(),
      floor: (json['floor'] ?? customFieldsMap?['floor'])?.toString(),
    );
  }

  @override
  List<Object?> get props => [
        amenityId,
        societyId,
        name,
        description,
        capacity,
        rules,
        type,
        customFields,
        bookedSlots,
        bookingOptions,
        minBookingSize,
        maxBookingSize,
        outsiderFee,
        openingTime,
        closingTime,
        slotDurationMinutes,
        maxBookingHours,
        advanceBookingDays,
        bookingFee,
        towerName,
        floor,
      ];
}

class AmenityTimeSlot extends Equatable {
  final DateTime? bookingDate;
  final DateTime? startTime;
  final DateTime? endTime;

  const AmenityTimeSlot({this.bookingDate, this.startTime, this.endTime});

  factory AmenityTimeSlot.fromJson(Map<String, dynamic> json) {
    return AmenityTimeSlot(
      bookingDate: json['booking_date'] != null ? DateTime.tryParse(json['booking_date']) : null,
      startTime: json['start_time'] != null ? DateTime.tryParse(json['start_time']) : null,
      endTime: json['end_time'] != null ? DateTime.tryParse(json['end_time']) : null,
    );
  }

  @override
  List<Object?> get props => [bookingDate, startTime, endTime];
}
