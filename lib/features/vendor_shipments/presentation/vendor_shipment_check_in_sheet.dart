import 'dart:convert';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/design_system.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/asmita_bottom_sheet.dart';
import '../../../core/widgets/asmita_toast.dart';
import '../data/vendor_shipment_repository.dart';

/// Opens only the Check In Vendor Shipment slide-up form directly over the
/// current screen (no separate Vendor Shipments page).
Future<bool> showVendorShipmentCheckInSheet(
  BuildContext context, {
  required int societyId,
}) async {
  final repo = VendorShipmentRepository();
  final picker = ImagePicker();
  bool saved = false;

  List<Map<String, dynamic>> existingShipments = const [];
  try {
    existingShipments = await repo.fetchShipments(societyId: societyId);
  } catch (_) {}
  if (!context.mounted) return false;

  final knownVendors = existingShipments
      .map((s) => (s['vendor_name'] ?? '').toString().trim())
      .where((v) => v.isNotEmpty)
      .toSet()
      .toList()
    ..sort();

  Future<String?> captureImageAsDataUrl() async {
    final file = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 70,
      maxWidth: 1280,
    );
    if (file == null) return null;
    final bytes = await File(file.path).readAsBytes();
    final ext = file.path.toLowerCase().endsWith('.png') ? 'png' : 'jpeg';
    return 'data:image/$ext;base64,${base64Encode(bytes)}';
  }

  InputDecoration fieldDecoration(
    BuildContext ctx, {
    required String label,
    required IconData icon,
    String? hint,
  }) {
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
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
        color: AsmitaPalette.textSecondary(ctx),
      ),
      labelStyle: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 13,
        color: AsmitaPalette.textSecondary(ctx),
      ),
      hintStyle: TextStyle(
        fontFamily: 'Poppins',
        fontSize: 13,
        color: AsmitaPalette.textSecondary(ctx).withValues(alpha: 0.7),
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
          color: Theme.of(ctx).colorScheme.primary,
          width: 1.4,
        ),
      ),
    );
  }

  Future<String?> showOptionPicker(
    BuildContext ctx, {
    required String title,
    required List<String> options,
    required String selected,
  }) {
    final initialIndex = options.indexOf(selected);
    int currentIndex = initialIndex >= 0 ? initialIndex : 0;
    final scrollController =
        FixedExtentScrollController(initialItem: currentIndex);

    return showAsmitaBottomSheet<String>(
      context: ctx,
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
                  color: Theme.of(ctx).colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                        Theme.of(ctx).colorScheme.primary.withValues(alpha: 0.25),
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
                          color: AsmitaPalette.textPrimary(ctx),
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
            onPressed: () => Navigator.pop(ctx, options[currentIndex]),
          ),
        ],
      ),
    );
  }

  Widget buildPhotoTile(
    BuildContext ctx, {
    required String title,
    required String subtitle,
    required bool captured,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
    final accent =
        captured ? const Color(0xFF16A34A) : Theme.of(ctx).colorScheme.primary;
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
                : (isDark
                    ? AsmitaPalette.borderGreyDark
                    : const Color(0xFFE2E8F0)),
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
                          : AsmitaPalette.textPrimary(ctx),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      color: AsmitaPalette.textSecondary(ctx),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: AsmitaPalette.textSecondary(ctx),
            ),
          ],
        ),
      ),
    );
  }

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
                .where((v) =>
                    v.toLowerCase().contains(query) &&
                    v.toLowerCase() != query)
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
                  decoration: fieldDecoration(
                    ctx,
                    label: 'Vendor / Supplier Name',
                    icon: Icons.storefront_rounded,
                    hint: 'e.g. UltraTech Cement',
                  ),
                ),
                if (showVendorSuggestions && suggestions.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).brightness == Brightness.dark
                          ? AsmitaPalette.elevatedSurface(ctx)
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
                          padding: const EdgeInsets.fromLTRB(12, 6, 6, 2),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Suggestions',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AsmitaPalette.textSecondary(ctx),
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => setModalState(
                                    () => showVendorSuggestions = false),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: AsmitaPalette.textSecondary(ctx),
                                  ),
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
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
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
                buildPhotoTile(
                  ctx,
                  title: 'Vehicle Number Photo *',
                  subtitle: vehiclePhoto != null
                      ? 'Captured — tap to retake'
                      : 'Capture number plate photo',
                  icon: Icons.directions_car_rounded,
                  captured: vehiclePhoto != null,
                  onTap: () async {
                    final dataUrl = await captureImageAsDataUrl();
                    if (dataUrl != null) {
                      setModalState(() => vehiclePhoto = dataUrl);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: driverCtrl,
                  style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                  decoration: fieldDecoration(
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
                  decoration: fieldDecoration(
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
                buildPhotoTile(
                  ctx,
                  title: 'Driver Photo *',
                  subtitle: driverPhoto != null
                      ? 'Captured — tap to retake'
                      : 'Capture live driver photo',
                  icon: Icons.person_rounded,
                  captured: driverPhoto != null,
                  onTap: () async {
                    final dataUrl = await captureImageAsDataUrl();
                    if (dataUrl != null) {
                      setModalState(() => driverPhoto = dataUrl);
                    }
                  },
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final picked = await showOptionPicker(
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
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: fieldDecoration(
                      ctx,
                      label: 'Material Type *',
                      icon: Icons.inventory_2_rounded,
                    ).copyWith(
                      suffixIcon: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: AsmitaPalette.textSecondary(ctx),
                      ),
                    ),
                    child: Text(
                      selectedMaterial,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        color: AsmitaPalette.textPrimary(ctx),
                      ),
                    ),
                  ),
                ),
                if (selectedMaterial == 'Others') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: materialCtrl,
                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                    decoration: fieldDecoration(
                      ctx,
                      label: 'Specify Material Name *',
                      icon: Icons.edit_rounded,
                      hint: 'e.g. Plywood, Paint, Electrical Cable',
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                buildPhotoTile(
                  ctx,
                  title: 'Photo Before Unloading *',
                  subtitle: beforePhoto != null
                      ? 'Captured — tap to retake'
                      : 'Mandatory live image proof',
                  captured: beforePhoto != null,
                  icon: Icons.camera_alt_rounded,
                  onTap: () async {
                    final dataUrl = await captureImageAsDataUrl();
                    if (dataUrl != null) {
                      setModalState(() => beforePhoto = dataUrl);
                    }
                  },
                ),
                const SizedBox(height: 10),
                buildPhotoTile(
                  ctx,
                  title: 'Delivery Receipt Photo (Optional)',
                  subtitle: challanPhoto != null
                      ? 'Captured — tap to retake'
                      : 'Capture challan or PO copy if available',
                  captured: challanPhoto != null,
                  icon: Icons.receipt_long_rounded,
                  onTap: () async {
                    final dataUrl = await captureImageAsDataUrl();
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
                  decoration: fieldDecoration(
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
                            await repo.checkInShipment(
                              societyId: societyId,
                              vendorName: vendorCtrl.text,
                              driverName: driverCtrl.text,
                              driverPhone: phone,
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
                            saved = true;
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            AsmitaToast.show(
                              context,
                              message: 'Shipment recorded successfully.',
                              type: AsmitaToastType.success,
                            );
                          } catch (e) {
                            setModalState(() => saving = false);
                            AsmitaToast.show(
                              ctx,
                              message:
                                  e.toString().replaceFirst('Exception: ', ''),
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

  return saved;
}

void openVendorShipmentImageLightbox(
  BuildContext ctx, {
  required String title,
  required String raw,
}) {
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
      imageWidget = Image.memory(
        base64Decode(trimmed.split(',').last),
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

Future<void> showVendorShipmentDetailsSheet(
  BuildContext context, {
  required Map<String, dynamic> item,
  VoidCallback? onUpdated,
}) async {
  String fmtDt(dynamic raw) {
    if (raw == null) return '—';
    final dt = DateTime.tryParse(raw.toString())?.toLocal();
    if (dt == null) return '—';
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final day = dt.day.toString().padLeft(2, '0');
    final mon = dt.month.toString().padLeft(2, '0');
    return '$day/$mon/${dt.year} • $hour:$min $period';
  }

  Widget detailRow(
    BuildContext ctx,
    String label,
    String value, {
    required IconData icon,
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

  Widget linkRow(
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
                          onTap: () => openVendorShipmentImageLightbox(
                            ctx,
                            title: label,
                            raw: imageUrl,
                          ),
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

  Widget sectionCard(BuildContext ctx, List<Widget> children) {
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
  final beforePhotoUrl =
      (item['photo_before_unloading_url'] ?? '').toString().trim();
  final afterPhotoUrl =
      (item['photo_after_measuring_url'] ?? '').toString().trim();
  final receiptPhotoUrl = (item['challan_photo_url'] ?? '').toString().trim();

  Widget driverAvatar() {
    final fallback = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(Icons.local_shipping_rounded, size: 22, color: statusColor),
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
      onTap: () => openVendorShipmentImageLightbox(
        context,
        title: 'Driver Photo',
        raw: driverPhotoUrl,
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(12), child: img),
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
                driverAvatar(),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border:
                        Border.all(color: statusColor.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        status == 'EXITED'
                            ? Icons.logout_rounded
                            : status == 'MEASURED'
                                ? Icons.verified_rounded
                                : Icons.schedule_rounded,
                        size: 12,
                        color: statusColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        statusLabel,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          sectionCard(context, [
            detailRow(context, 'Driver', driver.isNotEmpty ? driver : '—',
                icon: Icons.person_rounded),
            detailRow(
                context, 'Phone', phone.isNotEmpty ? '+91 $phone' : '—',
                icon: Icons.phone_rounded),
            linkRow(context, 'Vehicle', vehiclePhotoUrl,
                icon: Icons.directions_car_rounded),
            linkRow(context, 'Before Unloading', beforePhotoUrl,
                icon: Icons.camera_alt_rounded),
            linkRow(context, 'After Unloading', afterPhotoUrl,
                icon: Icons.verified_outlined),
            if (receiptPhotoUrl.isNotEmpty)
              linkRow(context, 'Receipt', receiptPhotoUrl,
                  icon: Icons.receipt_long_rounded),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Icon(
                        Icons.inventory_2_rounded,
                        size: 16,
                        color: AsmitaPalette.textSecondary(context),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Quantity',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12.5,
                          color: AsmitaPalette.textSecondary(context),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Flexible(
                              child: Text(
                                item['measured_quantity_value'] != null
                                    ? measuredStr
                                    : orderedStr,
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AsmitaPalette.textPrimary(context),
                                ),
                              ),
                            ),
                            if (item['measured_quantity_value'] != null) ...[
                              const SizedBox(width: 6),
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => AsmitaToast.show(
                                  context,
                                  message: 'Measured and verified',
                                  type: AsmitaToastType.success,
                                ),
                                child: const Icon(
                                  Icons.verified_rounded,
                                  size: 17,
                                  color: Color(0xFF0EA5E9),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (notes.isNotEmpty)
                  Divider(
                    height: 1,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AsmitaPalette.borderGreyDark
                        : const Color(0xFFE2E8F0),
                  ),
              ],
            ),
            if (notes.isNotEmpty)
              detailRow(context, 'Notes', notes,
                  icon: Icons.notes_rounded, showDivider: false),
          ]),
          const SizedBox(height: 12),
          sectionCard(context, [
            detailRow(context, 'In Time', fmtDt(item['checked_in_at']),
                icon: Icons.login_rounded),
            detailRow(context, 'Measured At', fmtDt(item['measured_at']),
                icon: Icons.schedule_rounded),
            detailRow(context, 'Out Time', fmtDt(item['exited_at']),
                icon: Icons.logout_rounded, showDivider: false),
          ]),
          if (status == 'CHECKED_IN' || status == 'MEASURED') ...[
            const SizedBox(height: 16),
            if (status == 'CHECKED_IN')
              AppButton(
                label: 'Measure & Attach Proof',
                icon: Icons.camera_alt_rounded,
                onPressed: () async {
                  Navigator.pop(context);
                  final saved = await showVendorShipmentMeasureSheet(
                    context,
                    item: item,
                  );
                  if (saved) onUpdated?.call();
                },
              ),
          ],
        ],
      ),
    ),
  );
}

Future<bool> showVendorShipmentMeasureSheet(
  BuildContext context, {
  required Map<String, dynamic> item,
}) async {
  final repo = VendorShipmentRepository();
  final picker = ImagePicker();
  final existingQty = double.tryParse('${item['quantity_value'] ?? 0}') ?? 0;
  final qtyCtrl = TextEditingController(
    text: existingQty > 0 ? existingQty.toString() : '',
  );
  final notesCtrl = TextEditingController();
  const units = ['Bags', 'Tons', 'Kg', 'Trips', 'Cubic m', 'Units'];
  final rawUnit = (item['quantity_unit'] ?? '').toString().trim();
  String selectedUnit = units.contains(rawUnit) ? rawUnit : 'Bags';
  final vendor = (item['vendor_name'] ?? '').toString().trim();
  final material = (item['material_type'] ?? 'Material').toString().trim();
  final headerText = vendor.isNotEmpty ? '$vendor • $material' : material;
  String? afterPhoto;
  bool saving = false;
  bool saved = false;

  Future<String?> captureImage() async {
    final file = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 70,
      maxWidth: 1280,
    );
    if (file == null) return null;
    final bytes = await File(file.path).readAsBytes();
    final ext = file.path.toLowerCase().endsWith('.png') ? 'png' : 'jpeg';
    return 'data:image/$ext;base64,${base64Encode(bytes)}';
  }

  await showAsmitaBottomSheet<void>(
    context: context,
    title: 'Measure & Attach Proof',
    child: StatefulBuilder(
      builder: (ctx, setModalState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final borderColor =
            isDark ? AsmitaPalette.borderGreyDark : const Color(0xFFE2E8F0);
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
                    decoration: InputDecoration(
                      labelText: 'Measured Qty *',
                      hintText: 'Enter quantity',
                      isDense: true,
                      filled: true,
                      fillColor: isDark
                          ? AsmitaPalette.surfaceDark
                          : const Color(0xFFF8FAFC),
                      prefixIcon: const Icon(Icons.numbers_rounded, size: 19),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: borderColor),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      final unitIcons = <String, IconData>{
                        'Bags': Icons.shopping_bag_rounded,
                        'Tons': Icons.scale_rounded,
                        'Kg': Icons.fitness_center_rounded,
                        'Trips': Icons.local_shipping_rounded,
                        'Cubic m': Icons.view_in_ar_rounded,
                        'Units': Icons.category_rounded,
                      };
                      final picked = await showAsmitaBottomSheet<String>(
                        context: ctx,
                        title: 'Select Unit',
                        child: GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            mainAxisExtent: 54,
                          ),
                          itemCount: units.length,
                          itemBuilder: (gCtx, i) {
                            final u = units[i];
                            final isSelected = u == selectedUnit;
                            final primary = Theme.of(gCtx).colorScheme.primary;
                            return InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => Navigator.pop(gCtx, u),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? primary.withValues(alpha: 0.1)
                                      : (isDark
                                          ? AsmitaPalette.surfaceDark
                                          : const Color(0xFFF8FAFC)),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected ? primary : borderColor,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      unitIcons[u] ?? Icons.straighten_rounded,
                                      size: 18,
                                      color: isSelected
                                          ? primary
                                          : AsmitaPalette.textSecondary(gCtx),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        u,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 13.5,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: isSelected
                                              ? primary
                                              : AsmitaPalette.textPrimary(gCtx),
                                        ),
                                      ),
                                    ),
                                    if (isSelected)
                                      Icon(
                                        Icons.check_circle_rounded,
                                        size: 17,
                                        color: primary,
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      );
                      if (picked != null) {
                        setModalState(() => selectedUnit = picked);
                      }
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Unit *',
                        isDense: true,
                        filled: true,
                        fillColor: isDark
                            ? AsmitaPalette.surfaceDark
                            : const Color(0xFFF8FAFC),
                        prefixIcon: const Icon(Icons.straighten_rounded, size: 19),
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
                        selectedUnit,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final dataUrl = await captureImage();
                if (dataUrl != null) {
                  setModalState(() => afterPhoto = dataUrl);
                }
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: afterPhoto != null
                      ? const Color(0xFF16A34A).withValues(alpha: 0.08)
                      : (isDark
                          ? AsmitaPalette.surfaceDark
                          : const Color(0xFFF8FAFC)),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: afterPhoto != null
                        ? const Color(0xFF16A34A).withValues(alpha: 0.45)
                        : borderColor,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      afterPhoto != null
                          ? Icons.check_circle_rounded
                          : Icons.camera_alt_rounded,
                      color: afterPhoto != null
                          ? const Color(0xFF16A34A)
                          : Theme.of(ctx).colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        afterPhoto != null
                            ? 'After-Measuring Photo Captured'
                            : 'Photo After Measuring *',
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: afterPhoto != null
                              ? const Color(0xFF16A34A)
                              : AsmitaPalette.textPrimary(ctx),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesCtrl,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Measurement Notes (Optional)',
                isDense: true,
                filled: true,
                fillColor:
                    isDark ? AsmitaPalette.surfaceDark : const Color(0xFFF8FAFC),
                prefixIcon: const Icon(Icons.notes_rounded, size: 19),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderColor),
                ),
              ),
            ),
            const SizedBox(height: 16),
            AppButton(
              label: saving ? 'Saving...' : 'Save Measurement Proof',
              icon: Icons.verified_rounded,
              isLoading: saving,
              onPressed: saving
                  ? null
                  : () async {
                      final qty = double.tryParse(qtyCtrl.text.trim());
                      if (qty == null || qty <= 0 || afterPhoto == null) {
                        AsmitaToast.show(
                          ctx,
                          message:
                              'Valid measured quantity and after-measuring photo are required.',
                          type: AsmitaToastType.error,
                        );
                        return;
                      }
                      setModalState(() => saving = true);
                      try {
                        await repo.submitMeasurement(
                          shipmentId: item['id'] as int,
                          measuredQuantityValue: qty,
                          measuredQuantityUnit: selectedUnit,
                          photoAfterMeasuringUrl: afterPhoto!,
                          notes: notesCtrl.text,
                        );
                        saved = true;
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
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
  return saved;
}
