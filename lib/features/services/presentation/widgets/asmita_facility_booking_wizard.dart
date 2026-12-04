import 'dart:developer' as developer;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:asmita_society/core/constants/design_system.dart';
import 'package:dio/dio.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:asmita_society/core/widgets/asmita_bottom_sheet.dart';
import 'package:asmita_society/core/widgets/asmita_coach_mark.dart';
import 'package:asmita_society/core/widgets/asmita_toast.dart';
import '../../data/models/amenity_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../bloc/amenities_bloc.dart';
import '../../bloc/amenities_state.dart';
import '../../bloc/amenities_event.dart';
import '../../../auth/bloc/auth_bloc.dart';
import '../../../auth/bloc/auth_state.dart';
import 'package:share_plus/share_plus.dart';
import 'package:asmita_society/core/utils/property_role_resolver.dart';

enum FieldType { text, number, dropdown, checkbox, checkboxGroup, repeater }

class FormFieldConfig {
  final String key;
  final String label;
  final FieldType type;
  final List<String>? options;
  final bool isRequired;

  FormFieldConfig({required this.key, required this.label, required this.type, this.options, this.isRequired = true});
}

class AsmitaFacilityBookingWizard extends StatefulWidget {
  final AmenityModel? initialAmenity;
  final bool showRoomPicker;

  const AsmitaFacilityBookingWizard({
    super.key,
    this.initialAmenity,
    this.showRoomPicker = false,
  });

  @override
  State<AsmitaFacilityBookingWizard> createState() => _AsmitaFacilityBookingWizardState();
}

class _AsmitaFacilityBookingWizardState extends State<AsmitaFacilityBookingWizard> {
  late int _currentStep;
  String _selectedFacility = '';
  int? _selectedAmenityId;
  bool _isClosing = false;
  
  final ScrollController _scrollController = ScrollController();
  
  final _formKey = GlobalKey<FormState>();
  final GlobalKey _roomListKey = GlobalKey();
  final GlobalKey _detailsFormKey = GlobalKey();
  final GlobalKey _confirmBookingBtnKey = GlobalKey();
  final GlobalKey _ticketCardKey = GlobalKey();
  bool _hasTriggeredRoomTour = false;
  bool _hasTriggeredDetailsTour = false;
  bool _hasTriggeredReviewTour = false;

