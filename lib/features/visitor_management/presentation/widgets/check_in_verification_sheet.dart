import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../core/constants/design_system.dart';
import '../../../../core/widgets/asmita_bottom_sheet.dart';
import '../../../../core/widgets/asmita_camera_screen.dart';
import '../../../../core/widgets/asmita_toast.dart';
import '../../data/models/industrial_visit_model.dart';

class CheckInVerificationResult {
  final String? visitorName;
  final String? photoBase64;

  const CheckInVerificationResult({
    this.visitorName,
    this.photoBase64,
  });
}

bool _isPlaceholderVisitorName(IndustrialVisitModel visit) {
  final clean = visit.cleanVisitorName.trim();
  if (clean.isEmpty) return true;
  final lower = clean.toLowerCase();
  if (lower == 'guest' ||
      lower == 'visitor' ||
      lower == 'vip guest' ||
      lower.endsWith(' partner')) {
    return true;
  }
  final company = visit.deliveryCompany?.trim() ?? '';
  if (company.isNotEmpty && lower == company.toLowerCase()) {
    return true;
  }
  return false;
}

/// Prompts for missing live visitor photo and/or visitor/partner name before check-in.
/// Returns `null` if the user cancels/dismisses the sheet; returns a [CheckInVerificationResult]
/// (with empty fields if nothing was missing) when ready to dispatch [CheckInPassEvent].
Future<CheckInVerificationResult?> promptMissingCheckInDetailsIfNeeded(
  BuildContext context,
  IndustrialVisitModel visit,
) async {
  final bool needsPhoto =
      visit.visitorPhotoUrl == null || visit.visitorPhotoUrl!.trim().isEmpty;
  final bool needsName = _isPlaceholderVisitorName(visit);

  if (!needsPhoto && !needsName) {
    return const CheckInVerificationResult();
  }

  return showAsmitaBottomSheet<CheckInVerificationResult>(
    context: context,
    title: 'Check-In Verification',
    subtitle: (visit.deliveryCompany != null &&
            visit.deliveryCompany!.trim().isNotEmpty)
        ? '${visit.deliveryCompany!.trim()} • ${visit.cleanVisitorName}'
        : visit.cleanVisitorName,
    child: _CheckInVerificationBody(
      visit: visit,
      needsName: needsName,
      needsPhoto: needsPhoto,
    ),
  );
}

class _CheckInVerificationBody extends StatefulWidget {
  final IndustrialVisitModel visit;
  final bool needsName;
  final bool needsPhoto;

  const _CheckInVerificationBody({
    required this.visit,
    required this.needsName,
    required this.needsPhoto,
  });

  @override
  State<_CheckInVerificationBody> createState() =>
      _CheckInVerificationBodyState();
}

class _CheckInVerificationBodyState extends State<_CheckInVerificationBody> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();

  File? _capturedImage;
  String? _capturedBase64;
  bool _isCapturing = false;
  bool _photoError = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _capturePhoto() async {
    if (_isCapturing) return;
    setState(() => _isCapturing = true);
    try {
      final File? picked = await AsmitaCameraScreen.open(
        context,
        title: 'Visitor Verification Photo',
        subtitle: 'Align visitor inside frame and tap to save photo',
      );
      if (picked != null && mounted) {
        final bytes = await picked.readAsBytes();
        final b64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        setState(() {
          _capturedImage = picked;
          _capturedBase64 = b64;
          _photoError = false;
        });
      }
    } catch (e) {
      if (mounted) {
        AsmitaToast.show(
          context,
          message: 'Camera error: $e',
          type: AsmitaToastType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  void _submit() {
    final bool formOk = !widget.needsName || (_formKey.currentState?.validate() ?? false);
    final bool photoOk = !widget.needsPhoto || _capturedBase64 != null;
    if (!photoOk) {
      setState(() => _photoError = true);
    }
    if (!formOk || !photoOk) return;

    Navigator.of(context).pop(
      CheckInVerificationResult(
        visitorName: widget.needsName ? _nameCtrl.text.trim() : null,
        photoBase64: widget.needsPhoto ? _capturedBase64 : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor =
        isDark ? AsmitaPalette.borderGreyDark : AsmitaPalette.borderGrey;
    final surfaceColor =
        isDark ? AsmitaPalette.surfaceDark : const Color(0xFFF8FAFC);

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.needsName) ...[
            Text(
              'Visitor / Partner Name *',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : AsmitaPalette.textDark,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                hintText: 'Enter full name of visitor / partner',
                prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
                filled: true,
                fillColor: surfaceColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: borderColor),
                ),
              ),
              validator: (val) {
                if (val == null || val.trim().length < 2) {
                  return 'Please enter the visitor name';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
          ],
          if (widget.needsPhoto) ...[
            Text(
              'Live Visitor Photo *',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : AsmitaPalette.textDark,
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _isCapturing ? null : _capturePhoto,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                height: 150,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _photoError ? const Color(0xFFEF4444) : borderColor,
                    width: _photoError ? 1.5 : 1,
                  ),
                ),
                child: _capturedImage != null
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(13),
                            child: Image.file(
                              _capturedImage!,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.camera_alt_rounded,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Retake',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AsmitaPalette.deepNavy
                                  .withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.camera_alt_rounded,
                              size: 26,
                              color: isDark
                                  ? Colors.white
                                  : AsmitaPalette.deepNavy,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _isCapturing
                                ? 'Opening Camera...'
                                : 'Tap to Capture Visitor Photo',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? Colors.white
                                  : AsmitaPalette.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Required for on-site verification',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _photoError
                                  ? const Color(0xFFEF4444)
                                  : AsmitaPalette.textLight,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            if (_photoError) ...[
              const SizedBox(height: 6),
              const Text(
                'Please capture a live visitor photo to check in.',
                style: TextStyle(
                  color: Color(0xFFEF4444),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: 20),
          ],
          ElevatedButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
            label: const Text(
              'Verify & Check In',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AsmitaPalette.successGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }
}
