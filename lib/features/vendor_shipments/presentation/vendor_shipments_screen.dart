import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/design_system.dart';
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
  List<Map<String, dynamic>> _shipments = [];
  bool _loading = true;
  String _statusFilter = 'ALL';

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

  Future<void> _openCheckInSheet() async {
    final vendorCtrl = TextEditingController();
    final driverCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final vehicleCtrl = TextEditingController();
    final materialCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final challanCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String selectedUnit = 'Bags';
    String? beforePhoto;
    String? challanPhoto;
    bool saving = false;

    const units = ['Bags', 'Tons', 'Kg', 'Trips', 'Cubic m', 'Units'];
    const materials = ['Cement', 'Steel', 'Sand', 'Bricks', 'Aggregates', 'Other'];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.viewInsetsOf(ctx).bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Check In Vendor Shipment',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AsmitaPalette.textPrimary(ctx),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: vehicleCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Vehicle Number *',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: vendorCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Vendor / Supplier Name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: driverCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Driver Name',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Driver Phone',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: materials.map((m) {
                        return ChoiceChip(
                          label: Text(m),
                          selected: materialCtrl.text == m,
                          onSelected: (_) {
                            setModalState(() => materialCtrl.text = m);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: materialCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Material Name / Type *',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: qtyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Quantity *',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: selectedUnit,
                            decoration: const InputDecoration(
                              labelText: 'Unit *',
                              border: OutlineInputBorder(),
                            ),
                            items: units
                                .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setModalState(() => selectedUnit = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final dataUrl = await _captureImageAsDataUrl();
                        if (dataUrl != null) {
                          setModalState(() => beforePhoto = dataUrl);
                        }
                      },
                      icon: Icon(
                        beforePhoto != null ? Icons.check_circle : Icons.camera_alt_rounded,
                        color: beforePhoto != null ? Colors.green : null,
                      ),
                      label: Text(
                        beforePhoto != null
                            ? 'Before-Unloading Photo Captured'
                            : 'Capture Photo Before Unloading *',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: challanCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Delivery Receipt / Challan / PO No. (Optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final dataUrl = await _captureImageAsDataUrl();
                        if (dataUrl != null) {
                          setModalState(() => challanPhoto = dataUrl);
                        }
                      },
                      icon: Icon(
                        challanPhoto != null ? Icons.check_circle : Icons.receipt_long_rounded,
                        color: challanPhoto != null ? Colors.green : null,
                      ),
                      label: Text(
                        challanPhoto != null
                            ? 'Delivery Receipt Photo Attached'
                            : 'Capture Delivery Receipt Photo (Optional)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Notes (Optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: saving
                          ? null
                          : () async {
                              final qty = double.tryParse(qtyCtrl.text.trim());
                              if (vehicleCtrl.text.trim().isEmpty ||
                                  materialCtrl.text.trim().isEmpty ||
                                  qty == null ||
                                  qty <= 0 ||
                                  beforePhoto == null) {
                                AsmitaToast.show(
                                  ctx,
                                  message:
                                      'Vehicle, material, quantity, and before-unloading photo are required.',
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
                                  vehicleNumber: vehicleCtrl.text,
                                  materialType: materialCtrl.text,
                                  quantityValue: qty,
                                  quantityUnit: selectedUnit,
                                  photoBeforeUnloadingUrl: beforePhoto!,
                                  challanPoNumber: challanCtrl.text,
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
                      child: Text(saving ? 'Checking In...' : 'Check In Shipment'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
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

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.viewInsetsOf(ctx).bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Measure & Attach Proof',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AsmitaPalette.textPrimary(ctx),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${item['vehicle_number']} • ${item['material_type']}',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      color: AsmitaPalette.textSecondary(ctx),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: qtyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Measured Quantity ($unit) *',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final dataUrl = await _captureImageAsDataUrl();
                      if (dataUrl != null) {
                        setModalState(() => afterPhoto = dataUrl);
                      }
                    },
                    icon: Icon(
                      afterPhoto != null ? Icons.check_circle : Icons.camera_alt_rounded,
                      color: afterPhoto != null ? Colors.green : null,
                    ),
                    label: Text(
                      afterPhoto != null
                          ? 'After-Measuring Photo Captured'
                          : 'Capture Photo After Measuring *',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Measurement Notes (Optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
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
                    child: Text(saving ? 'Saving...' : 'Save Measurement Proof'),
                  ),
                ],
              ),
            );
          },
        );
      },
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
    final filters = ['ALL', 'CHECKED_IN', 'MEASURED', 'EXITED'];
    return Scaffold(
      appBar: AppBar(title: const Text('Vendor Shipments')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCheckInSheet,
        icon: const Icon(Icons.local_shipping_rounded),
        label: const Text('New Shipment'),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: filters.map((f) {
                final selected = _statusFilter == f;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f.replaceAll('_', ' ')),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _statusFilter = f);
                      _loadShipments();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _shipments.isEmpty
                    ? const Center(child: Text('No vendor shipments found.'))
                    : RefreshIndicator(
                        onRefresh: _loadShipments,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                          itemCount: _shipments.length,
                          itemBuilder: (ctx, i) {
                            final item = _shipments[i];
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