  void _scheduleStepTour() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_currentStep == 0 && !_hasTriggeredRoomTour && _roomListKey.currentContext != null) {
        _hasTriggeredRoomTour = true;
        AsmitaCoachMark.showIfFirstTime(
          context,
          storageKey: 'has_seen_coach_mark_meeting_room_picker',
          steps: [
            AsmitaCoachMarkStep(
              targetKey: _roomListKey,
              title: 'Select Room or Facility',
              description:
                  'Choose the meeting room, boardroom, or facility you want to reserve.',
            ),
          ],
        );
      } else if (_currentStep == 1 && !_hasTriggeredDetailsTour && _detailsFormKey.currentContext != null) {
        _hasTriggeredDetailsTour = true;
        AsmitaCoachMark.showIfFirstTime(
          context,
          storageKey: 'has_seen_coach_mark_meeting_booking_form',
          steps: [
            AsmitaCoachMarkStep(
              targetKey: _detailsFormKey,
              title: 'Booking Details',
              description:
                  'Pick the date, time slot, purpose, attendees, and any special notes, then tap Review Booking.',
            ),
          ],
        );
      } else if (_currentStep == 2 && !_hasTriggeredReviewTour && _confirmBookingBtnKey.currentContext != null) {
        _hasTriggeredReviewTour = true;
        AsmitaCoachMark.showIfFirstTime(
          context,
          storageKey: 'has_seen_coach_mark_meeting_booking_review',
          steps: [
            AsmitaCoachMarkStep(
              targetKey: _confirmBookingBtnKey,
              title: 'Confirm Booking',
              description:
                  'Review your booking summary above and tap Confirm Booking to reserve the slot.',
            ),
          ],
        );
      }
    });
  }

  String _bookingFor = 'Myself Only'; // 'Myself Only', 'Family', 'Guests'
  final List<Map<String, dynamic>> _mockFamilyMembers = [
    {'name': 'Ramesh Kumar', 'relation': 'Spouse', 'selected': false},
    {'name': 'Suresh Kumar', 'relation': 'Son', 'selected': false},
    {'name': 'Anita Kumar', 'relation': 'Daughter', 'selected': false},
  ];

  // For Bookings (e.g. Banquet Hall)
  String? _bookingPurpose;
  String? _customBookingPurpose;
  int _expectedGuests = 0;

  // For Events
  int _internalQty = 1; // Default 1 for Myself
  int _outsideQty = 0;
  
  // For Guests
  final List<Map<String, String>> _guestDetails = [{'name': '', 'phone': ''}];

  // Tab 3 Common States
  DateTime? _bookingDate;
  String? _selectedTimeSlot;
  String? _specialNotes;
  bool _termsAccepted = false;
  
  final Map<String, dynamic> _dynamicFormData = {};

  // Removed unused _activitySpecificFields (now dynamically loaded from backend)

  final List<Map<String, dynamic>> _facilitiesData = [
    {'id': 'banquet_hall', 'label': 'Banquet Hall', 'type': 'event', 'icon': Icons.celebration_rounded, 'available': true, 'maxFamily': 500, 'maxOutside': 500, 'maxTotal': 1000, 'timeSlots': ['10:00 AM - 04:00 PM', '06:00 PM - 12:00 AM'], 'bookingOptions': ['Birthday Party', 'Wedding', 'Reception', 'Get Together']},
    {'id': 'pool', 'label': 'Swimming Pool', 'type': 'activity', 'icon': Icons.pool_rounded, 'available': false, 'maxFamily': 5, 'maxOutside': 2, 'maxTotal': 7, 'timeSlots': ['06:00 AM - 07:00 AM', '07:00 AM - 08:00 AM']},
    {'id': 'gym', 'label': 'Community Gym', 'type': 'activity', 'icon': Icons.fitness_center_rounded, 'available': true, 'maxFamily': 2, 'maxOutside': 10, 'maxTotal': 2, 'timeSlots': ['06:00 AM - 08:00 AM', '06:00 PM - 08:00 PM']},
    {'id': 'yoga_studio', 'label': 'Yoga Studio', 'type': 'activity', 'icon': Icons.self_improvement_rounded, 'available': true, 'maxFamily': 15, 'maxOutside': 5, 'maxTotal': 20, 'timeSlots': ['06:00 AM - 07:00 AM', '07:00 AM - 08:00 AM']},
  ];
  bool get _isBookingType {
    if (widget.initialAmenity != null) {
      final type = widget.initialAmenity!.type.toLowerCase();
      return type == 'booking' || type == 'event';
    }
    final facility = _facilitiesData.firstWhere((f) => f['label'] == _selectedFacility, orElse: () => _facilitiesData.first);
    return facility['type'] == 'booking' || facility['type'] == 'event';
  }

  bool get _needsApproval {
    if (widget.initialAmenity != null) {
      return widget.initialAmenity!.type.toLowerCase() == 'event';
    }
    final facility = _facilitiesData.firstWhere((f) => f['label'] == _selectedFacility, orElse: () => _facilitiesData.first);
    return facility['type'] == 'event';
  }

  bool get _isCorporateOrMeetingRoom {
    final authState = context.read<AuthBloc>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;
    final isIndustrial = PropertyRoleResolver.isIndustrialContext(user);
    if (isIndustrial) return true;

    final name = (_selectedFacility.isNotEmpty ? _selectedFacility : widget.initialAmenity?.name ?? '').toLowerCase();
    return name.contains('meeting') ||
        name.contains('boardroom') ||
        name.contains('conference') ||
        name.contains('desk') ||
        name.contains('cabin') ||
        name.contains('office') ||
        name.contains('huddle');
  }

  
  @override
  void initState() {
    super.initState();
    _bookingDate = DateTime.now();
    final defaultStart = DateTime.now().add(const Duration(minutes: 30));
    final defaultEnd = defaultStart.add(const Duration(hours: 1));
    _selectedTimeSlot = '${_formatTime(defaultStart)} - ${_formatTime(defaultEnd)}';

    if (widget.initialAmenity != null) {
      _selectedFacility = widget.initialAmenity!.name;
      _selectedAmenityId = widget.initialAmenity!.amenityId;
      _applyDefaultSlotForAmenity(widget.initialAmenity);
      _currentStep = widget.showRoomPicker ? 0 : 1; // Show room selection step if requested
    } else {
      _currentStep = 0;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final amenitiesBloc = context.read<AmenitiesBloc>();
        if (amenitiesBloc.state.amenities.isEmpty) {
          final authState = context.read<AuthBloc>().state;
          final societyId = authState is AuthAuthenticated ? authState.user.societyId : null;
          amenitiesBloc.add(FetchAmenities(societyId: societyId));
        }
      } catch (_) {}
      _scheduleStepTour();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep < 3) {
      setState(() => _currentStep++);
      _scheduleStepTour();
    }
  }

  void _prevStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
    } else {
      _closeWizard();
    }
  }

  void _closeWizard() {
    setState(() => _isClosing = true);
    Future.delayed(const Duration(milliseconds: 250), () {
      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
    });
  }

  String _formatDate(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.day.toString().padLeft(2, '0')}, ${date.year}';
  }

  bool _validateForm() {
    return _formKey.currentState?.validate() ?? true;
  }

  void _reviewBooking() {
    if (!_validateForm()) return;
    if (!_termsAccepted) {
      AsmitaToast.show(context, message: 'Please accept the Terms & Conditions.', type: AsmitaToastType.error);
      return;
    }
    
    if (_bookingDate == null || _selectedTimeSlot == null) {
      AsmitaToast.show(context, message: 'Please select an available date and time slot.', type: AsmitaToastType.error);
      return;
    }

    _nextStep();
  }

  void _submitBooking() async {
    try {
      if (_bookingDate == null || _selectedTimeSlot == null) {
        AsmitaToast.show(context, message: 'Please select an available date and time slot.', type: AsmitaToastType.error);
        return;
      }

      // Get authenticated user details
      final authState = context.read<AuthBloc>().state;
      if (authState is! AuthAuthenticated) {
        throw Exception('User not authenticated');
      }
      final user = authState.user;
      final flatId = user.flatMappings.isNotEmpty ? user.flatMappings.first.flatId : 0;
      final societyId = user.societyId ?? 0;

      // Extract start and end times from _selectedTimeSlot (e.g., "18:00 - 19:00" or "1:28 PM - 2:28 PM")
      final timeParts = _selectedTimeSlot!.split(' - ');
      final startStr = timeParts[0];

      int parseHour(String t) {
        final isPM = t.toLowerCase().contains('pm');
        final clean = t.replaceAll(RegExp(r'[a-zA-Z\s]'), '');
        int h = int.parse(clean.split(':')[0]);
        if (isPM && h != 12) h += 12;
        if (!isPM && h == 12 && t.toLowerCase().contains('am')) h = 0;
        return h;
      }

      int parseMinute(String t) {
        final clean = t.replaceAll(RegExp(r'[a-zA-Z\s]'), '');
        return int.parse(clean.split(':')[1]);
      }

      // Create proper DateTimes
      final baseDate = _bookingDate!;
      final startHour = parseHour(startStr);
      final startMinute = parseMinute(startStr);
      final startTime = DateTime(baseDate.year, baseDate.month, baseDate.day, startHour, startMinute);
      final DateTime endTime;
      if (timeParts.length > 1) {
        final endStr = timeParts[1];
        endTime = DateTime(
          baseDate.year,
          baseDate.month,
          baseDate.day,
          parseHour(endStr),
          parseMinute(endStr),
        );
      } else {
        endTime = startTime.add(const Duration(hours: 1));
      }

      if (!endTime.isAfter(startTime)) {
        AsmitaToast.show(
          context,
          message: 'End time must be after start time.',
          type: AsmitaToastType.error,
        );
        return;
      }

      if (endTime.difference(startTime).inMinutes < 60) {
        AsmitaToast.show(
          context,
          message: 'Meeting rooms must be booked for at least 1 hour.',
          type: AsmitaToastType.error,
        );
        return;
      }

      final activeAmenity = _resolveSelectedAmenity();
      if (activeAmenity != null) {
        final maxHrs = activeAmenity.maxBookingHours;
        if (maxHrs != null &&
            maxHrs > 0 &&
            endTime.difference(startTime).inMinutes > maxHrs * 60) {
          AsmitaToast.show(
            context,
            message:
                'Maximum booking duration for ${activeAmenity.name} is $maxHrs hour${maxHrs == 1 ? '' : 's'}.',
            type: AsmitaToastType.error,
          );
          return;
        }
        final openTod = _parseTimeOfDay(
          activeAmenity.openingTime,
          const TimeOfDay(hour: 9, minute: 0),
        );
        final closeTod = _parseTimeOfDay(
          activeAmenity.closingTime,
          const TimeOfDay(hour: 19, minute: 0),
        );
        final openDt = DateTime(
          baseDate.year,
          baseDate.month,
          baseDate.day,
          openTod.hour,
          openTod.minute,
        );
        final closeDt = DateTime(
          baseDate.year,
          baseDate.month,
          baseDate.day,
          closeTod.hour,
          closeTod.minute,
        );
        if (startTime.isBefore(openDt) || endTime.isAfter(closeDt)) {
          AsmitaToast.show(
            context,
            message:
                '${activeAmenity.name} is only available between ${_formatTod(openTod)} and ${_formatTod(closeTod)}.',
            type: AsmitaToastType.error,
          );
          return;
        }
      }

      // Resolve correct amenityId from selected room or AmenitiesBloc before falling back to initialAmenity
      int resolvedAmenityId = _selectedAmenityId ?? 0;
      final amenitiesState = context.read<AmenitiesBloc>().state;
      if (amenitiesState.amenities.isNotEmpty) {
        try {
          final matched = amenitiesState.amenities.firstWhere(
            (a) => a.name.toLowerCase() == _selectedFacility.toLowerCase(),
          );
          resolvedAmenityId = matched.amenityId;
        } catch (_) {
          if (resolvedAmenityId == 0) {
            resolvedAmenityId =
                widget.initialAmenity?.amenityId ?? amenitiesState.amenities.first.amenityId;
          }
        }
      } else if (resolvedAmenityId == 0) {
        resolvedAmenityId = widget.initialAmenity?.amenityId ?? 0;
      }

      if (resolvedAmenityId <= 0) {
        AsmitaToast.show(
          context,
          message: 'No meeting room or facility found for this property.',
          type: AsmitaToastType.error,
        );
        return;
      }

      context.read<AmenitiesBloc>().add(SubmitBookingRequest(
        amenityId: resolvedAmenityId,
        societyId: societyId,
        flatId: flatId > 0 ? flatId : null,
        bookingDate: baseDate,
        startTime: startTime,
        endTime: endTime,
        purpose: _bookingPurpose == 'Other' ? _customBookingPurpose : _bookingPurpose,
        expectedGuests: _expectedGuests > 0 ? _expectedGuests : null,
        specialNotes: _specialNotes,
      ));
    } catch (e) {
      if (mounted) {
        setState(() => _isClosing = false);
        final errorMsg = e is DioException ? (e.message ?? 'Failed to submit booking') : e.toString().replaceAll('Exception: ', '');
        AsmitaToast.show(context, message: errorMsg, type: AsmitaToastType.error);
      }
      developer.log('Error creating payload: $e', name: 'BookingWizard', error: e);
      AsmitaToast.show(context, message: 'Invalid date/time format.', type: AsmitaToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AmenitiesBloc, AmenitiesState>(
      listenWhen: (previous, current) => previous.isSubmittingBooking != current.isSubmittingBooking,
      listener: (context, state) {
        if (!state.isSubmittingBooking) {
          if (state.errorMessage != null && state.errorMessage!.isNotEmpty) {
            AsmitaToast.show(context, message: 'Failed to submit booking: ${state.errorMessage}', type: AsmitaToastType.error);
          } else if (state.bookingSuccessMessage != null && state.bookingSuccessMessage!.isNotEmpty) {
            _nextStep();
          }
        }
      },
      builder: (context, state) {
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.65,
          ),
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOutCubic,
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom > 0 ? 16.0 : 0.0,
                ),
                child: _buildCurrentStep(),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCurrentStep() {
    switch (_currentStep) {
      case 0: return _buildFacilitySelection();
      case 1: return _buildBookingForm();
      case 2: return _buildReviewForm();
      case 3: return _buildSuccessPass();
      default: return _buildFacilitySelection();
    }
  }

  // =========================================================================
  // STEP 0: Facility Selection Grid
  // =========================================================================
  IconData _facilityIconForName(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('conference')) return Icons.groups_rounded;
    if (lower.contains('boardroom') || lower.contains('executive')) {
      return Icons.corporate_fare_rounded;
    }
    if (lower.contains('huddle') || lower.contains('pod')) {
      return Icons.forum_rounded;
    }
    if (lower.contains('desk') ||
        lower.contains('cowork') ||
        lower.contains('co-work')) {
      return Icons.laptop_mac_rounded;
    }
    return Icons.meeting_room_rounded;
  }

  ({String label, bool isAvailable, Color color}) _roomAvailability(
    AmenityModel amenity,
  ) {
    final now = DateTime.now();
    final openTod = _parseTimeOfDay(
      amenity.openingTime,
      const TimeOfDay(hour: 9, minute: 0),
    );
    final closeTod = _parseTimeOfDay(
      amenity.closingTime,
      const TimeOfDay(hour: 19, minute: 0),
    );
    final openDt = DateTime(
      now.year,
      now.month,
      now.day,
      openTod.hour,
      openTod.minute,
    );
    final closeDt = DateTime(
      now.year,
      now.month,
      now.day,
      closeTod.hour,
      closeTod.minute,
    );

    if (now.isBefore(openDt)) {
      return (
        label: 'Opens at ${_formatTod(openTod)}',
        isAvailable: false,
        color: const Color(0xFF64748B),
      );
    }
    if (!now.isBefore(closeDt)) {
      return (
        label: 'Closed • Opens ${_formatTod(openTod)}',
        isAvailable: false,
        color: const Color(0xFFEF4444),
      );
    }

    for (final slot in amenity.bookedSlots) {
      if (slot.startTime == null || slot.endTime == null) continue;
      final bStart = slot.startTime!.toLocal();
      final bEnd = slot.endTime!.toLocal();
      if (!now.isBefore(bStart) && now.isBefore(bEnd)) {
        return (
          label: 'Occupied until ${_formatTime(bEnd)}',
          isAvailable: false,
          color: const Color(0xFFF59E0B),
        );
      }
    }

    return (
      label: 'Available',
      isAvailable: true,
      color: const Color(0xFF10B981),
    );
  }

  Widget _buildFacilitySelection() {
    final amenitiesState = context.watch<AmenitiesBloc>().state;
    final availableAmenities = amenitiesState.amenities;

    // Use dynamic amenities from backend if available, otherwise fallback to _facilitiesData
    final hasBackendAmenities = availableAmenities.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Select Room / Facility',
          style: TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary),
        ),
        const SizedBox(height: 8),
        Text(
          'Choose the specific meeting room, boardroom, or desk you want to reserve:',
          style: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: Theme.of(context).textTheme.bodyMedium?.color),
        ),
        const SizedBox(height: 20),
        if (hasBackendAmenities)
          ListView.separated(
            key: _roomListKey,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: availableAmenities.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final amenity = availableAmenities[index];
              final isSelected = _selectedFacility == amenity.name;
              final availability = _roomAvailability(amenity);
              return InkWell(
                onTap: () {
                  setState(() {
                    _selectedFacility = amenity.name;
                    _selectedAmenityId = amenity.amenityId;
                    _applyDefaultSlotForAmenity(amenity);
                  });
                  _nextStep();
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.08)
                        : Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).dividerColor,
                      width: isSelected ? 2.0 : 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.03),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      )
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _facilityIconForName(amenity.name),
                          color: Theme.of(context).colorScheme.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              amenity.name,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: availability.color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    availability.label,
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: availability.color,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 14,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? AsmitaPalette.textDarkModeMuted
                            : AsmitaPalette.textLight,
                      ),
                    ],
                  ),
                ),
              );
            },
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, 
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.2,
            ),
            itemCount: _facilitiesData.length,
            itemBuilder: (context, index) {
              final facility = _facilitiesData[index];
              final isAvailable = facility['available'] as bool;
              return InkWell(
                onTap: () {
                  if (isAvailable) {
                    setState(() {
                      _selectedFacility = facility['label'] as String;
                    });
                    _nextStep();
                  } else {
                    AsmitaToast.show(context, message: '${facility['label']} is currently unavailable.', type: AsmitaToastType.info);
                  }
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Theme.of(context).dividerColor, width: 1.5),
                    boxShadow: [BoxShadow(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 4))],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(
                        facility['icon'] as IconData,
                        color: isAvailable
                            ? Theme.of(context).colorScheme.primary
                            : (Theme.of(context).brightness == Brightness.dark
                                ? AsmitaPalette.textDarkModeMuted
                                : AsmitaPalette.textLight),
                        size: 28,
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            facility['label'] as String,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isAvailable
                                  ? Theme.of(context).colorScheme.primary
                                  : (Theme.of(context).brightness == Brightness.dark
                                      ? AsmitaPalette.textDarkModeMuted
                                      : AsmitaPalette.textLight),
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            isAvailable ? 'Available' : 'Unavailable',
                            style: TextStyle(fontFamily: 'Poppins', fontSize: 11, fontWeight: FontWeight.w600, color: isAvailable ? Theme.of(context).colorScheme.primary : Theme.of(context).textTheme.bodyMedium?.color),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildTextField(String label, {bool isRequired = true, TextInputType keyboardType = TextInputType.text, String? initialValue, void Function(String?)? onSaved, void Function(String)? onChanged, String? Function(String?)? validator, String? hintText}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(bottom: 6.0),
            child: Text(label + (isRequired ? ' *' : ''), style: TextStyle(fontFamily: 'Poppins', fontSize: 12, color: Theme.of(context).textTheme.bodyLarge?.color)),
          ),
          TextFormField(
            initialValue: initialValue,
            onChanged: onChanged,
            decoration: InputDecoration(
              hintText: hintText ?? 'Enter $label',
              hintStyle: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: Theme.of(context).textTheme.bodyMedium?.color),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Theme.of(context).dividerColor, width: 1.2)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Theme.of(context).dividerColor, width: 1.2)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 1.2)),
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
            ),
            style: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w500),
            keyboardType: keyboardType,
            validator: validator ?? (isRequired ? (value) {
              if (value == null || value.trim().isEmpty) return 'Please enter $label';
              return null;
            } : null),
            onSaved: onSaved,
          ),
        ],
      ),
    );
  }


  Widget _buildCheckboxGroup(FormFieldConfig field) {
    if (!_dynamicFormData.containsKey(field.key)) {
      _dynamicFormData[field.key] = <String>[];
    }
    final List<String> selected = List<String>.from(_dynamicFormData[field.key]);

    return Padding(
      padding: EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(field.label, style: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: Theme.of(context).textTheme.bodyLarge?.color)),
          SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: field.options!.map((opt) {
              final isSelected = selected.contains(opt);
              return InkWell(
                onTap: () {
                  setState(() {
                    if (isSelected) {
                      selected.remove(opt);
                    } else {
                      selected.add(opt);
                    }
                    _dynamicFormData[field.key] = selected;
                  });
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(isSelected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: Theme.of(context).colorScheme.primary),
                    SizedBox(width: 8),
                    Text(opt, style: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: Theme.of(context).colorScheme.primary)),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildDynamicFields() {
    if (widget.initialAmenity == null || widget.initialAmenity!.customFields.isEmpty) {
      return const SizedBox.shrink();
    }

    final fields = widget.initialAmenity!.customFields.map((cf) {
      FieldType type = FieldType.text;
      if (cf['type'] == 'number') type = FieldType.number;
      if (cf['type'] == 'dropdown') type = FieldType.dropdown;
      if (cf['type'] == 'checkbox') type = FieldType.checkbox;
      if (cf['type'] == 'checkboxGroup') type = FieldType.checkboxGroup;
      if (cf['type'] == 'repeater') type = FieldType.repeater;

      return FormFieldConfig(
        key: cf['key'] ?? '',
        label: cf['label'] ?? '',
        type: type,
        options: cf['options'] != null ? List<String>.from(cf['options']) : null,
        isRequired: cf['isRequired'] ?? true,
      );
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...fields.map((field) {
          switch (field.type) {
            case FieldType.text:
            case FieldType.number:
              return _buildTextField(
                field.label, 
                isRequired: field.isRequired, 
                keyboardType: field.type == FieldType.number ? TextInputType.number : TextInputType.text,
                onSaved: (val) => _dynamicFormData[field.key] = val,
              );
            case FieldType.dropdown:
              final currentValue = _dynamicFormData[field.key] ?? field.options!.first;
              if (!_dynamicFormData.containsKey(field.key)) _dynamicFormData[field.key] = currentValue;
              return Padding(
                padding: EdgeInsets.only(bottom: 16.0),
                child: _buildBottomSheetTrigger(
                  label: field.label + (field.isRequired ? ' *' : ''),
                  value: currentValue,
                  onTap: () {
                    _buildOptionPickerSheet(title: field.label, options: field.options!, selectedValue: currentValue, onSelected: (val) {
                      setState(() => _dynamicFormData[field.key] = val);
                    });
                  },
                ),
              );
            case FieldType.checkbox:
              final currentValue = _dynamicFormData[field.key] ?? false;
              if (!_dynamicFormData.containsKey(field.key)) _dynamicFormData[field.key] = currentValue;
              return Padding(
                padding: EdgeInsets.only(bottom: 16.0),
                child: InkWell(
                  onTap: () => setState(() => _dynamicFormData[field.key] = !currentValue),
                  child: Row(
                    children: [
                      Icon(currentValue ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: Theme.of(context).colorScheme.primary),
                      SizedBox(width: 12),
                      Expanded(child: Text(field.label, style: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: Theme.of(context).colorScheme.primary))),
                    ],
                  ),
                ),
              );
            case FieldType.checkboxGroup:
              return _buildCheckboxGroup(field);
            default: return const SizedBox.shrink();
          }
        }),
      ],
    );
  }

  
  String _formatTime(DateTime dt) {
    int h = dt.hour;
    int m = dt.minute;
    String ampm = h >= 12 ? 'PM' : 'AM';
    if (h > 12) h -= 12;
    if (h == 0) h = 12;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')} $ampm';
  }

  Widget _buildNumberStepper(String label, int value, ValueChanged<int> onChanged, {int? maxLimit}) {
    String displayLabel = label;
    if (maxLimit != null && maxLimit > 0) {
      displayLabel += ' (Max: $maxLimit)';
    }
    
    void updateValue(int newVal) {
      if (maxLimit != null && maxLimit > 0 && newVal > maxLimit) newVal = maxLimit;
      onChanged(newVal);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(displayLabel, style: TextStyle(fontFamily: 'Poppins', fontSize: 12, color: Theme.of(context).textTheme.bodyLarge?.color, fontWeight: FontWeight.w500)),
        SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: 0.5)),
            borderRadius: BorderRadius.circular(12),
          ),
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(icon: Icon(Icons.remove, size: 20, color: Theme.of(context).colorScheme.primary), onPressed: () => updateValue(value > 0 ? value - 1 : 0)),
              Expanded(
                child: TextField(
                  controller: TextEditingController(text: value.toString())..selection = TextSelection.collapsed(offset: value.toString().length),
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Poppins', fontSize: 14, fontWeight: FontWeight.w600),
                  decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero),
                  onChanged: (v) => updateValue(int.tryParse(v) ?? 0),
                ),
              ),
              IconButton(icon: Icon(Icons.add, size: 20, color: Theme.of(context).colorScheme.primary), onPressed: () => updateValue(value + 1)),
            ],
          ),
        ),
      ],
    );
  }

  // =========================================================================
  // STEP 1: Booking Form Workflow
  // =========================================================================
  Widget _buildBookingForm() {
    return Form(
      key: _formKey,
      child: KeyedSubtree(
        key: _detailsFormKey,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isBookingType) 
            _buildHallBookingCard() 
          else ...[
            _buildScheduleCard(),
            SizedBox(height: 16),
            _buildAttendeesCard(),
          ],
          SizedBox(height: 16),
          if (widget.initialAmenity != null && widget.initialAmenity!.customFields.isNotEmpty) ...[
            _buildDynamicFieldsCard(),
            SizedBox(height: 16),
          ],
          if ((_resolveSelectedAmenity()?.rules ?? '').trim().isNotEmpty) ...[
            _buildAmenityRulesCard(_resolveSelectedAmenity()!.rules!.trim()),
            const SizedBox(height: 16),
          ],
          _buildTextField('Special Requirements / Notes', isRequired: false, initialValue: _specialNotes, onSaved: (v) => _specialNotes = v),
          SizedBox(height: 16),
          InkWell(
            onTap: () => setState(() => _termsAccepted = !_termsAccepted),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(_termsAccepted ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: Theme.of(context).colorScheme.primary),
                SizedBox(width: 12),
                Expanded(child: Text('I accept the Terms & Conditions and agree to the society amenity usage rules.', style: TextStyle(fontFamily: 'Poppins', fontSize: 12, color: Theme.of(context).textTheme.bodyLarge?.color))),
              ],
            ),
          ),
          SizedBox(height: 24),
          _buildPrimaryButton(label: 'Review Booking', onPressed: _reviewBooking),
        ],
      ),
      ),
    );
  }

  Widget _buildScheduleCard() {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface, 
        border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: 0.5)), 
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_month_rounded, color: Theme.of(context).colorScheme.primary, size: 20),
              SizedBox(width: 8),
              Text('Schedule', style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
            ],
          ),
          SizedBox(height: 16),
          _buildBottomSheetTrigger(
            label: 'Booking Date *',
            value: _bookingDate == null ? 'Select Date' : _formatDate(_bookingDate!),
            onTap: _showDatePickerSheet,
          ),
          SizedBox(height: 16),
          _buildBottomSheetTrigger(
            label: 'Time *',
            value: _selectedTimeSlot ?? 'Select Time',
            onTap: _showTimePickerSheet,
          ),
        ],
      ),
    );
  }

  Widget _buildHallBookingCard() {
    final state = context.read<AmenitiesBloc>().state;
    AmenityModel? currentAmenity = widget.initialAmenity;
    if (currentAmenity == null || currentAmenity.name != _selectedFacility) {
      try {
        currentAmenity = state.amenities.firstWhere((a) => a.name.toLowerCase() == _selectedFacility.toLowerCase());
      } catch (_) {}
    }

    final availableAmenities = state.amenities;

    // If fetched from backend and options are empty, it means purpose is not needed
    bool hasBookingOptions = true;
    if (currentAmenity != null && currentAmenity.bookingOptions.isEmpty) {
      hasBookingOptions = false;
    }
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Meeting Room / Space Selector (always rendered instantly without layout shift)
        _buildBottomSheetTrigger(
          label: 'Selected Meeting Room / Space *',
          value: _selectedFacility.isNotEmpty ? _selectedFacility : 'Select Meeting Room',
          onTap: () {
            // If amenities are available, show picker sheet. Otherwise use fallback with initialAmenity.
            final listToShow = availableAmenities.isNotEmpty
                ? availableAmenities
                : (currentAmenity != null ? [currentAmenity] : <AmenityModel>[]);
            if (listToShow.isNotEmpty) {
              _buildMeetingRoomPickerSheet(
                amenities: listToShow,
                selectedName: _selectedFacility,
                onSelected: (amenity) {
                  setState(() {
                    _selectedFacility = amenity.name;
                  });
                },
              );
            }
          },
        ),
        const SizedBox(height: 16),
        if (hasBookingOptions) ...[
          _buildBottomSheetTrigger(
            label: 'Purpose of Booking *',
            value: _bookingPurpose == 'Other' ? (_customBookingPurpose?.isNotEmpty == true ? _customBookingPurpose! : 'Other') : (_bookingPurpose ?? 'Select Purpose'),
            onTap: _showPurposePickerSheet,
          ),
          if (_bookingPurpose == 'Other') ...[
            const SizedBox(height: 16),
            _buildTextField(
              'Specify Custom Purpose *',
              hintText: 'E.g., Corporate Meeting',
              initialValue: _customBookingPurpose,
              onChanged: (v) => _customBookingPurpose = v,
              validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
            ),
          ],
          const SizedBox(height: 16),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildBottomSheetTrigger(
                label: 'Booking Date *',
                value: _bookingDate == null ? 'Select Date' : _formatDate(_bookingDate!),
                onTap: _showDatePickerSheet,
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: _buildBottomSheetTrigger(
                label: 'Time *',
                value: _selectedTimeSlot ?? 'Select Time',
                onTap: _showTimePickerSheet,
              ),
            ),
          ],
        ),
        SizedBox(height: 16),
        _buildNumberStepper(
          _isCorporateOrMeetingRoom
              ? 'Expected Number of External Attendees / Guests'
              : 'Expected Number of Guests (Excluding Family)',
          _expectedGuests,
          (v) => setState(() => _expectedGuests = v),
          maxLimit: currentAmenity?.maxBookingSize,
        ),
      ],
    );
  }

  Widget _buildAttendeesCard() {
    AmenityModel? currentAmenity = widget.initialAmenity;
    if (currentAmenity == null || currentAmenity.name != _selectedFacility) {
      final state = context.read<AmenitiesBloc>().state;
      try {
        currentAmenity = state.amenities.firstWhere((a) => a.name.toLowerCase() == _selectedFacility.toLowerCase());
      } catch (_) {}
    }
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface, 
        border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: 0.5)), 
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.group_rounded, color: Theme.of(context).colorScheme.primary, size: 20),
              SizedBox(width: 8),
              Text('Attendees', style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
            ],
          ),
          SizedBox(height: 16),
          if (widget.initialAmenity != null && widget.initialAmenity!.outsiderFee == 0) ...[
            _buildNumberStepper(
              'Number of Players / Attendees',
              _internalQty,
              (v) => setState(() => _internalQty = v),
              maxLimit: currentAmenity?.maxBookingSize,
            ),
          ] else ...[
            Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ['Myself Only', 'With Family', 'With Guests'].map((option) {
              final isSelected = _bookingFor == option;
              return ChoiceChip(
                label: Text(option, style: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: isSelected ? Theme.of(context).colorScheme.surface : Theme.of(context).colorScheme.primary)),
                selected: isSelected,
                selectedColor: Theme.of(context).colorScheme.primary,
                backgroundColor: Theme.of(context).brightness == Brightness.dark
                    ? AsmitaPalette.surfaceDark
                    : Colors.grey.shade200,
                onSelected: (selected) {
                  if (selected) {
                    setState(() {
                      _bookingFor = option;
                      if (option == 'Myself Only') {
                        _internalQty = 1;
                        _outsideQty = 0;
                      } else if (option == 'With Guests') {
                        _internalQty = 1; // Owner
                        _outsideQty = 1;
                      }
                    });
                  }
                },
              );
            }).toList(),
          ),
          SizedBox(height: 16),
          if (_bookingFor == 'With Family') ...[
            Text('Select Family Members:', style: TextStyle(fontFamily: 'Poppins', fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.primary)),
            SizedBox(height: 8),
            ..._mockFamilyMembers.map((member) {
              return CheckboxListTile(
                title: Text('${member['name']} (${member['relation']})', style: TextStyle(fontFamily: 'Poppins', fontSize: 13)),
                value: member['selected'],
                activeColor: Theme.of(context).colorScheme.primary,
                onChanged: (val) {
                  setState(() {
                    member['selected'] = val;
                    _internalQty = 1 + _mockFamilyMembers.where((m) => m['selected'] == true).length;
                  });
                },
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
              );
            }),
          ],
          if (_bookingFor == 'With Guests') ...[
            _buildNumberStepper(
              'Number of Guests',
              _outsideQty,
              (v) {
                setState(() {
                  _outsideQty = v;
                  if (_outsideQty > 0) {
                    _guestDetails.clear();
                    for (int i = 0; i < _outsideQty; i++) {
                      _guestDetails.add({'name': '', 'phone': ''});
                    }
                  } else {
                    _guestDetails.clear();
                  }
                });
              },
              maxLimit: currentAmenity?.maxBookingSize,
            ),
            SizedBox(height: 8),
            ..._guestDetails.asMap().entries.map((entry) {
              int index = entry.key;
              return Padding(
                padding: EdgeInsets.only(bottom: 8.0),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildTextField('Guest ${index + 1} Name (Optional)', isRequired: false, initialValue: entry.value['name'], onChanged: (v) => _guestDetails[index]['name'] = v),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: _buildTextField('Phone (Optional)', isRequired: false, keyboardType: TextInputType.phone, initialValue: entry.value['phone'], onChanged: (v) => _guestDetails[index]['phone'] = v),
                    ),
                  ],
                ),
              );
            }),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildDynamicFieldsCard() {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface, 
        border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: 0.5)), 
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Additional Details', style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
          SizedBox(height: 16),
          _buildDynamicFields(),
        ],
      ),
    );
  }

  // =========================================================================
  // STEP 2: Review Booking 
  // =========================================================================
  Widget _buildReviewForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            GestureDetector(
              onTap: _prevStep,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: EdgeInsets.only(right: 12.0, top: 4.0, bottom: 4.0),
                child: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: Theme.of(context).colorScheme.primary),
              ),
            ),
            Expanded(
              child: Text(
                'Review Booking',
                style: TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary),
              ),
            ),
          ],
        ),
        SizedBox(height: 16),
        Container(
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: Theme.of(context).dividerColor)),
          child: _buildIOSList([
              _buildReviewRow('Facility', _selectedFacility),
              if (_isBookingType) ...[
                _buildReviewRow('Purpose', _bookingPurpose == 'Other' ? _customBookingPurpose ?? 'Other' : _bookingPurpose ?? ''),
                _buildReviewRow('Expected Guests', _expectedGuests.toString()),
              ],
              _buildReviewRow('Date', _bookingDate != null ? _formatDate(_bookingDate!) : ''),
              _buildReviewRow('Time Slot', _selectedTimeSlot ?? ''),
              if (!_isBookingType) ...[
                if (widget.initialAmenity != null && widget.initialAmenity!.outsiderFee > 0) ...[
                  _buildReviewRow('Booking For', _bookingFor),
                  if (_bookingFor == 'With Family')
                    _buildReviewRow('Family Members', _mockFamilyMembers.where((m) => m['selected'] == true).map((m) => m['name']).join(', ')),
                  if (_bookingFor == 'With Guests' && _outsideQty > 0) ...[
                    _buildReviewRow('Guests Qty', '$_outsideQty'),
                    ..._guestDetails.asMap().entries.map((entry) {
                       String guestStr = entry.value['name'] ?? '';
                       if (entry.value['phone']?.isNotEmpty == true) {
                         guestStr += guestStr.isEmpty ? entry.value['phone']! : ' (${entry.value['phone']})';
                       }
                       if (guestStr.trim().isEmpty) return null;
                       return _buildReviewRow('Guest ${entry.key + 1}', guestStr);
                    }).whereType<Widget>(),
                  ],
                ],
                _buildReviewRow('Total Attendees', '${_internalQty + _outsideQty}'),
              ],
              if (_specialNotes?.isNotEmpty == true) _buildReviewRow('Special Notes', _specialNotes!),
              ..._dynamicFormData.entries.map((e) {
                final cf = widget.initialAmenity?.customFields.firstWhere(
                  (c) => c['key'] == e.key,
                  orElse: () => <String, dynamic>{'label': e.key},
                );
                final label = cf?['label'] ?? e.key;
                return _buildReviewRow(label, e.value.toString());
              }).whereType<Widget>(),
          ]),
        ),
        SizedBox(height: 24),
        KeyedSubtree(
          key: _confirmBookingBtnKey,
          child: _buildPrimaryButton(label: 'Confirm Booking', onPressed: _submitBooking),
        ),
      ],
    );
  }



  Widget _buildIOSList(List<Widget> rows) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < rows.length; i++) ...[
          rows[i],
          if (i < rows.length - 1)
            Padding(
              padding: EdgeInsets.only(left: 16.0),
              child: Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withValues(alpha: 0.5)),
            ),
        ],
      ],
    );
  }

  Widget _buildReviewRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 14.0, horizontal: 16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontFamily: 'Poppins', fontSize: 13, fontWeight: FontWeight.w400, color: Theme.of(context).textTheme.bodyMedium?.color)),
          SizedBox(width: 16),
          Expanded(
            child: Text(value, textAlign: TextAlign.right, style: TextStyle(fontFamily: 'Poppins', fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.primary)),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // STEP 3: Success Message
  // =========================================================================
  Widget _buildSuccessPass() {
    try {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _needsApproval ? const Color(0xFFFFF4E5) : const Color(0xFFE8F5E9), 
              shape: BoxShape.circle
            ),
            child: Icon(
              _needsApproval ? Icons.access_time_filled_rounded : Icons.check_circle_rounded, 
              color: _needsApproval ? const Color(0xFFFF9800) : const Color(0xFF4CAF50), 
              size: 40
            ),
          ),
          SizedBox(height: 16),
          Text(_needsApproval ? 'Booking Pending' : 'Booking Confirmed', style: TextStyle(fontFamily: 'Montserrat', fontSize: 18, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
          SizedBox(height: 8),
          Text(
            _needsApproval 
              ? 'Your booking request for $_selectedFacility has been submitted to the Committee.' 
              : 'Your booking for $_selectedFacility has been successfully confirmed.', 
            textAlign: TextAlign.center, 
            style: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: Theme.of(context).textTheme.bodyMedium?.color)
          ),
          const SizedBox(height: 20),
          _buildFacilityBoardingPassCard(context),
          const SizedBox(height: 16),
          _buildFacilityInfoCard(context),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () async {
              final dateText = _bookingDate != null ? _formatDate(_bookingDate!) : 'N/A';
              final slotText = _selectedTimeSlot ?? 'N/A';
              final purposeText = _bookingPurpose == 'Other'
                  ? (_customBookingPurpose ?? 'Other')
                  : (_bookingPurpose ?? '');
              final details = StringBuffer()
                ..writeln('Facility Booking Pass: $_selectedFacility')
                ..writeln('Status: ${_needsApproval ? 'Pending Approval' : 'Confirmed'}')
                ..writeln('Date: $dateText')
                ..writeln('Time: $slotText');
              if (purposeText.isNotEmpty) {
                details.writeln('Purpose: $purposeText');
              }
              details.writeln('Show this pass at the gate/reception for entry.');

              try {
                final boundary = _ticketCardKey.currentContext?.findRenderObject()
                    as RenderRepaintBoundary?;
                if (boundary != null) {
                  final image = await boundary.toImage(pixelRatio: 3.0);
                  final byteData =
                      await image.toByteData(format: ui.ImageByteFormat.png);
                  if (byteData != null) {
                    final tempDir = await getTemporaryDirectory();
                    final file = File(
                      '${tempDir.path}/facility_pass_${DateTime.now().millisecondsSinceEpoch}.png',
                    );
                    await file.writeAsBytes(byteData.buffer.asUint8List());
                    await Share.shareXFiles(
                      [XFile(file.path)],
                      text: details.toString().trim(),
                    );
                    return;
                  }
                }
              } catch (_) {}

              // ignore: deprecated_member_use
              Share.share(details.toString().trim());
            },
            icon: Icon(Icons.share_rounded, color: Theme.of(context).colorScheme.surface, size: 18),
            label: Text(
              'Share Booking Pass',
              style: TextStyle(fontFamily: 'Montserrat', color: Theme.of(context).colorScheme.surface, fontWeight: FontWeight.w600, fontSize: 14),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              minimumSize: const Size(double.infinity, 52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 0,
            ),
          ),
          const SizedBox(height: 12),
          _buildPrimaryButton(label: 'Done', onPressed: () {
            // This check prevents a race condition where the widget might be disposed
            // while the pop navigation is being processed.
            if (mounted && !_isClosing) {
              _isClosing = true;
              Navigator.of(context).pop();
            }
          }),
        ],
      );
    } catch (e) {
      return Padding(
        padding: EdgeInsets.all(16.0),
        child: Text('Error building success pass: $e', style: TextStyle(color: Colors.red)),
      );
    }
  }

  Widget _buildFacilityBoardingPassCard(BuildContext context) {
    final dateText = _bookingDate != null ? _formatDate(_bookingDate!) : 'N/A';
    final slotText = _selectedTimeSlot ?? 'N/A';
    final facilityIcon = _facilityIconForName(_selectedFacility);
    final qrPayload = 'FACILITY:$_selectedFacility|$dateText|$slotText';
    final statusDotColor =
        _needsApproval ? const Color(0xFFF59E0B) : const Color(0xFF10B981);
    final statusLabel = _needsApproval ? 'Pending' : 'Confirmed';

    return RepaintBoundary(
      key: _ticketCardKey,
      child: ClipPath(
        clipper: const _FacilityTicketCardClipper(
          borderRadius: 18,
          notchRadius: 9,
          bottomSectionHeight: 82,
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1A2559), Color(0xFF16204E)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF16204E).withValues(alpha: 0.25),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top Row: Facility Icon + FACILITY PASS / Name + Status Pill
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        color: Colors.white.withValues(alpha: 0.12),
                        border: Border.all(color: Colors.white, width: 1.0),
                      ),
                      child: Icon(
                        facilityIcon,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'FACILITY BOOKING PASS',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.8,
                              color: Colors.white.withValues(alpha: 0.65),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _selectedFacility.isNotEmpty
                                ? _selectedFacility
                                : 'Meeting Room',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: statusDotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            statusLabel,
                            style: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Center QR Code
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Container(
                  width: 132,
                  height: 132,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: QrImageView(
                    data: qrPayload,
                    version: QrVersions.auto,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Color(0xFF1A2559),
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Color(0xFF1A2559),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Dashed Divider
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final dashCount = (constraints.maxWidth / 12).floor();
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(
                        dashCount,
                        (_) => Container(
                          width: 6,
                          height: 1.5,
                          color: Colors.white.withValues(alpha: 0.28),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Bottom Row: DATE | TIME SLOT
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              'DATE',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.8,
                                color: Colors.white.withValues(alpha: 0.6),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              dateText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1,
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              'TIME SLOT',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.8,
                                color: Colors.white.withValues(alpha: 0.6),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              slotText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFacilityInfoCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final authState = context.read<AuthBloc>().state;
    final bookedBy = authState is AuthAuthenticated ? authState.user.fullName : '';
    final purposeText = _bookingPurpose == 'Other'
        ? (_customBookingPurpose ?? 'Other')
        : (_bookingPurpose ?? '');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AsmitaPalette.surfaceElevatedDark : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? AsmitaPalette.borderGreyDark
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PASS INFORMATION',
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 12),
          _buildReviewRow('Facility', _selectedFacility),
          if (purposeText.isNotEmpty) _buildReviewRow('Purpose', purposeText),
          if (bookedBy.isNotEmpty) _buildReviewRow('Booked By', bookedBy),
          if (_bookingFor.isNotEmpty) _buildReviewRow('Booking For', _bookingFor),
        ],
      ),
    );
  }

  // =========================================================================
  // INTERACTIVE BOTTOM SHEETS
  // =========================================================================
  void _showDatePickerSheet() {
    bool isSheetClosing = false;
    final authState = context.read<AuthBloc>().state;
    final userPower = (authState is AuthAuthenticated) ? (authState.user.rolePower ?? 80) : 80;
    final activeAmenity = _resolveSelectedAmenity();
    final maxAdvanceDays =
        (activeAmenity?.advanceBookingDays != null &&
                activeAmenity!.advanceBookingDays! > 0)
            ? activeAmenity.advanceBookingDays!
            : (userPower > 80 ? 30 : 3);

    showAsmitaBottomSheet(
      context: context,
      title: 'Select Date',
      isScrollControlled: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CalendarDatePicker(
            initialDate: _bookingDate ?? DateTime.now(),
            firstDate: DateTime.now(),
            lastDate: DateTime.now().add(Duration(days: maxAdvanceDays)),
            onDateChanged: (date) {
              if (!isSheetClosing) {
                isSheetClosing = true;
                setState(() => _bookingDate = date);
                Navigator.pop(context);
              }
            },
          ),
        ],
      ),
    );
  }

  void _showPurposePickerSheet() {
    String? tempPurpose = _bookingPurpose;
    String? tempCustom = _customBookingPurpose;
    
    final facility = _facilitiesData.firstWhere((f) => f['label'] == _selectedFacility, orElse: () => _facilitiesData.first);
    List<Map<String, dynamic>> options = [];
    
    // Look up the actual amenity model from the state based on the current selection
    AmenityModel? currentAmenity = widget.initialAmenity;
    if (currentAmenity == null || currentAmenity.name != _selectedFacility) {
      final state = context.read<AmenitiesBloc>().state;
      try {
        currentAmenity = state.amenities.firstWhere((a) => a.name.toLowerCase() == _selectedFacility.toLowerCase());
      } catch (_) {}
    }
    
    if (currentAmenity != null && currentAmenity.bookingOptions.isNotEmpty) {
      options = List<Map<String, dynamic>>.from(currentAmenity.bookingOptions);
    } else {
      // Fallback for mock data (hardcoded strings)
      final fallbackStrings = List<String>.from(facility['bookingOptions'] ?? []);
      options = fallbackStrings.map<Map<String, dynamic>>((s) => <String, dynamic>{'label': s, 'icon': ''}).toList();
    }
    
    if (!options.any((opt) => opt['label'] == 'Other')) {
      options.add(<String, dynamic>{'label': 'Other', 'icon': 'ellipsis'});
    }

    showAsmitaBottomSheet(
      context: context,
      title: 'Booking Purpose',
      isScrollControlled: true,
      child: StatefulBuilder(
        builder: (context, setSheetState) {
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GridView.builder(
                  padding: EdgeInsets.all(2), // Prevent border clipping
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 2.8,
                  ),
                  itemCount: options.length,
                  itemBuilder: (context, index) {
                    final optionMap = options[index];
                    final option = optionMap['label'] as String;
                    final iconStr = (optionMap['icon'] as String?)?.toLowerCase() ?? '';
                    final isSelected = tempPurpose == option;
                    
                    FaIconData icon = FontAwesomeIcons.solidCalendarCheck; // Default event icon
                    if (iconStr == 'champagne-glasses') { icon = FontAwesomeIcons.champagneGlasses; }
                    else if (iconStr == 'calendar-check') { icon = FontAwesomeIcons.solidCalendarCheck; }
                    else if (iconStr == 'heart') { icon = FontAwesomeIcons.solidHeart; }
                    else if (iconStr == 'cake-candles') { icon = FontAwesomeIcons.cakeCandles; }
                    else if (iconStr == 'gift') { icon = FontAwesomeIcons.gift; }
                    else if (iconStr == 'baseball-bat-ball') { icon = FontAwesomeIcons.baseballBatBall; }
                    else if (iconStr == 'table-tennis-paddle-ball') { icon = FontAwesomeIcons.tableTennisPaddleBall; }
                    else if (iconStr == 'basketball') { icon = FontAwesomeIcons.basketball; }
                    else if (iconStr == 'futbol') { icon = FontAwesomeIcons.futbol; }
                    else if (iconStr == 'volleyball') { icon = FontAwesomeIcons.volleyball; }
                    else if (iconStr == 'dumbbell') { icon = FontAwesomeIcons.dumbbell; }
                    else if (iconStr == 'person-running') { icon = FontAwesomeIcons.personRunning; }
                    else if (iconStr == 'person-biking') { icon = FontAwesomeIcons.personBiking; }
                    else if (iconStr == 'person-swimming') { icon = FontAwesomeIcons.personSwimming; }
                    else if (iconStr == 'gamepad') { icon = FontAwesomeIcons.gamepad; }
                    else if (iconStr == 'spa') { icon = FontAwesomeIcons.spa; }
                    else if (iconStr == 'yin-yang') { icon = FontAwesomeIcons.yinYang; }
                    else if (iconStr == 'tree') { icon = FontAwesomeIcons.tree; }
                    else if (iconStr == 'leaf') { icon = FontAwesomeIcons.leaf; }
                    else if (iconStr == 'child-reaching') { icon = FontAwesomeIcons.childReaching; }
                    else if (iconStr == 'book-open') { icon = FontAwesomeIcons.bookOpen; }
                    else if (iconStr == 'film') { icon = FontAwesomeIcons.film; }
                    else if (iconStr == 'music') { icon = FontAwesomeIcons.music; }
                    else if (iconStr == 'handshake') { icon = FontAwesomeIcons.handshake; }
                    else if (iconStr == 'briefcase') { icon = FontAwesomeIcons.briefcase; }
                    else if (iconStr == 'users') { icon = FontAwesomeIcons.users; }
                    else if (iconStr == 'laptop-code') { icon = FontAwesomeIcons.laptopCode; }
                    else if (iconStr == 'square-parking') { icon = FontAwesomeIcons.squareParking; }
                    else if (iconStr == 'utensils') { icon = FontAwesomeIcons.utensils; }
                    else if (iconStr == 'mug-hot') { icon = FontAwesomeIcons.mugHot; }
                    else if (iconStr == 'kit-medical') { icon = FontAwesomeIcons.kitMedical; }
                    else if (iconStr == 'shop') { icon = FontAwesomeIcons.shop; }
                    else if (iconStr == 'paw') { icon = FontAwesomeIcons.paw; }
                    else if (iconStr == 'ellipsis') { icon = FontAwesomeIcons.ellipsis; }
                    else {
                      final lower = option.toLowerCase();
                      if (lower.contains('birthday')) { icon = FontAwesomeIcons.cakeCandles; }
                      else if (lower.contains('wedding') || lower.contains('anniversary')) { icon = FontAwesomeIcons.solidHeart; }
                      else if (lower.contains('meeting') || lower.contains('corporate')) { icon = FontAwesomeIcons.briefcase; }
                      else if (lower.contains('reception')) { icon = FontAwesomeIcons.users; }
                      else if (lower.contains('practice')) { icon = FontAwesomeIcons.dumbbell; }
                      else if (lower.contains('tournament')) { icon = FontAwesomeIcons.trophy; }
                      else if (lower.contains('other')) { icon = FontAwesomeIcons.ellipsis; }
                    }
                    
                    return InkWell(
                      onTap: () {
                        setSheetState(() {
                          tempPurpose = option;
                          if (option != 'Other') {
                            tempCustom = null;
                          }
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected ? Theme.of(context).colorScheme.error.withValues(alpha: 0.1) : Theme.of(context).colorScheme.surface,
                          border: Border.all(color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).dividerColor, width: 1.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FaIcon(icon, color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.primary, size: 16),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                option,
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                  color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.primary,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                if (tempPurpose == 'Other') ...[
                  SizedBox(height: 20),
                  TextFormField(
                    initialValue: tempCustom,
                    onChanged: (val) => tempCustom = val,
                    decoration: InputDecoration(
                      hintText: 'Please specify purpose',
                      hintStyle: TextStyle(fontFamily: 'Poppins', fontSize: 13, color: Theme.of(context).textTheme.bodyMedium?.color),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Theme.of(context).dividerColor, width: 1.2)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Theme.of(context).dividerColor, width: 1.2)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 1.5)),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface,
                    ),
                  ),
                ],
                SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _bookingPurpose = tempPurpose;
                      _customBookingPurpose = tempCustom;
                    });
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text('Confirm', style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.surface)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _buildMeetingRoomPickerSheet({
    required List<AmenityModel> amenities,
    String? selectedName,
    required ValueChanged<AmenityModel> onSelected,
  }) {
    bool isSheetClosing = false;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showAsmitaBottomSheet(
      context: context,
      title: 'Select Meeting Room / Space',
      isScrollControlled: true,
      contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.65,
        ),
        child: ListView.separated(
          shrinkWrap: true,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          itemCount: amenities.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final amenity = amenities[index];
            final isSelected = selectedName == amenity.name;

            // Extract floor from customFields or name
            String? floorText;
            try {
              final cf = amenity.customFields;
              if (cf.isNotEmpty) {
                final flEntry = cf.firstWhere(
                  (c) => c['key'] == 'floor' || c['label']?.toString().toLowerCase() == 'floor',
                  orElse: () => <String, dynamic>{},
                );
                if (flEntry['value'] != null) {
                  floorText = 'Floor ${flEntry['value']}';
                }
              }
            } catch (_) {}

            if (floorText == null) {
              final nameMatch = RegExp(r'Floor\s*(\d+|G)', caseSensitive: false).firstMatch(amenity.name);
              if (nameMatch != null) {
                final fNum = nameMatch.group(1);
                floorText = fNum?.toUpperCase() == 'G' ? 'Ground Floor' : 'Floor $fNum';
              } else if (amenity.name.contains('Boardroom')) {
                floorText = 'Floor 1';
              } else if (amenity.name.contains('Conference')) {
                floorText = 'Floor 2';
              }
            }

            // Clean display name by trimming any redundant trailing "(Floor X)"
            final displayName = amenity.name.replaceAll(RegExp(r'\s*\(Floor\s*\d+\)', caseSensitive: false), '').trim();

            IconData icon = Icons.meeting_room_rounded;
            final lower = amenity.name.toLowerCase();
            if (lower.contains('conference') || lower.contains('meeting')) {
              icon = Icons.groups_rounded;
            } else if (lower.contains('desk') || lower.contains('pod')) {
              icon = Icons.desk_rounded;
            }

            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  if (!isSheetClosing) {
                    isSheetClosing = true;
                    onSelected(amenity);
                    Navigator.pop(context);
                  }
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Theme.of(context).colorScheme.primary.withValues(alpha: isDark ? 0.18 : 0.06)
                        : (isDark ? const Color(0xFF1E293B) : Colors.white),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                      width: isSelected ? 1.6 : 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.02),
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, color: Theme.of(context).colorScheme.primary, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    displayName,
                                    style: TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 13.5,
                                      color: Theme.of(context).colorScheme.primary,
                                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                      letterSpacing: -0.2,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (floorText != null) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF334155)
                                          : const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: isDark
                                            ? const Color(0xFF475569)
                                            : const Color(0xFFCBD5E1),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Text(
                                      floorText,
                                      style: TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E40AF),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (amenity.capacity != null && amenity.capacity! > 0) ...[
                              const SizedBox(height: 3),
                              Text(
                                'Capacity: up to ${amenity.capacity} people',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  color: Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.75),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 8),
                        Icon(Icons.check_circle_rounded, color: Theme.of(context).colorScheme.primary, size: 20),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _buildOptionPickerSheet({
    required String title,
    required List<String> options,
    String? selectedValue,
    required ValueChanged<String> onSelected,
  }) {
    bool isSheetClosing = false;
    showAsmitaBottomSheet(
      context: context,
      title: title,
      isScrollControlled: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  itemCount: options.length,
                  itemBuilder: (context, index) {
                    final option = options[index];
                    final isSelected = selectedValue == option;

                    IconData icon = Icons.event_note_rounded;
                    final lower = option.toLowerCase();
                    if (lower.contains('birthday')) {
                      icon = Icons.cake_rounded;
                    } else if (lower.contains('wedding') || lower.contains('anniversary') || lower.contains('engagement')) {
                      icon = Icons.favorite_rounded;
                    } else if (lower.contains('boardroom')) {
                      icon = Icons.meeting_room_rounded;
                    } else if (lower.contains('conference') || lower.contains('meeting')) {
                      icon = Icons.groups_rounded;
                    } else if (lower.contains('corporate') || lower.contains('business')) {
                      icon = Icons.business_center_rounded;
                    } else if (lower.contains('desk') || lower.contains('pod')) {
                      icon = Icons.desk_rounded;
                    } else if (lower.contains('reception')) {
                      icon = Icons.people_alt_rounded;
                    } else if (lower.contains('religious')) {
                      icon = Icons.brightness_high_rounded;
                    } else if (lower.contains('am') || lower.contains('pm')) {
                      icon = Icons.schedule_rounded;
                    } else if (lower.contains('group')) {
                      icon = Icons.groups_rounded;
                    } else if (lower.contains('private')) {
                      icon = Icons.person_rounded;
                    } else if (lower.contains('beginner')) {
                      icon = Icons.battery_1_bar_rounded;
                    } else if (lower.contains('intermediate')) {
                      icon = Icons.battery_4_bar_rounded;
                    } else if (lower.contains('advanced')) {
                      icon = Icons.battery_full_rounded;
                    }

                    return Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        onTap: () {
                          if (!isSheetClosing) {
                            isSheetClosing = true;
                            onSelected(option);
                            Navigator.pop(context);
                          }
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            color: isSelected ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.05) : Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).dividerColor,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(icon, color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.primary, size: 22),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  option, 
                                  style: TextStyle(
                                    fontFamily: 'Poppins', 
                                    fontSize: 14, 
                                    color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.primary, 
                                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500
                                  ),
                                ),
                              ),
                              if (isSelected) Icon(Icons.check_circle_rounded, color: Theme.of(context).colorScheme.primary, size: 20),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // REUSABLE COMPONENTS
  // =========================================================================
  Widget _buildBottomSheetTrigger({String? label, required String value, required VoidCallback onTap}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null) Padding(padding: EdgeInsets.only(bottom: 6.0), child: Text(label, style: TextStyle(fontFamily: 'Poppins', fontSize: 12, color: Theme.of(context).textTheme.bodyLarge?.color))),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14), 
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, border: Border.all(color: Theme.of(context).dividerColor, width: 1.2), borderRadius: BorderRadius.circular(12)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.primary))),
                Icon(Icons.arrow_drop_down_rounded, color: Theme.of(context).colorScheme.primary, size: 24),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPrimaryButton({required String label, VoidCallback? onPressed}) {
    final isSubmitting = context.watch<AmenitiesBloc>().state.isSubmittingBooking;
    final isDisabled = _isClosing || isSubmitting;
    
    return SizedBox(
      width: double.infinity,
      height: 52, 
      child: ElevatedButton(
        onPressed: isDisabled ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.primary,
          disabledBackgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.7),
          disabledForegroundColor: Theme.of(context).colorScheme.onPrimary.withValues(alpha: 0.7),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), 
          elevation: 0
        ),
        child: isDisabled
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Text(label, style: TextStyle(fontFamily: 'Montserrat', color: Theme.of(context).colorScheme.surface, fontWeight: FontWeight.w700, fontSize: 15)),
      ),
    );
  }

  void _applyDefaultSlotForAmenity(AmenityModel? amenity) {
    if (amenity == null) return;
    final openTod = _parseTimeOfDay(
      amenity.openingTime,
      const TimeOfDay(hour: 9, minute: 0),
    );
    final closeTod = _parseTimeOfDay(
      amenity.closingTime,
      const TimeOfDay(hour: 19, minute: 0),
    );
    final openMins = openTod.hour * 60 + openTod.minute;
    final closeMins = closeTod.hour * 60 + closeTod.minute;
    final slotMins = amenity.slotDurationMinutes < 60
        ? 60
        : amenity.slotDurationMinutes;
    final now = DateTime.now().add(const Duration(minutes: 30));
    final roundedNowMins = ((now.hour * 60 + now.minute + 29) ~/ 30) * 30;
    int startMins = roundedNowMins < openMins ? openMins : roundedNowMins;
    if (startMins + slotMins > closeMins) {
      startMins = openMins;
    }
    if (startMins + slotMins <= closeMins) {
      final s = TimeOfDay(hour: (startMins ~/ 60) % 24, minute: startMins % 60);
      final e = TimeOfDay(
        hour: ((startMins + slotMins) ~/ 60) % 24,
        minute: (startMins + slotMins) % 60,
      );
      _selectedTimeSlot = '${_formatTod(s)} - ${_formatTod(e)}';
    }
  }

  Widget _buildAmenityRulesCard(String rulesText) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E293B).withValues(alpha: 0.7)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Room Rules & Guidelines',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  rulesText,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  AmenityModel? _resolveSelectedAmenity() {
    try {
      final amenities = context.read<AmenitiesBloc>().state.amenities;
      if (_selectedAmenityId != null) {
        final byId =
            amenities.where((a) => a.amenityId == _selectedAmenityId).toList();
        if (byId.isNotEmpty) return byId.first;
      }
      if (_selectedFacility.isNotEmpty) {
        final byName = amenities
            .where((a) => a.name.toLowerCase() == _selectedFacility.toLowerCase())
            .toList();
        if (byName.isNotEmpty) return byName.first;
      }
    } catch (_) {}
    return widget.initialAmenity;
  }

  TimeOfDay _parseTimeOfDay(String? raw, TimeOfDay fallback) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    final upper = raw.trim().toUpperCase();
    final isAm = upper.contains('AM');
    final isPm = upper.contains('PM');
    final parts = upper.split(':');
    if (parts.length < 2) return fallback;
    var h = int.tryParse(parts[0].replaceAll(RegExp(r'\D'), ''));
    final m = int.tryParse(parts[1].replaceAll(RegExp(r'\D'), ''));
    if (h == null || m == null || m < 0 || m > 59) return fallback;
    if (isPm && h < 12) h += 12;
    if (isAm && h == 12) h = 0;
    if (h < 0 || h > 23) return fallback;
    return TimeOfDay(hour: h, minute: m);
  }

  String _formatTod(TimeOfDay t) {
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final m = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $period';
  }

  void _showTimePickerSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeAmenity = _resolveSelectedAmenity();
    final openTime = _parseTimeOfDay(
      activeAmenity?.openingTime,
      const TimeOfDay(hour: 9, minute: 0),
    );
    final closeTime = _parseTimeOfDay(
      activeAmenity?.closingTime,
      const TimeOfDay(hour: 19, minute: 0),
    );
    final openMins = openTime.hour * 60 + openTime.minute;
    final closeMins = closeTime.hour * 60 + closeTime.minute;

    // Enforce minimum 60-minute booking for meeting rooms while honoring admin slot_duration_minutes & max_booking_hours
    final adminSlotMins = activeAmenity?.slotDurationMinutes ?? 60;
    final minSlotMins = adminSlotMins < 60 ? 60 : adminSlotMins;
    final maxBookingMins =
        ((activeAmenity?.maxBookingHours != null &&
                    activeAmenity!.maxBookingHours! > 0)
                ? activeAmenity.maxBookingHours! * 60
                : 180)
            .clamp(minSlotMins, 12 * 60);

    final List<Map<String, dynamic>> durationOptions = [];
    for (int m = minSlotMins; m <= maxBookingMins; m += 30) {
      final hrs = m / 60.0;
      final label = hrs == hrs.roundToDouble()
          ? '${hrs.toInt()} ${hrs.toInt() == 1 ? 'Hr' : 'Hrs'}'
          : '${hrs.toStringAsFixed(1)} Hrs';
      durationOptions.add({'label': label, 'minutes': m});
    }
    if (durationOptions.isEmpty) {
      durationOptions.add({'label': '1 Hr', 'minutes': 60});
    }

    int durationMinutes = durationOptions.first['minutes'] as int;

    List<TimeOfDay> buildSlotBatches(int durMinutes) {
      final List<TimeOfDay> list = [];
      final stepMins = minSlotMins > 60 ? minSlotMins : 30;
      for (int m = openMins; m + durMinutes <= closeMins; m += stepMins) {
        list.add(TimeOfDay(hour: (m ~/ 60) % 24, minute: m % 60));
      }
      return list;
    }

    bool isSlotBooked(TimeOfDay start, int durMinutes) {
      if (activeAmenity == null || activeAmenity.bookedSlots.isEmpty) {
        return false;
      }
      final targetDate = _bookingDate ?? DateTime.now();
      final candidateStart = DateTime(
        targetDate.year,
        targetDate.month,
        targetDate.day,
        start.hour,
        start.minute,
      );
      final candidateEnd = candidateStart.add(Duration(minutes: durMinutes));
      for (final booked in activeAmenity.bookedSlots) {
        if (booked.startTime == null || booked.endTime == null) continue;
        final bStart = booked.startTime!.toLocal();
        final bEnd = booked.endTime!.toLocal();
        if (bStart.year == targetDate.year &&
            bStart.month == targetDate.month &&
            bStart.day == targetDate.day) {
          if (candidateStart.isBefore(bEnd) && candidateEnd.isAfter(bStart)) {
            return true;
          }
        }
      }
      return false;
    }

    String formatSlot(TimeOfDay start, int durMinutes) {
      final endMinutes = start.hour * 60 + start.minute + durMinutes;
      final end = TimeOfDay(
        hour: (endMinutes ~/ 60) % 24,
        minute: endMinutes % 60,
      );
      return '${_formatTod(start)} - ${_formatTod(end)}';
    }

    final maxHrsText = maxBookingMins ~/ 60;
    final subtitleText =
        '${_formatTod(openTime)} - ${_formatTod(closeTime)} • Min ${minSlotMins ~/ 60} hr, Max $maxHrsText ${maxHrsText == 1 ? 'hr' : 'hrs'}';

    showAsmitaBottomSheet(
      context: context,
      title: 'Select Meeting Time Slot',
      subtitle: subtitleText,
      isScrollControlled: true,
      maxHeightFactor: 0.78,
      contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      child: StatefulBuilder(
        builder: (ctx, setSheetState) {
          final slotBatches = buildSlotBatches(durationMinutes);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (durationOptions.length > 1)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
                  child: Row(
                    children: durationOptions.map((opt) {
                      final mins = opt['minutes'] as int;
                      final label = opt['label'] as String;
                      final selected = durationMinutes == mins;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            label,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? Colors.white
                                  : (isDark ? Colors.white70 : AsmitaPalette.deepNavy),
                            ),
                          ),
                          selected: selected,
                          selectedColor: Theme.of(context).colorScheme.primary,
                          backgroundColor: isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFF1F5F9),
                          side: BorderSide(
                            color: selected
                                ? Theme.of(context).colorScheme.primary
                                : (isDark
                                    ? const Color(0xFF334155)
                                    : const Color(0xFFCBD5E1)),
                          ),
                          onSelected: (_) {
                            setSheetState(() => durationMinutes = mins);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.52,
                ),
                child: slotBatches.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Text(
                          'No available slots within room operating hours.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            color: Theme.of(context).textTheme.bodyMedium?.color,
                          ),
                        ),
                      )
                    : GridView.builder(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 2.8,
                  ),
                  itemCount: slotBatches.length,
                  itemBuilder: (ctx, index) {
                    final slotTime = slotBatches[index];
                    final slotString = formatSlot(slotTime, durationMinutes);
                    final singleStart = slotString.split(' - ').first;
                    final booked = isSlotBooked(slotTime, durationMinutes);

                    final isSelected = !booked &&
                        (_selectedTimeSlot == slotString ||
                            _selectedTimeSlot == singleStart);

            return InkWell(
              onTap: booked
                  ? null
                  : () {
                      setState(() {
                        _selectedTimeSlot = slotString;
                      });
                      Navigator.pop(ctx);
                    },
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: booked
                      ? (isDark
                          ? const Color(0xFF0F172A)
                          : const Color(0xFFF1F5F9))
                      : isSelected
                          ? Theme.of(context).colorScheme.primary.withValues(alpha: isDark ? 0.2 : 0.08)
                          : (isDark ? const Color(0xFF1E293B) : Colors.white),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: booked
                        ? (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0))
                        : isSelected
                            ? Theme.of(context).colorScheme.primary
                            : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                    width: isSelected ? 1.8 : 1.0,
                  ),
                  boxShadow: booked
                      ? []
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.02),
                            blurRadius: 3,
                            offset: const Offset(0, 1),
                          ),
                        ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      booked ? Icons.block_rounded : Icons.schedule_rounded,
                      size: 15,
                      color: booked
                          ? (isDark ? Colors.white24 : Colors.black26)
                          : isSelected
                              ? Theme.of(context).colorScheme.primary
                              : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        slotString,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          decoration: booked ? TextDecoration.lineThrough : null,
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                          color: isSelected
                              ? Theme.of(context).colorScheme.primary
                              : (isDark ? Colors.white : const Color(0xFF1E293B)),
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (isSelected) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.check_circle_rounded, size: 14, color: Theme.of(context).colorScheme.primary),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
            ],
          );
        },
      ),
    );
  }
}

class _FacilityTicketCardClipper extends CustomClipper<Path> {
  final double borderRadius;
  final double notchRadius;
  final double bottomSectionHeight;

  const _FacilityTicketCardClipper({
    this.borderRadius = 18,
    this.notchRadius = 9,
    this.bottomSectionHeight = 82,
  });

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    final r = borderRadius;
    final nr = notchRadius;
    final notchY = (h - bottomSectionHeight).clamp(r + nr + 8, h - r - nr - 8);

    return Path()
      ..moveTo(r, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, notchY - nr)
      ..arcToPoint(
        Offset(w, notchY + nr),
        radius: Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, notchY + nr)
      ..arcToPoint(
        Offset(0, notchY - nr),
        radius: Radius.circular(nr),
        clockwise: false,
      )
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant _FacilityTicketCardClipper oldClipper) =>
      oldClipper.borderRadius != borderRadius ||
      oldClipper.notchRadius != notchRadius ||
      oldClipper.bottomSectionHeight != bottomSectionHeight;
}