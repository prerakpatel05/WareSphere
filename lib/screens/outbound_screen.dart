import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/outbound_order.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/outbound_provider.dart';
import 'package:waresphere/providers/vehicle_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/screens/vehicles_screen.dart';
import 'package:waresphere/utils/helpers.dart';

class OutboundScreen extends StatefulWidget {
  const OutboundScreen({super.key});

  @override
  State<OutboundScreen> createState() => _OutboundScreenState();
}

class _OutboundScreenState extends State<OutboundScreen> {
  final Set<String> _recordingOrderIds = {};

  Future<void> _showAddOrderSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _OutboundOrderSheet(),
    );
  }

  Future<void> _recordDeparture(OutboundOrder order) async {
    if (_recordingOrderIds.contains(order.id) || order.hasDeparted) return;
    setState(() => _recordingOrderIds.add(order.id));
    final auth = context.read<AuthProvider>().currentUser;
    try {
      await context.read<OutboundProvider>().recordDeparture(
            order.id,
            actorId: auth?.id,
            actorName: auth?.name,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Departure recorded for ${order.customerName}.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not record departure: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _recordingOrderIds.remove(order.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final outboundProv = context.watch<OutboundProvider>();
    final vehProv = context.watch<VehicleProvider>();
    final orders = outboundProv.orders;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Outbound Management'),
        actions: [
          IconButton(
            onPressed: _showAddOrderSheet,
            icon: const Icon(Icons.add),
            tooltip: 'Create Outbound Order',
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => Future.wait([
            outboundProv.loadOrders(),
            vehProv.loadVehicles(),
          ]),
          child: outboundProv.isLoading && orders.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : outboundProv.error != null && orders.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.error_outline_rounded, size: 48, color: theme.colorScheme.error),
                            const SizedBox(height: 12),
                            Text(outboundProv.error!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: outboundProv.loadOrders,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : orders.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.outbox_rounded, size: 56, color: theme.colorScheme.onSurface.withAlpha(70)),
                              const SizedBox(height: 12),
                              Text('No outbound orders', style: theme.textTheme.titleMedium),
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                onPressed: _showAddOrderSheet,
                                icon: const Icon(Icons.add),
                                label: const Text('Create Outbound Order'),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: orders.length,
                          itemBuilder: (context, index) {
                            final order = orders[index];
                            final vehicle = vehProv.findById(order.vehicleId);
                            final isRecording = _recordingOrderIds.contains(order.id);
                            final statusColor = _getStatusColor(order.status);

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            order.customerName,
                                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: statusColor.withAlpha(28),
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            order.status.name.toUpperCase(),
                                            style: TextStyle(
                                              color: statusColor,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '${order.totalItems} items • \$${order.totalValue.toStringAsFixed(2)}',
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                    if (order.deliveryAddress.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Destination: ${order.deliveryAddress}',
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: theme.colorScheme.onSurface.withAlpha(170),
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Icon(Icons.local_shipping_outlined, size: 16, color: theme.colorScheme.primary),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            vehicle != null
                                                ? 'Vehicle: ${vehicle.name} (${vehicle.registrationNumber})'
                                                : (order.vehicleId != null && order.vehicleId!.isNotEmpty
                                                    ? 'Vehicle ID: ${order.vehicleId}'
                                                    : 'No vehicle linked'),
                                            style: theme.textTheme.bodySmall?.copyWith(
                                              color: theme.colorScheme.onSurface.withAlpha(180),
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Expected: ${DateFormat('MMM dd, h:mm a').format(order.expectedDispatch)}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.colorScheme.onSurface.withAlpha(150),
                                      ),
                                    ),
                                    if (order.actualDispatch != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Departed: ${DateFormat('MMM dd, h:mm a').format(order.actualDispatch!)}',
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: Colors.indigo.shade700,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                    if (order.notes.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        order.notes,
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: theme.colorScheme.onSurface.withAlpha(150),
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                    if (!order.hasDeparted) ...[
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        width: double.infinity,
                                        child: FilledButton.tonalIcon(
                                          onPressed: isRecording ? null : () => _recordDeparture(order),
                                          icon: isRecording
                                              ? const SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child: CircularProgressIndicator(strokeWidth: 2),
                                                )
                                              : const Icon(Icons.departure_board_rounded),
                                          label: Text(isRecording ? 'Recording...' : 'Record Departure'),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
        ),
      ),
    );
  }

  Color _getStatusColor(OutboundStatus status) {
    switch (status) {
      case OutboundStatus.pending:
        return Colors.orange;
      case OutboundStatus.picking:
        return Colors.blue;
      case OutboundStatus.packed:
        return Colors.purple;
      case OutboundStatus.dispatched:
        return Colors.indigo;
      case OutboundStatus.delivered:
        return Colors.green;
    }
  }
}

class _OutboundOrderSheet extends StatefulWidget {
  const _OutboundOrderSheet();

  @override
  State<_OutboundOrderSheet> createState() => _OutboundOrderSheetState();
}

class _OutboundOrderSheetState extends State<_OutboundOrderSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _customerCtrl;
  late final TextEditingController _contactCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _itemNameCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _notesCtrl;

  String? _selectedVehicleId;
  String? _selectedProductId;
  String? _selectedZoneId;
  OutboundStatus _status = OutboundStatus.pending;
  DateTime _expectedDispatch = DateTime.now().add(const Duration(hours: 2));
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _customerCtrl = TextEditingController();
    _contactCtrl = TextEditingController();
    _addressCtrl = TextEditingController();
    _itemNameCtrl = TextEditingController();
    _skuCtrl = TextEditingController();
    _qtyCtrl = TextEditingController(text: '5');
    _priceCtrl = TextEditingController(text: '0');
    _notesCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _customerCtrl.dispose();
    _contactCtrl.dispose();
    _addressCtrl.dispose();
    _itemNameCtrl.dispose();
    _skuCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _applyProductTemplate(Product? product) {
    setState(() {
      _selectedProductId = product?.id;
      if (product != null) {
        _itemNameCtrl.text = product.name;
        _skuCtrl.text = product.sku;
        _priceCtrl.text = product.unitPrice.toStringAsFixed(2);
        if (product.zoneId.isNotEmpty) {
          _selectedZoneId = product.zoneId;
        }
      }
    });
  }

  Future<void> _pickExpectedDispatch() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _expectedDispatch,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null) return;
    if (!mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_expectedDispatch),
    );
    if (time == null) return;
    if (!mounted) return;
    setState(() {
      _expectedDispatch = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    if (_selectedVehicleId == null || _selectedVehicleId!.isEmpty) return;

    setState(() => _saving = true);
    final auth = context.read<AuthProvider>().currentUser;
    final outboundProv = context.read<OutboundProvider>();
    final orderId = 'out_${generateId()}';
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 1;
    final price = double.tryParse(_priceCtrl.text.trim()) ?? 0.0;
    final item = OutboundItem(
      productId: _selectedProductId ?? '',
      productName: _itemNameCtrl.text.trim(),
      sku: _skuCtrl.text.trim().isEmpty ? 'OUT-$orderId' : _skuCtrl.text.trim().toUpperCase(),
      quantity: qty,
      unitPrice: price,
      fromZoneId: _selectedZoneId ?? '',
    );

    final now = DateTime.now();
    final order = OutboundOrder(
      id: orderId,
      customerName: _customerCtrl.text.trim(),
      customerContact: _contactCtrl.text.trim(),
      deliveryAddress: _addressCtrl.text.trim(),
      vehicleId: _selectedVehicleId,
      items: [item],
      orderDate: now,
      expectedDispatch: _expectedDispatch,
      status: _status,
      notes: _notesCtrl.text.trim(),
      createdAt: now,
      createdByUserId: auth?.id,
    );

    try {
      await outboundProv.createOrder(
        order,
        actorId: auth?.id,
        actorName: auth?.name,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not create outbound order: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vehicles = context.watch<VehicleProvider>().vehicles;
    final products = context.watch<InventoryProvider>().allProducts;
    final zones = context.watch<ZoneProvider>().zones;

    if (_selectedVehicleId != null && !vehicles.any((v) => v.id == _selectedVehicleId)) {
      _selectedVehicleId = null;
    }
    _selectedVehicleId ??= vehicles.isNotEmpty ? vehicles.first.id : null;

    if (_selectedZoneId != null && !zones.any((z) => z.id == _selectedZoneId)) {
      _selectedZoneId = null;
    }

    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        top: 24,
        left: 24,
        right: 24,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withAlpha(80),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Create Outbound Order',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _customerCtrl,
                decoration: InputDecoration(
                  labelText: 'Customer Name *',
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                ),
                validator: (v) => v == null || v.trim().isEmpty ? 'Customer name is required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _contactCtrl,
                decoration: InputDecoration(
                  labelText: 'Customer Contact',
                  prefixIcon: const Icon(Icons.phone_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressCtrl,
                decoration: InputDecoration(
                  labelText: 'Delivery Address *',
                  prefixIcon: const Icon(Icons.location_on_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                ),
                validator: (v) => v == null || v.trim().isEmpty ? 'Delivery address is required' : null,
              ),
              const SizedBox(height: 12),
              if (vehicles.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: _selectedVehicleId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Linked Vehicle *',
                    prefixIcon: const Icon(Icons.local_shipping_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                  ),
                  items: vehicles
                      .map((v) => DropdownMenuItem(
                            value: v.id,
                            child: Text('${v.name} (${v.registrationNumber})', overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: _saving ? null : (v) => setState(() => _selectedVehicleId = v),
                  validator: (v) => v == null || v.isEmpty ? 'Select a vehicle' : null,
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer.withAlpha(120),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No vehicles found in Firestore. Add a vehicle first to link an outbound order.',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onErrorContainer),
                      ),
                      const SizedBox(height: 6),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const VehiclesScreen()));
                        },
                        icon: const Icon(Icons.local_shipping_rounded),
                        label: const Text('Open Vehicles'),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              DropdownButtonFormField<OutboundStatus>(
                value: _status,
                decoration: InputDecoration(
                  labelText: 'Initial Status',
                  prefixIcon: const Icon(Icons.flag_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                ),
                items: const [
                  DropdownMenuItem(value: OutboundStatus.pending, child: Text('Pending')),
                  DropdownMenuItem(value: OutboundStatus.picking, child: Text('Picking')),
                  DropdownMenuItem(value: OutboundStatus.packed, child: Text('Packed')),
                ],
                onChanged: _saving ? null : (v) => setState(() => _status = v ?? OutboundStatus.pending),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule_rounded),
                title: Text('Expected: ${DateFormat('MMM dd, h:mm a').format(_expectedDispatch)}'),
                trailing: TextButton(
                  onPressed: _saving ? null : _pickExpectedDispatch,
                  child: const Text('Change'),
                ),
              ),
              if (products.isNotEmpty) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  value: _selectedProductId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Product Template (optional)',
                    prefixIcon: const Icon(Icons.inventory_2_outlined),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                  ),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Custom item')),
                    ...products.map((p) => DropdownMenuItem<String?>(
                          value: p.id,
                          child: Text('${p.name} (${p.sku})', overflow: TextOverflow.ellipsis),
                        )),
                  ],
                  onChanged: _saving
                      ? null
                      : (id) {
                          final match = id == null ? null : products.where((p) => p.id == id).firstOrNull;
                          _applyProductTemplate(match);
                        },
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _itemNameCtrl,
                decoration: InputDecoration(
                  labelText: 'Item / Goods Name *',
                  prefixIcon: const Icon(Icons.category_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                ),
                validator: (v) => v == null || v.trim().isEmpty ? 'Item name is required' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _skuCtrl,
                      decoration: InputDecoration(
                        labelText: 'SKU',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Quantity *',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                      ),
                      validator: (v) {
                        final q = int.tryParse(v?.trim() ?? '');
                        if (q == null || q <= 0) return 'Enter > 0';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Unit Price',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                      ),
                      validator: (v) {
                        final p = double.tryParse(v?.trim() ?? '');
                        if (p == null || p < 0) return 'Invalid';
                        return null;
                      },
                    ),
                  ),
                  if (zones.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        value: _selectedZoneId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Source Zone',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          filled: true,
                        ),
                        items: [
                          const DropdownMenuItem<String?>(value: null, child: Text('Unassigned')),
                          ...zones.map((z) => DropdownMenuItem<String?>(
                                value: z.id,
                                child: Text(z.name, overflow: TextOverflow.ellipsis),
                              )),
                        ],
                        onChanged: _saving ? null : (v) => setState(() => _selectedZoneId = v),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Notes',
                  prefixIcon: const Icon(Icons.note_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: (_saving || _selectedVehicleId == null) ? null : _save,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Create Outbound Order', style: TextStyle(fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
