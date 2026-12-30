import 'dart:convert';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/design_system.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/asmita_bottom_sheet.dart';
import '../../../core/widgets/asmita_primary_header.dart';
import '../../../core/widgets/asmita_toast.dart';
import '../data/vendor_shipment_repository.dart';

class VendorShipmentsScreen extends StatefulWidget {
  final int societyId;

  const VendorShipmentsScreen({super.key, required this.societyId});

  static Future<void> open(BuildContext context, {required int societyId}) {
    return Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VendorShipmentsScreen(societyId: societyId),
      ),
    );
  }

  @override
  State<VendorShipmentsScreen> createState() => _VendorShipmentsScreenState();
}

class _VendorShipmentsScreenState extends State<VendorShipmentsScreen> {
  final _repo = VendorShipmentRepository();
  final _picker = ImagePicker();
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _shipments = [];
  bool _loading = true;
  String _statusFilter = 'ALL';
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadShipments();
  }

  Future<void> _loadShipments() async {
    setState(() => _loading = true);
    try {
      final list = await _repo.fetchShipments(
        societyId: widget.societyId,
        status: _statusFilter,
      );
      if (!mounted) return;
      setState(() {
        _shipments = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      AsmitaToast.show(
        context,
        message: 'Failed to load shipments.',
        type: AsmitaToastType.error,
      );
    }
  }

  Future<String?> _captureImageAsDataUrl() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 65,
      maxWidth: 1280,
    );
    if (file == null) return null;
    final bytes = await File(file.path).readAsBytes();
    return 'data:image/jpeg;base64,${base64Encode(bytes)}';
  }

  InputDecoration _fieldDecoration(
    BuildContext context, {
    required String label,
    required IconData icon,
    String? hint,
    Widget? suffixIcon,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor =
        isDark ? AsmitaPalette.borderGreyDark : const Color(0xFFE2E8F0);
    return InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: isDark ? AsmitaPalette.surfaceDark : const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      prefixIcon: Icon(
        icon,
        size: 19,
        color: AsmitaPalette.textSecondary(context),
      ),
      suffixIcon: suffixIcon,
      labelStyle: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 13,
        color: AsmitaPalette.textSecondary(context),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: Theme.of(context).colorScheme.primary,
          width: 1.4,
        ),
      ),
    );
  }

  Future<String?> _showOptionPickerSheet(
    BuildContext context, {
    required String title,
    required List<String> options,
    required String selected,
  }) {
    final initialIndex = options.indexOf(selected);
    int currentIndex = initialIndex >= 0 ? initialIndex : 0;
    final scrollController = FixedExtentScrollController(initialItem: currentIndex);

    return showAsmitaBottomSheet<String>(
      context: context,
      title: title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 190,
            child: CupertinoPicker(
              scrollController: scrollController,
              itemExtent: 42,
              magnification: 1.1,
              useMagnifier: true,
              selectionOverlay: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25),
                  ),
                ),
              ),
              onSelectedItemChanged: (i) => currentIndex = i,
              children: options
                  .map(
                    (opt) => Center(
                      child: Text(
                        opt,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: AsmitaPalette.textPrimary(context),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 14),
          AppButton(
            label: 'Confirm Selection',
            icon: Icons.check_rounded,
            onPressed: () => Navigator.pop(context, options[currentIndex]),
          ),
        ],
      ),
    );
  }

  Widget _buildPickerField(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor =
        isDark ? AsmitaPalette.borderGreyDark : const Color(0xFFE2E8F0);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          filled: true,
          fillColor: isDark ? AsmitaPalette.surfaceDark : const Color(0xFFF8FAFC),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          prefixIcon: Icon(
            icon,
            size: 19,
            color: AsmitaPalette.textSecondary(context),
          ),
          suffixIcon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AsmitaPalette.textSecondary(context),
          ),
          labelStyle: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            color: AsmitaPalette.textSecondary(context),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor),
          ),
        ),
        child: Text(
          value,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            color: AsmitaPalette.textPrimary(context),
          ),
        ),
      ),
    );
  }

  Future<void> _openCheckInSheet() async {
    final vendorCtrl = TextEditingController();
    final driverCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final materialCtrl = TextEditingController(text: 'Cement');
    final notesCtrl = TextEditingController();
    String selectedMaterial = 'Cement';
    String? vehiclePhoto;
    String? beforePhoto;
    String? challanPhoto;
    bool saving = false;
    bool showVendorSuggestions = false;

    const materials = ['Cement', 'Steel', 'Sand', 'Bricks', 'Aggregates', 'Others'];

    final knownVendors = _shipments
        .map((s) => (s['vendor_name'] ?? '').toString().trim())
        .where((v) => v.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    await showAsmitaBottomSheet<void>(
      context: context,
      title: 'Check In Vendor Shipment',
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: StatefulBuilder(
        builder: (ctx, setModalState) {
          final query = vendorCtrl.text.trim().toLowerCase();
          final suggestions = query.length < 3
              ? const <String>[]
              : knownVendors
                  .where((v) => v.toLowerCase().contains(query) && v.toLowerCase() != query)
                  .take(5)
                  .toList();

          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                top: 10,
                bottom: MediaQuery.viewInsetsOf(ctx).bottom + 12,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: vendorCtrl,
                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                    onChanged: (_) =>
                        setModalState(() => showVendorSuggestions = true),
                    decoration: _fieldDecoration(
                      ctx,
                      label: 'Vendor / Supplier Name',
                      icon: Icons.storefront_rounded,
                      hint: 'e.g. UltraTech Cement',
                    ),
                  ),
                  if (showVendorSuggestions && suggestions.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: Theme.of(ctx).brightness == Brightness.dark
                            ? AsmitaPalette.surfaceDark
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(ctx).brightness == Brightness.dark
                              ? AsmitaPalette.borderGreyDark
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Suggestions',
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AsmitaPalette.textSecondary(ctx),
                                  ),
                                ),
                                InkWell(
                                  onTap: () =>
                                      setModalState(() => showVendorSuggestions = false),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: AsmitaPalette.textSecondary(ctx),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ...suggestions.map(
                            (s) => InkWell(
                              onTap: () => setModalState(() {
                                vendorCtrl.text = s;
                                vendorCtrl.selection = TextSelection.fromPosition(
                                  TextPosition(offset: s.length),
                                );
                                showVendorSuggestions = false;
                              }),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.history_rounded,
                                      size: 15,
                                      color: AsmitaPalette.textSecondary(ctx),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        s,
                                        style: TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 13,
                                          color: AsmitaPalette.textPrimary(ctx),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  _buildPhotoTile(
                    ctx,
                    title: 'Vehicle Number Photo *',
                    subtitle: vehiclePhoto != null
                        ? 'Captured — tap to retake'
                        : 'Capture number plate photo',
                    icon: Icons.directions_car_rounded,
                    captured: vehiclePhoto != null,
                    onTap: () async {
                      final dataUrl = await _captureImageAsDataUrl();
                      if (dataUrl != null) {
                        setModalState(() => vehiclePhoto = dataUrl);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: driverCtrl,
                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                    decoration: _fieldDecoration(
                      ctx,
                      label: 'Driver Name',
                      icon: Icons.person_rounded,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                    decoration: _fieldDecoration(
                      ctx,
                      label: 'Driver Phone',
                      icon: Icons.phone_rounded,
                      hint: '10-digit mobile number',
                    ).copyWith(
                      prefixText: '+91 ',
                      prefixStyle: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AsmitaPalette.textPrimary(ctx),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildPickerField(
                    ctx,
                    label: 'Material Type *',
                    value: selectedMaterial,
                    icon: Icons.inventory_2_rounded,
                    onTap: () async {
                      final picked = await _showOptionPickerSheet(
                        ctx,
                        title: 'Select Material Type',
                        options: materials,
                        selected: selectedMaterial,
                      );
                      if (picked != null) {
                        setModalState(() {
                          selectedMaterial = picked;
                          materialCtrl.text = picked == 'Others' ? '' : picked;
                        });
                      }
                    },
                  ),
                  if (selectedMaterial == 'Others') ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: materialCtrl,
                      style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                      decoration: _fieldDecoration(
                        ctx,
                        label: 'Specify Material Name *',
                        icon: Icons.edit_rounded,
                        hint: 'e.g. Plywood, Paint, Electrical Cable',
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  _buildPhotoTile(
                    ctx,
                    title: beforePhoto != null
                        ? 'Before-Unloading Photo Captured'
                        : 'Photo Before Unloading *',
                    subtitle: 'Mandatory live image proof',
                    captured: beforePhoto != null,
                    icon: Icons.camera_alt_rounded,
                    onTap: () async {
                      final dataUrl = await _captureImageAsDataUrl();
                      if (dataUrl != null) {
                        setModalState(() => beforePhoto = dataUrl);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildPhotoTile(
                    ctx,
                    title: challanPhoto != null
                        ? 'Delivery Receipt Photo Attached'
                        : 'Delivery Receipt Photo (Optional)',
                    subtitle: 'Capture challan or PO copy if available',
                    captured: challanPhoto != null,
                    icon: Icons.receipt_long_rounded,
                    onTap: () async {
                      final dataUrl = await _captureImageAsDataUrl();
                      if (dataUrl != null) {
                        setModalState(() => challanPhoto = dataUrl);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesCtrl,
                    minLines: 3,
                    maxLines: 5,
                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                    decoration: _fieldDecoration(
                      ctx,
                      label: 'Notes (Optional)',
                      icon: Icons.notes_rounded,
                      hint: 'Add remarks about the shipment...',
                    ),
                  ),
                  const SizedBox(height: 18),
                  AppButton(
                    label: saving ? 'Recording...' : 'Record Shipment',
                    icon: Icons.login_rounded,
                    isLoading: saving,
                    onPressed: saving
                        ? null
                        : () async {
                            final phone = phoneCtrl.text.trim();
                            if (phone.isNotEmpty &&
                                !RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) {
                              AsmitaToast.show(
                                ctx,
                                message:
                                    'Enter a valid 10-digit Indian mobile number.',
                                type: AsmitaToastType.error,
                              );
                              return;
                            }
                            if (vehiclePhoto == null ||
                                materialCtrl.text.trim().isEmpty ||
                                beforePhoto == null) {
                              AsmitaToast.show(
                                ctx,
                                message:
                                    'Vehicle photo, material, and before-unloading photo are required.',
                                type: AsmitaToastType.error,
                              );
                              return;
                            }
                            setModalState(() => saving = true);
                            try {
                              await _repo.checkInShipment(
                                societyId: widget.societyId,
                                vendorName: vendorCtrl.text,
                                driverName: driverCtrl.text,
                                driverPhone: phoneCtrl.text,
                                vehicleNumber: 'Captured via Photo',
                                materialType: materialCtrl.text,
                                quantityValue: 0,
                                quantityUnit: 'Pending',
                                photoBeforeUnloadingUrl: beforePhoto!,
                                challanPhotoUrl: challanPhoto,
                                notes: notesCtrl.text,
                              );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              _loadShipments();
                            } catch (e) {
                              setModalState(() => saving = false);
                              AsmitaToast.show(
                                ctx,
                                message: e.toString().replaceFirst('Exception: ', ''),
                                type: AsmitaToastType.error,
                              );
                            }
                          },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPhotoTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required bool captured,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = captured ? const Color(0xFF16A34A) : Theme.of(context).colorScheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: captured
              ? const Color(0xFF16A34A).withValues(alpha: 0.08)
              : (isDark ? AsmitaPalette.surfaceDark : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: captured
                ? const Color(0xFF16A34A).withValues(alpha: 0.45)
                : (isDark ? AsmitaPalette.borderGreyDark : const Color(0xFFE2E8F0)),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                captured ? Icons.check_circle_rounded : icon,
                color: accent,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: captured
                          ? const Color(0xFF16A34A)
                          : AsmitaPalette.textPrimary(context),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      color: AsmitaPalette.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: AsmitaPalette.textSecondary(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openMeasureSheet(Map<String, dynamic> item) async {
    final qtyCtrl = TextEditingController(
      text: item['quantity_value']?.toString() ?? '',
    );
    final notesCtrl = TextEditingController();
    final unit = item['quantity_unit']?.toString() ?? 'Units';
    String? afterPhoto;
    bool saving = false;

    await showAsmitaBottomSheet<void>(
      context: context,
      title: 'Measure & Attach Proof',
      child: StatefulBuilder(
        builder: (ctx, setModalState) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${item['vehicle_number']} • ${item['material_type']}',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AsmitaPalette.textSecondary(ctx),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                decoration: _fieldDecoration(
                  ctx,
                  label: 'Measured Quantity ($unit) *',
                  icon: Icons.numbers_rounded,
                ),
              ),
              const SizedBox(height: 12),
              _buildPhotoTile(
                ctx,
                title: afterPhoto != null
                    ? 'After-Measuring Photo Captured'
                    : 'Photo After Measuring *',
                subtitle: 'Mandatory live image proof',
                captured: afterPhoto != null,
                icon: Icons.camera_alt_rounded,
                onTap: () async {
                  final dataUrl = await _captureImageAsDataUrl();
                  if (dataUrl != null) {
                    setModalState(() => afterPhoto = dataUrl);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                minLines: 3,
                maxLines: 5,
                style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                decoration: _fieldDecoration(
                  ctx,
                  label: 'Measurement Notes (Optional)',
                  icon: Icons.notes_rounded,
                ),
              ),
              const SizedBox(height: 18),
              AppButton(
                label: saving ? 'Saving...' : 'Save Measurement Proof',
                isLoading: saving,
                onPressed: saving
                    ? null
                    : () async {
                        final qty = double.tryParse(qtyCtrl.text.trim());
                        if (qty == null || qty <= 0 || afterPhoto == null) {
                          AsmitaToast.show(
                            ctx,
                            message:
                                'Measured quantity and after-measuring photo are required.',
                            type: AsmitaToastType.error,
                          );
                          return;
                        }
                        setModalState(() => saving = true);
                        try {
                          await _repo.submitMeasurement(
                            shipmentId: item['id'] as int,
                            measuredQuantityValue: qty,
                            measuredQuantityUnit: unit,
                            photoAfterMeasuringUrl: afterPhoto!,
                            notes: notesCtrl.text,
                          );
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          _loadShipments();
                        } catch (e) {
                          setModalState(() => saving = false);
                          AsmitaToast.show(
                            ctx,
                            message: e.toString().replaceFirst('Exception: ', ''),
                            type: AsmitaToastType.error,
                          );
                        }
                      },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _markExit(int id) async {
    try {
      await _repo.markExit(id);
      _loadShipments();
    } catch (e) {
      if (!mounted) return;
      AsmitaToast.show(
        context,
        message: 'Failed to record truck exit.',
        type: AsmitaToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final cardBg = isDark ? AsmitaPalette.surfaceDark : Colors.white;
    final borderColor =
        isDark ? AsmitaPalette.borderGreyDark : const Color(0xFFE2E8F0);

    final totalCount = _shipments.length;
    final checkedInCount =
        _shipments.where((s) => s['status']?.toString() == 'CHECKED_IN').length;
    final measuredCount =
        _shipments.where((s) => s['status']?.toString() == 'MEASURED').length;
    final exitedCount =
        _shipments.where((s) => s['status']?.toString() == 'EXITED').length;

    final query = _searchQuery.trim().toLowerCase();
    final visibleShipments = _shipments.where((s) {
      final matchesStatus =
          _statusFilter == 'ALL' || s['status']?.toString() == _statusFilter;
      if (!matchesStatus) return false;
      if (query.isEmpty) return true;
      final hay = [
        s['vehicle_number'],
        s['vendor_name'],
        s['material_type'],
        s['driver_name'],
      ].map((e) => (e ?? '').toString().toLowerCase()).join(' ');
      return hay.contains(query);
    }).toList();

    final tabs = [
      ('ALL', 'Total', totalCount, Icons.local_shipping_rounded, primary),
      ('CHECKED_IN', 'Checked In', checkedInCount, Icons.assignment_late_rounded, const Color(0xFFEF4444)),
      ('MEASURED', 'Measured', measuredCount, Icons.verified_rounded, const Color(0xFF0EA5E9)),
      ('EXITED', 'Exited', exitedCount, Icons.meeting_room_rounded, const Color(0xFF22C55E)),
    ];

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF4F6FA),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCheckInSheet,
        backgroundColor: primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.local_shipping_rounded),
        label: const Text(
          'New Shipment',
          style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          AsmitaPrimaryHeader(
            subtitleOverride: 'Vendor Shipments',
            allowPropertySwitching: false,
            showBackButton: Navigator.canPop(context),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) => setState(() => _searchQuery = val),
              style: const TextStyle(fontFamily: 'Poppins', fontSize: 13.5),
              decoration: InputDecoration(
                hintText: 'Search vehicle, vendor, material, driver...',
                hintStyle: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  color: AsmitaPalette.textSecondary(context),
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: AsmitaPalette.textSecondary(context),
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                isDense: true,
                filled: true,
                fillColor: cardBg,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: primary, width: 1.3),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: List.generate(tabs.length, (idx) {
                final tab = tabs[idx];
                final selected = _statusFilter == tab.$1;
                final accent = tab.$5;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: idx == tabs.length - 1 ? 0 : 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => setState(() => _statusFilter = tab.$1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                        decoration: BoxDecoration(
                          color: selected
                              ? accent.withValues(alpha: isDark ? 0.22 : 0.12)
                              : cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected ? accent : borderColor,
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(tab.$4, size: 18, color: accent),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${tab.$3}',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: selected
                                    ? accent
                                    : AsmitaPalette.textPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tab.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 10.5,
                                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                color: selected
                                    ? accent
                                    : AsmitaPalette.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : visibleShipments.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.local_shipping_outlined,
                                size: 48,
                                color: AsmitaPalette.textSecondary(context)
                                    .withValues(alpha: 0.5),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'No vendor shipments found',
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AsmitaPalette.textPrimary(context),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Tap "New Shipment" below to check in a truck.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12.5,
                                  color: AsmitaPalette.textSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadShipments,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                          itemCount: visibleShipments.length,
                          itemBuilder: (ctx, i) {
                            final item = visibleShipments[i];
                            final status = item['status']?.toString() ?? 'CHECKED_IN';
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          item['vehicle_number']?.toString() ?? '',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                        Chip(
                                          label: Text(
                                            status.replaceAll('_', ' '),
                                            style: const TextStyle(fontSize: 11),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      '${item['material_type']} • Ordered: ${item['quantity_value']} ${item['quantity_unit']}',
                                    ),
                                    if (item['measured_quantity_value'] != null)
                                      Text(
                                        'Measured: ${item['measured_quantity_value']} ${item['measured_quantity_unit'] ?? item['quantity_unit']}',
                                        style: const TextStyle(
                                          color: Colors.green,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        if (status == 'CHECKED_IN')
                                          Expanded(
                                            child: ElevatedButton.icon(
                                              onPressed: () => _openMeasureSheet(item),
                                              icon: const Icon(Icons.camera_alt_rounded, size: 16),
                                              label: const Text('Measure & Proof'),
                                            ),
                                          ),
                                        if (status == 'MEASURED')
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: () => _markExit(item['id'] as int),
                                              icon: const Icon(Icons.logout_rounded, size: 16),
                                              label: const Text('Mark Truck Exit'),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
