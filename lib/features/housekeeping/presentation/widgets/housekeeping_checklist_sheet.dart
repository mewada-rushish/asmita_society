import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/design_system.dart';
import '../../../../core/widgets/asmita_bottom_sheet.dart';
import '../../../../core/widgets/asmita_camera_screen.dart';
import '../../../../core/widgets/asmita_toast.dart';
import '../../data/housekeeping_repository.dart';

Future<bool?> showHousekeepingChecklistSheet(
  BuildContext context, {
  required Map<String, dynamic> job,
  required Map<String, dynamic> log,
}) {
  final floor = (job['floor_number'] ?? '').toString();
  final area = (job['area_type'] ?? '').toString();
  final title = (job['title'] ?? 'Cleaning Job').toString();

  return showAsmitaBottomSheet<bool>(
    context: context,
    title: title,
    subtitle: '$floor • $area (Live Photo Required per Step)',
    isScrollControlled: true,
    child: _HousekeepingChecklistBody(job: job, log: log),
  );
}

class _CapturedProof {
  final File file;
  final String base64;
  final DateTime capturedAt;

  _CapturedProof({
    required this.file,
    required this.base64,
    required this.capturedAt,
  });
}

class _HousekeepingChecklistBody extends StatefulWidget {
  final Map<String, dynamic> job;
  final Map<String, dynamic> log;

  const _HousekeepingChecklistBody({
    required this.job,
    required this.log,
  });

  @override
  State<_HousekeepingChecklistBody> createState() =>
      _HousekeepingChecklistBodyState();
}

class _HousekeepingChecklistBodyState
    extends State<_HousekeepingChecklistBody> {
  final _notesCtrl = TextEditingController();
  final Map<String, _CapturedProof> _proofs = {};
  bool _submitting = false;

  List<Map<String, dynamic>> get _items {
    final raw = widget.job['checklist_items'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  bool get _allCompleted {
    if (_items.isEmpty) return false;
    return _items.every((item) => _proofs.containsKey(item['id'].toString()));
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _captureItemPhoto(Map<String, dynamic> item) async {
    final itemId = item['id'].toString();
    final label = (item['label'] ?? 'Checklist Item').toString();

    final File? picked = await AsmitaCameraScreen.open(
      context,
      title: label,
      subtitle: 'Take a live photo proof to mark this step complete',
    );
    if (picked == null || !mounted) return;

    final bytes = await picked.readAsBytes();
    final b64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
    setState(() {
      _proofs[itemId] = _CapturedProof(
        file: picked,
        base64: b64,
        capturedAt: DateTime.now(),
      );
    });
  }

  Future<void> _submit() async {
    if (!_allCompleted) {
      AsmitaToast.show(
        context,
        message: 'Capture live photo proof for every checklist item first.',
        type: AsmitaToastType.error,
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final logId = widget.log['id'].toString();
      final payload = _items.map((item) {
        final id = item['id'].toString();
        final proof = _proofs[id]!;
        return {
          'item_id': id,
          'label': item['label'],
          'photo_base64': proof.base64,
          'captured_at': proof.capturedAt.toIso8601String(),
        };
      }).toList();

      await HousekeepingRepository().completeJobLog(
        logId: logId,
        proofs: payload,
        notes: _notesCtrl.text,
      );

      if (!mounted) return;
      AsmitaToast.show(
        context,
        message: 'Cleaning job completed & logged!',
        type: AsmitaToastType.success,
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      AsmitaToast.show(
        context,
        message: 'Failed to complete job: $e',
        type: AsmitaToastType.error,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor =
        isDark ? AsmitaPalette.borderGreyDark : const Color(0xFFE2E8F0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in _items) ...[
          Builder(
            builder: (_) {
              final id = item['id'].toString();
              final label = (item['label'] ?? '').toString();
              final proof = _proofs[id];
              final isDone = proof != null;

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDone
                      ? AsmitaPalette.successGreen.withValues(alpha: 0.08)
                      : (isDark
                          ? AsmitaPalette.surfaceDark
                          : const Color(0xFFF8FAFC)),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDone
                        ? AsmitaPalette.successGreen.withValues(alpha: 0.5)
                        : borderColor,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isDone
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: isDone
                          ? AsmitaPalette.successGreen
                          : AsmitaPalette.textLight,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? Colors.white
                                  : AsmitaPalette.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isDone
                                ? 'Photo captured at ${DateFormat('hh:mm a').format(proof.capturedAt)}'
                                : 'Live photo required',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDone
                                  ? AsmitaPalette.successGreen
                                  : AsmitaPalette.textLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: _submitting ? null : () => _captureItemPhoto(item),
                      borderRadius: BorderRadius.circular(10),
                      child: isDone
                          ? Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(
                                    proof.file,
                                    width: 48,
                                    height: 48,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                Positioned(
                                  right: 2,
                                  bottom: 2,
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.65),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Icon(
                                      Icons.camera_alt_rounded,
                                      size: 12,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AsmitaPalette.deepNavy,
                                borderRadius: BorderRadius.circular(10),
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
                                    'Photo',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
        const SizedBox(height: 6),
        TextField(
          controller: _notesCtrl,
          maxLines: 2,
          decoration: InputDecoration(
            hintText: 'Optional remarks (e.g. restocked soap dispenser)',
            filled: true,
            fillColor:
                isDark ? AsmitaPalette.surfaceDark : const Color(0xFFF8FAFC),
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
        ElevatedButton.icon(
          onPressed: (_submitting || !_allCompleted) ? null : _submit,
          icon: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.verified_rounded, size: 18),
          label: Text(
            _submitting
                ? 'Uploading Proofs...'
                : _allCompleted
                    ? 'Complete Cleaning Job'
                    : 'Capture All Photos (${_proofs.length}/${_items.length})',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AsmitaPalette.successGreen,
            foregroundColor: Colors.white,
            disabledBackgroundColor: Colors.grey.shade400,
            disabledForegroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 0,
          ),
        ),
      ],
    );
  }
}
