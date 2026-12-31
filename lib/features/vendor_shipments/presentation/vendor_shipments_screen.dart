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
  final bool startWithCheckIn;

  const VendorShipmentsScreen({
    super.key,
    required this.societyId,
    this.startWithCheckIn = false,
  });

  static Future<void> open(
    BuildContext context, {
    required int societyId,
    bool startWithCheckIn = false,
  }) {
    return Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VendorShipmentsScreen(
          societyId: societyId,
          startWithCheckIn: startWithCheckIn,
        ),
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
    if (widget.startWithCheckIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openCheckInSheet();
      });
    }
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
    String? driverPhoto;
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
                  _buildPhotoTile(
                    ctx,
                    title: 'Driver Photo *',
                    subtitle: driverPhoto != null
                        ? 'Captured — tap to retake'
                        : 'Capture live driver photo',
                    icon: Icons.person_rounded,
                    captured: driverPhoto != null,
                    onTap: () async {
                      final dataUrl = await _captureImageAsDataUrl();
                      if (dataUrl != null) {
                        setModalState(() => driverPhoto = dataUrl);
                      }
                    },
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
                                driverPhoto == null ||
                                materialCtrl.text.trim().isEmpty ||
                                beforePhoto == null) {
                              AsmitaToast.show(
                                ctx,
                                message:
                                    'Vehicle photo, driver photo, material, and before-unloading photo are required.',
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
                                vehiclePhotoUrl: vehiclePhoto,
                                driverPhotoUrl: driverPhoto,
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
    if (widget.startWithCheckIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openCheckInSheet();
      });
    }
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

  String _formatTime(dynamic raw) {
    if (raw == null) return '—';
    final dt = DateTime.tryParse(raw.toString())?.toLocal();
    if (dt == null) return '—';
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  String _formatDateTime(dynamic raw) {
    if (raw == null) return '—';
    final dt = DateTime.tryParse(raw.toString())?.toLocal();
    if (dt == null) return '—';
    final day = dt.day.toString().padLeft(2, '0');
    final mon = dt.month.toString().padLeft(2, '0');
    return '$day/$mon/${dt.year} • ${_formatTime(raw)}';
  }

  void _openImageLightbox(BuildContext ctx, String title, String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    Widget imageWidget;
    if (trimmed.startsWith('http')) {
      imageWidget = Image.network(
        trimmed,
        fit: BoxFit.contain,
        loadingBuilder: (_, child, progress) {
          if (progress == null) return child;
          return const SizedBox(
            height: 220,
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white,
              ),
            ),
          );
        },
        errorBuilder: (_, _, _) => const SizedBox(
          height: 180,
          child: Center(
            child: Icon(
              Icons.broken_image_rounded,
              color: Colors.white54,
              size: 48,
            ),
          ),
        ),
      );
    } else if (trimmed.startsWith('data:image')) {
      try {
        final base64Part = trimmed.split(',').last;
        imageWidget = Image.memory(
          base64Decode(base64Part),
          fit: BoxFit.contain,
        );
      } catch (_) {
        imageWidget = const Icon(
          Icons.broken_image_rounded,
          color: Colors.white54,
          size: 48,
        );
      }
    } else {
      imageWidget = const Icon(
        Icons.image_not_supported_rounded,
        color: Colors.white54,
        size: 48,
      );
    }

    showDialog<void>(
      context: ctx,
      barrierColor: Colors.black.withValues(alpha: 0.88),
      builder: (dCtx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Theme.of(ctx)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.photo_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Material(
                    color: Colors.white.withValues(alpha: 0.12),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.pop(dCtx),
                      child: const Padding(
                        padding: EdgeInsets.all(7),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: InteractiveViewer(
                  maxScale: 4,
                  child: imageWidget,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.pinch_rounded, size: 14, color: Colors.white70),
                  SizedBox(width: 6),
                  Text(
                    'Pinch to zoom',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailLinkRow(
    BuildContext ctx,
    String label,
    String imageUrl, {
    required IconData icon,
    bool showDivider = true,
  }) {
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
    final hasPhoto = imageUrl.trim().isNotEmpty;
    final primary = Theme.of(ctx).colorScheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 16, color: AsmitaPalette.textSecondary(ctx)),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12.5,
                  color: AsmitaPalette.textSecondary(ctx),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: hasPhoto
                      ? InkWell(
                          onTap: () => _openImageLightbox(ctx, label, imageUrl),
                          borderRadius: BorderRadius.circular(6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.photo_rounded, size: 15, color: primary),
                              const SizedBox(width: 4),
                              Text(
                                'View Photo',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: primary,
                                  decoration: TextDecoration.underline,
                                  decorationColor: primary,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Text(
                          '—',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AsmitaPalette.textPrimary(ctx),
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            color: isDark
                ? AsmitaPalette.borderGreyDark
                : const Color(0xFFE2E8F0),
          ),
      ],
    );
  }

  Widget _detailRow(
    BuildContext ctx,
    String label,
    String value, {
    IconData? icon,
    bool showDivider = true,
  }) {
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: AsmitaPalette.textSecondary(ctx),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12.5,
                  color: AsmitaPalette.textSecondary(ctx),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value.isEmpty ? '—' : value,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AsmitaPalette.textPrimary(ctx),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            color: isDark
                ? AsmitaPalette.borderGreyDark
                : const Color(0xFFE2E8F0),
          ),
      ],
    );
  }

  Widget _detailSectionCard(BuildContext ctx, List<Widget> children) {
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: BoxDecoration(
        color: isDark ? AsmitaPalette.surfaceDark : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? AsmitaPalette.borderGreyDark
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  Future<void> _openDetailsSheet(Map<String, dynamic> item) async {
    final vendor = (item['vendor_name'] ?? '').toString().trim();
    final material = (item['material_type'] ?? '—').toString().trim();
    final driver = (item['driver_name'] ?? '—').toString().trim();
    final phone = (item['driver_phone'] ?? '').toString().trim();
    final notes = (item['notes'] ?? '').toString().trim();
    final status = (item['status'] ?? 'CHECKED_IN').toString();
    final statusColor = status == 'EXITED'
        ? const Color(0xFF22C55E)
        : status == 'MEASURED'
            ? const Color(0xFF0EA5E9)
            : const Color(0xFFEF4444);
    final statusLabel = status == 'EXITED'
        ? 'Exited'
        : status == 'MEASURED'
            ? 'Measured'
            : 'Checked In';
    final qtyVal = double.tryParse('${item['quantity_value'] ?? 0}') ?? 0;
    final qtyUnit = (item['quantity_unit'] ?? '').toString().trim();
    final orderedStr = (qtyVal <= 0 || qtyUnit == 'Pending')
        ? 'Pending measurement'
        : '$qtyVal $qtyUnit';
    final measuredStr = item['measured_quantity_value'] != null
        ? '${item['measured_quantity_value']} ${item['measured_quantity_unit'] ?? qtyUnit}'
        : '—';

    final vehiclePhotoUrl = (item['vehicle_photo_url'] ?? '').toString().trim();
    final driverPhotoUrl = (item['driver_photo_url'] ?? '').toString().trim();
    final beforePhotoUrl = (item['photo_before_unloading_url'] ?? '').toString().trim();
    final afterPhotoUrl = (item['photo_after_measuring_url'] ?? '').toString().trim();
    final receiptPhotoUrl = (item['challan_photo_url'] ?? '').toString().trim();

    Widget buildDriverAvatar() {
      Widget fallback = Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: statusColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          Icons.local_shipping_rounded,
          size: 22,
          color: statusColor,
        ),
      );
      if (driverPhotoUrl.isEmpty) return fallback;
      Widget img;
      if (driverPhotoUrl.startsWith('http')) {
        img = Image.network(
          driverPhotoUrl,
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        );
      } else if (driverPhotoUrl.startsWith('data:image')) {
        try {
          img = Image.memory(
            base64Decode(driverPhotoUrl.split(',').last),
            width: 44,
            height: 44,
            fit: BoxFit.cover,
          );
        } catch (_) {
          return fallback;
        }
      } else {
        return fallback;
      }
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openImageLightbox(context, 'Driver Photo', driverPhotoUrl),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: img,
        ),
      );
    }

    await showAsmitaBottomSheet<void>(
      context: context,
      title: 'Shipment Details',
      contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 10, bottom: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: statusColor.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  buildDriverAvatar(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vendor.isNotEmpty ? vendor : material,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AsmitaPalette.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          material,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            color: AsmitaPalette.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _detailSectionCard(context, [
              _detailRow(
                context,
                'Driver',
                driver.isNotEmpty ? driver : '—',
                icon: Icons.person_rounded,
              ),
              _detailRow(
                context,
                'Phone',
                phone.isNotEmpty ? '+91 $phone' : '—',
                icon: Icons.phone_rounded,
              ),
              _detailLinkRow(
                context,
                'Vehicle',
                vehiclePhotoUrl,
                icon: Icons.directions_car_rounded,
              ),
              _detailLinkRow(
                context,
                'Before Unloading',
                beforePhotoUrl,
                icon: Icons.camera_alt_rounded,
              ),
              _detailLinkRow(
                context,
                'After Unloading',
                afterPhotoUrl,
                icon: Icons.verified_outlined,
              ),
              if (receiptPhotoUrl.isNotEmpty)
                _detailLinkRow(
                  context,
                  'Receipt',
                  receiptPhotoUrl,
                  icon: Icons.receipt_long_rounded,
                ),
              _detailRow(
                context,
                'Quantity',
                orderedStr,
                icon: Icons.inventory_2_rounded,
              ),
              _detailRow(
                context,
                'Measured',
                measuredStr,
                icon: Icons.verified_rounded,
                showDivider: notes.isNotEmpty,
              ),
              if (notes.isNotEmpty)
                _detailRow(
                  context,
                  'Notes',
                  notes,
                  icon: Icons.notes_rounded,
                  showDivider: false,
                ),
            ]),
            const SizedBox(height: 12),
            _detailSectionCard(context, [
              _detailRow(
                context,
                'In Time',
                _formatDateTime(item['checked_in_at']),
                icon: Icons.login_rounded,
              ),
              _detailRow(
                context,
                'Measured At',
                _formatDateTime(item['measured_at']),
                icon: Icons.schedule_rounded,
              ),
              _detailRow(
                context,
                'Out Time',
                _formatDateTime(item['exited_at']),
                icon: Icons.logout_rounded,
                showDivider: false,
              ),
            ]),
            if (status == 'CHECKED_IN' || status == 'MEASURED') ...[
              const SizedBox(height: 16),
              if (status == 'CHECKED_IN')
                AppButton(
                  label: 'Measure & Attach Proof',
                  icon: Icons.camera_alt_rounded,
                  onPressed: () {
                    Navigator.pop(context);
                    _openMeasureSheet(item);
                  },
                ),
              if (status == 'MEASURED')
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _markExit(item['id'] as int);
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.logout_rounded, size: 17),
                  label: const Text(
                    'Mark Truck Exit',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ],
        ),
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
    final existingQty = double.tryParse('${item['quantity_value'] ?? 0}') ?? 0;
    final qtyCtrl = TextEditingController(
      text: existingQty > 0 ? existingQty.toString() : '',
    );
    final notesCtrl = TextEditingController();
    const units = ['Bags', 'Tons', 'Kg', 'Trips', 'Cubic m', 'Units'];
    final rawUnit = (item['quantity_unit'] ?? '').toString().trim();
    String selectedUnit =
        units.contains(rawUnit) ? rawUnit : 'Bags';
    final vendor = (item['vendor_name'] ?? '').toString().trim();
    final material = (item['material_type'] ?? 'Material').toString().trim();
    final headerText = vendor.isNotEmpty ? '$vendor • $material' : material;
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
                headerText,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AsmitaPalette.textSecondary(ctx),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                      decoration: _fieldDecoration(
                        ctx,
                        label: 'Measured Qty *',
                        icon: Icons.numbers_rounded,
                        hint: 'Enter quantity',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: _buildPickerField(
                      ctx,
                      label: 'Unit *',
                      value: selectedUnit,
                      icon: Icons.straighten_rounded,
                      onTap: () async {
                        final picked = await _showOptionPickerSheet(
                          ctx,
                          title: 'Select Unit',
                          options: units,
                          selected: selectedUnit,
                        );
                        if (picked != null) {
                          setModalState(() => selectedUnit = picked);
                        }
                      },
                    ),
                  ),
                ],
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
                            measuredQuantityUnit: selectedUnit,
                            photoAfterMeasuringUrl: afterPhoto!,
                            notes: notesCtrl.text,
                          );
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          _loadShipments();
    if (widget.startWithCheckIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openCheckInSheet();
      });
    }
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
    if (widget.startWithCheckIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openCheckInSheet();
      });
    }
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
                            final isDark = Theme.of(ctx).brightness == Brightness.dark;
                            final statusColor = status == 'EXITED'
                                ? const Color(0xFF22C55E)
                                : status == 'MEASURED'
                                    ? const Color(0xFF0EA5E9)
                                    : const Color(0xFFEF4444);
                            final statusLabel = status == 'EXITED'
                                ? 'Exited'
                                : status == 'MEASURED'
                                    ? 'Measured'
                                    : 'Checked In';
                            final vendorName =
                                (item['vendor_name'] ?? '').toString().trim();
                            final material =
                                (item['material_type'] ?? 'Material').toString().trim();
                            final titleText =
                                vendorName.isNotEmpty ? vendorName : material;
                            final qtyVal =
                                double.tryParse('${item['quantity_value'] ?? 0}') ?? 0;
                            final qtyUnit =
                                (item['quantity_unit'] ?? '').toString().trim();
                            final qtyText = (qtyVal <= 0 || qtyUnit == 'Pending')
                                ? 'Awaiting measurement'
                                : '$qtyVal $qtyUnit';

                            final isPendingQty = qtyVal <= 0 || qtyUnit == 'Pending';
                            final inTimeStr = _formatTime(item['checked_in_at']);
                            final outTimeStr = _formatTime(item['exited_at']);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AsmitaPalette.elevatedSurface(ctx)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isDark
                                      ? AsmitaPalette.borderGreyDark
                                      : const Color(0xFFE2E8F0),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.03),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => _openDetailsSheet(item),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: statusColor.withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Icon(
                                              Icons.local_shipping_rounded,
                                              size: 20,
                                              color: statusColor,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  titleText,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontFamily: 'Montserrat',
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w700,
                                                    color: AsmitaPalette.textPrimary(ctx),
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        isPendingQty
                                                            ? material
                                                            : (vendorName.isNotEmpty
                                                                ? '$material • $qtyText'
                                                                : qtyText),
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: TextStyle(
                                                          fontFamily: 'Poppins',
                                                          fontSize: 12.5,
                                                          color: AsmitaPalette.textSecondary(ctx),
                                                        ),
                                                      ),
                                                    ),
                                                    if (isPendingQty) ...[
                                                      const SizedBox(width: 6),
                                                      const Icon(
                                                        Icons.schedule_rounded,
                                                        size: 13,
                                                        color: Color(0xFFD97706),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: statusColor.withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(20),
                                              border: Border.all(
                                                color: statusColor.withValues(alpha: 0.35),
                                              ),
                                            ),
                                            child: Text(
                                              statusLabel,
                                              style: TextStyle(
                                                fontFamily: 'Poppins',
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: statusColor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? AsmitaPalette.surfaceDark
                                              : const Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: isDark
                                                ? AsmitaPalette.borderGreyDark
                                                : const Color(0xFFE2E8F0),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Row(
                                                children: [
                                                  const Icon(
                                                    Icons.login_rounded,
                                                    size: 14,
                                                    color: Color(0xFF16A34A),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        'IN TIME',
                                                        style: TextStyle(
                                                          fontFamily: 'Poppins',
                                                          fontSize: 9.5,
                                                          fontWeight: FontWeight.w600,
                                                          color: AsmitaPalette
                                                              .textSecondary(ctx),
                                                          letterSpacing: 0.4,
                                                        ),
                                                      ),
                                                      Text(
                                                        inTimeStr,
                                                        style: TextStyle(
                                                          fontFamily: 'Poppins',
                                                          fontSize: 12.5,
                                                          fontWeight: FontWeight.w600,
                                                          color: AsmitaPalette
                                                              .textPrimary(ctx),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Container(
                                              width: 1,
                                              height: 26,
                                              margin: const EdgeInsets.symmetric(
                                                horizontal: 10,
                                              ),
                                              color: isDark
                                                  ? AsmitaPalette.borderGreyDark
                                                  : const Color(0xFFE2E8F0),
                                            ),
                                            Expanded(
                                              child: Row(
                                                children: [
                                                  const Icon(
                                                    Icons.logout_rounded,
                                                    size: 14,
                                                    color: Color(0xFFEF4444),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        'OUT TIME',
                                                        style: TextStyle(
                                                          fontFamily: 'Poppins',
                                                          fontSize: 9.5,
                                                          fontWeight: FontWeight.w600,
                                                          color: AsmitaPalette
                                                              .textSecondary(ctx),
                                                          letterSpacing: 0.4,
                                                        ),
                                                      ),
                                                      Text(
                                                        outTimeStr,
                                                        style: TextStyle(
                                                          fontFamily: 'Poppins',
                                                          fontSize: 12.5,
                                                          fontWeight: FontWeight.w600,
                                                          color: AsmitaPalette
                                                              .textPrimary(ctx),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (item['measured_quantity_value'] != null) ...[
                                        const SizedBox(height: 10),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF22C55E)
                                                .withValues(alpha: 0.08),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.verified_rounded,
                                                size: 14,
                                                color: Color(0xFF16A34A),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                'Measured: ${item['measured_quantity_value']} ${item['measured_quantity_unit'] ?? item['quantity_unit']}',
                                                style: const TextStyle(
                                                  fontFamily: 'Poppins',
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF16A34A),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                      if (status == 'CHECKED_IN' || status == 'MEASURED') ...[
                                        const SizedBox(height: 12),
                                        if (status == 'CHECKED_IN')
                                          AppButton(
                                            label: 'Measure & Attach Proof',
                                            icon: Icons.camera_alt_rounded,
                                            onPressed: () => _openMeasureSheet(item),
                                          ),
                                        if (status == 'MEASURED')
                                          OutlinedButton.icon(
                                            onPressed: () => _markExit(item['id'] as int),
                                            style: OutlinedButton.styleFrom(
                                              minimumSize: const Size.fromHeight(44),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                            ),
                                            icon: const Icon(Icons.logout_rounded, size: 17),
                                            label: const Text(
                                              'Mark Truck Exit',
                                              style: TextStyle(
                                                fontFamily: 'Poppins',
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ],
                                  ),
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
