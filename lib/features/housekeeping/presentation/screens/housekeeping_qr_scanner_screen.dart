import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/constants/design_system.dart';
import '../../../../core/widgets/asmita_primary_header.dart';
import '../../../../core/widgets/asmita_toast.dart';
import '../../data/housekeeping_repository.dart';
import '../widgets/housekeeping_checklist_sheet.dart';

class HousekeepingQrScannerScreen extends StatefulWidget {
  final int? propertyId;

  const HousekeepingQrScannerScreen({super.key, this.propertyId});

  @override
  State<HousekeepingQrScannerScreen> createState() =>
      _HousekeepingQrScannerScreenState();
}

class _HousekeepingQrScannerScreenState
    extends State<HousekeepingQrScannerScreen> {
  final MobileScannerController _scannerController = MobileScannerController();
  final TextEditingController _manualCtrl = TextEditingController();
  bool _isProcessing = false;
  bool _torchOn = false;

  @override
  void dispose() {
    _scannerController.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleCode(String rawCode) async {
    final code = rawCode.trim();
    if (code.isEmpty || _isProcessing) return;

    setState(() => _isProcessing = true);
    await _scannerController.stop();

    final result = await HousekeepingRepository().scanJobQr(
      code,
      propertyId: widget.propertyId,
    );

    if (!mounted) return;

    if (result.ok && result.job != null && result.log != null) {
      final completed = await showHousekeepingChecklistSheet(
        context,
        job: result.job!,
        log: result.log!,
      );
      if (!mounted) return;
      if (completed == true) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() => _isProcessing = false);
      await _scannerController.start();
      return;
    }

    // Duplicate prevention: ALREADY_IN_PROGRESS or ALREADY_COMPLETED
    final isDuplicate = result.state == 'ALREADY_IN_PROGRESS' ||
        result.state == 'ALREADY_COMPLETED';
    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Icon(
              result.state == 'ALREADY_COMPLETED'
                  ? Icons.verified_rounded
                  : result.state == 'ALREADY_IN_PROGRESS'
                      ? Icons.cleaning_services_rounded
                      : Icons.error_outline_rounded,
              color: result.state == 'ALREADY_COMPLETED'
                  ? AsmitaPalette.successGreen
                  : result.state == 'ALREADY_IN_PROGRESS'
                      ? AsmitaPalette.amberWarning
                      : AsmitaPalette.actionRed,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                result.state == 'ALREADY_COMPLETED'
                    ? 'Already Cleaned'
                    : result.state == 'ALREADY_IN_PROGRESS'
                        ? 'Cleaning In Progress'
                        : 'Invalid Job QR',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isDuplicate && result.job != null) ...[
              Text(
                '${result.job!['floor_number'] ?? ''} • ${result.job!['title'] ?? ''}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              result.message,
              style: const TextStyle(fontSize: 13.5),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(dlgCtx),
            style: ElevatedButton.styleFrom(
              backgroundColor: AsmitaPalette.deepNavy,
              foregroundColor: Colors.white,
            ),
            child: const Text('OK'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    setState(() => _isProcessing = false);
    await _scannerController.start();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Column(
        children: [
          AsmitaPrimaryHeader(
            showBackButton: true,
            subtitleOverride: 'Scan Cleaning Job QR',
            allowPropertySwitching: false,
            onBackPressed: () => Navigator.of(context).pop(false),
            trailingExtraAction: IconButton(
              icon: Icon(
                _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                color: _torchOn ? Colors.amber : AsmitaPalette.deepNavy,
              ),
              onPressed: () {
                _scannerController.toggleTorch();
                setState(() => _torchOn = !_torchOn);
              },
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                MobileScanner(
                  controller: _scannerController,
                  onDetect: (capture) {
                    if (_isProcessing) return;
                    for (final barcode in capture.barcodes) {
                      final raw = barcode.rawValue;
                      if (raw != null && raw.trim().isNotEmpty) {
                        _handleCode(raw);
                        break;
                      }
                    }
                  },
                ),
                Center(
                  child: Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: AsmitaPalette.successGreen,
                        width: 2.5,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 20 + bottomInset,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _manualCtrl,
                            textCapitalization: TextCapitalization.characters,
                            style: const TextStyle(
                              color: Colors.black87,
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Or enter QR code (e.g. HK-114-...)',
                              hintStyle: TextStyle(
                                color: Colors.black45,
                                fontSize: 12.5,
                              ),
                              border: InputBorder.none,
                              filled: false,
                              isDense: true,
                            ),
                          ),
                        ),
                        ElevatedButton(
                          onPressed: _isProcessing
                              ? null
                              : () {
                                  final v = _manualCtrl.text.trim();
                                  if (v.isEmpty) {
                                    AsmitaToast.show(
                                      context,
                                      message: 'Enter a job QR code',
                                      type: AsmitaToastType.error,
                                    );
                                    return;
                                  }
                                  _handleCode(v);
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AsmitaPalette.deepNavy,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text(
                            'Verify',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_isProcessing)
                  Container(
                    color: Colors.black54,
                    child: const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
