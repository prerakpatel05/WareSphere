import 'package:flutter/material.dart';
import 'package:waresphere/models/vehicle.dart';
import 'package:waresphere/models/outbound_order.dart';
import 'package:waresphere/models/inbound_order.dart';
import 'package:waresphere/services/data_service.dart';
import 'package:intl/intl.dart';

class VehiclesScreen extends StatefulWidget {
  const VehiclesScreen({super.key});

  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> {
  List<Vehicle> _vehicles = [];
  List<OutboundOrder> _outbound = [];
  List<InboundOrder> _inbound = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final vehicles = await DataService.instance.getVehicles();
      final outbound = await DataService.instance.getOutboundOrders();
      final inbound = await DataService.instance.getInboundOrders();
      setState(() {
        _vehicles = vehicles;
        _outbound = outbound;
        _inbound = inbound;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Vehicle Management'),
        actions: [
          IconButton(
            onPressed: _showAddVehicle,
            icon: const Icon(Icons.add),
            tooltip: 'Add Vehicle',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _vehicles.isEmpty
              ? const Center(child: Text('No vehicles'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _vehicles.length,
                  itemBuilder: (context, index) {
                    final vehicle = _vehicles[index];
                    final assignedOutbound = _outbound
                        .where((o) => vehicle.assignedOutboundOrderIds.contains(o.id))
                        .toList();
                    final assignedInbound = _inbound
                        .where((o) => vehicle.assignedInboundOrderIds.contains(o.id))
                        .toList();
                    final loadPct = vehicle.loadPercentage;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(_getVehicleIcon(vehicle.type), size: 32),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              vehicle.name,
                                              style: theme.textTheme.titleMedium?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.edit, color: Colors.blue),
                                            tooltip: 'Edit Vehicle',
                                            onPressed: () => _showEditVehicle(vehicle),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.delete, color: Colors.red),
                                            tooltip: 'Delete Vehicle',
                                            onPressed: () => _confirmDelete(vehicle),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        vehicle.registrationNumber,
                                        style: theme.textTheme.bodyMedium?.copyWith(
                                          color: theme.colorScheme.onSurface.withOpacity( 0.7),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(vehicle.status).withOpacity( 0.2),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    vehicle.status.name.toUpperCase(),
                                    style: TextStyle(
                                      color: _getStatusColor(vehicle.status),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Load indicator
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: LinearProgressIndicator(
                                          value: loadPct,
                                          minHeight: 8,
                                          backgroundColor: theme.colorScheme.surfaceVariant.withOpacity( 0.4),
                                          color: vehicle.isOverCapacity ? Colors.red : Colors.green,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text('${(loadPct * 100).round()}%'),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Load: ${vehicle.currentLoadUnits} / ${vehicle.capacity.toStringAsFixed(0)} units',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: vehicle.isOverCapacity ? Colors.red : theme.colorScheme.onSurface.withOpacity( 0.7),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Fuel Level'),
                                      Text(
                                        '${vehicle.fuelLevel.toStringAsFixed(0)}%',
                                        style: theme.textTheme.titleSmall?.copyWith(
                                          color: vehicle.isLowFuel ? Colors.red : null,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Next Maintenance'),
                                      Text(
                                        DateFormat('MMM dd').format(vehicle.nextMaintenanceDue),
                                        style: theme.textTheme.titleSmall?.copyWith(
                                          color: vehicle.isMaintenanceDue ? Colors.orange : null,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ElevatedButton.icon(
                                  onPressed: () => _showAssignOrders(vehicle),
                                  icon: const Icon(Icons.assignment),
                                  label: const Text('Assign Goods'),
                                ),
                                if (assignedOutbound.isNotEmpty || assignedInbound.isNotEmpty)
                                  OutlinedButton.icon(
                                    onPressed: () => _clearAssignments(vehicle),
                                    icon: const Icon(Icons.clear_all),
                                    label: const Text('Clear Assignments'),
                                  ),
                                if (vehicle.status == VehicleStatus.inUse)
                                  OutlinedButton.icon(
                                    onPressed: () => _markAvailable(vehicle),
                                    icon: const Icon(Icons.done),
                                    label: const Text('Mark Available'),
                                  ),
                              ],
                            ),
                            if (assignedOutbound.isNotEmpty || assignedInbound.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Assigned: ${assignedOutbound.length} outbound, ${assignedInbound.length} inbound',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  Future<void> _showAddVehicle() async {
    await _showVehicleForm();
  }

  Future<void> _showEditVehicle(Vehicle vehicle) async {
    await _showVehicleForm(existing: vehicle);
  }

  Future<void> _showVehicleForm({Vehicle? existing}) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final regCtrl = TextEditingController(text: existing?.registrationNumber ?? '');
    final capacityCtrl = TextEditingController(text: existing?.capacity.toString() ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    VehicleType type = existing?.type ?? VehicleType.truck;
    VehicleStatus status = existing?.status ?? VehicleStatus.available;
    DateTime lastMaint = existing?.lastMaintenance ?? DateTime.now().subtract(const Duration(days: 30));
    DateTime nextMaint = existing?.nextMaintenanceDue ?? DateTime.now().add(const Duration(days: 60));
    double fuel = existing?.fuelLevel ?? 100.0;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) {
        final insets = MediaQuery.of(context).viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: insets),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(existing == null ? 'Add Vehicle' : 'Edit Vehicle', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.directions_car)),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: regCtrl,
                    decoration: const InputDecoration(labelText: 'Registration Number', prefixIcon: Icon(Icons.confirmation_number)),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<VehicleType>(
                    value: type,
                    items: VehicleType.values.map((t) => DropdownMenuItem(value: t, child: Text(t.name))).toList(),
                    onChanged: (v) => type = v ?? type,
                    decoration: const InputDecoration(labelText: 'Type', prefixIcon: Icon(Icons.category)),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<VehicleStatus>(
                    value: status,
                    items: VehicleStatus.values.map((s) => DropdownMenuItem(value: s, child: Text(s.name))).toList(),
                    onChanged: (v) => status = v ?? status,
                    decoration: const InputDecoration(labelText: 'Status', prefixIcon: Icon(Icons.info)),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: capacityCtrl,
                    decoration: const InputDecoration(labelText: 'Capacity (units)', prefixIcon: Icon(Icons.scale)),
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Required';
                      final num? n = num.tryParse(v);
                      if (n == null || n <= 0) return 'Enter a valid number';
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Last Maintenance'),
                            TextButton(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: lastMaint,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null) setState(() => lastMaint = picked);
                              },
                              child: Text(DateFormat('yMMMd').format(lastMaint)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Next Maintenance'),
                            TextButton(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: nextMaint,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null) setState(() => nextMaint = picked);
                              },
                              child: Text(DateFormat('yMMMd').format(nextMaint)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('Fuel: '),
                      Expanded(
                        child: Slider(
                          value: fuel,
                          onChanged: (v) => setState(() => fuel = v),
                          divisions: 20,
                          min: 0,
                          max: 100,
                          label: '${fuel.round()}%'
                        ),
                      ),
                      Text('${fuel.round()}%'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(labelText: 'Notes', prefixIcon: Icon(Icons.note_alt)),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          final now = DateTime.now();
                          final vehicle = (existing ?? Vehicle(
                            id: 'veh_${now.millisecondsSinceEpoch}',
                            name: nameCtrl.text.trim(),
                            registrationNumber: regCtrl.text.trim(),
                            type: type,
                            capacity: double.parse(capacityCtrl.text.trim()),
                            lastMaintenance: lastMaint,
                            nextMaintenanceDue: nextMaint,
                            fuelLevel: fuel,
                            notes: notesCtrl.text.trim(),
                            createdAt: now,
                          )).copyWith(
                            name: nameCtrl.text.trim(),
                            registrationNumber: regCtrl.text.trim(),
                            type: type,
                            status: status,
                            capacity: double.parse(capacityCtrl.text.trim()),
                            lastMaintenance: lastMaint,
                            nextMaintenanceDue: nextMaint,
                            fuelLevel: fuel,
                            notes: notesCtrl.text.trim(),
                          );
                          if (existing == null) {
                            await DataService.instance.addVehicle(vehicle);
                          } else {
                            await DataService.instance.updateVehicle(vehicle);
                          }
                          if (mounted) {
                            Navigator.pop(context);
                            _loadData();
                          }
                        },
                        child: Text(existing == null ? 'Add' : 'Save'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(Vehicle vehicle) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Vehicle'),
        content: Text('Are you sure you want to delete ${vehicle.name}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await DataService.instance.deleteVehicle(vehicle.id);
      _loadData();
    }
  }

  Future<void> _showAssignOrders(Vehicle vehicle) async {
    // Build available orders lists
    final availableOutbound = _outbound
        .where((o) => ![OutboundStatus.dispatched, OutboundStatus.delivered].contains(o.status))
        .toList();
    final availableInbound = _inbound
        .where((o) => o.status != InboundStatus.processed)
        .toList();

    final selectedOutbound = vehicle.assignedOutboundOrderIds.toSet();
    final selectedInbound = vehicle.assignedInboundOrderIds.toSet();

    int calcLoadUnits(Set<String> outIds, Set<String> inIds) {
      final outUnits = _outbound
          .where((o) => outIds.contains(o.id))
          .fold<int>(0, (sum, o) => sum + o.totalItems);
      final inUnits = _inbound
          .where((o) => inIds.contains(o.id))
          .fold<int>(0, (sum, o) => sum + o.totalItems);
      return outUnits + inUnits;
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.8,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          builder: (context, scroll) {
            return StatefulBuilder(
              builder: (context, setSheet) {
                final prospectiveLoad = calcLoadUnits(selectedOutbound, selectedInbound);
                final over = prospectiveLoad > vehicle.capacity;

                return SingleChildScrollView(
                  controller: scroll,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Assign Goods to ${vehicle.name}', style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 12),
                      Text(
                        'Planned Load: $prospectiveLoad / ${vehicle.capacity.toStringAsFixed(0)} units',
                        style: TextStyle(color: over ? Colors.red : null),
                      ),
                      const SizedBox(height: 12),
                      Text('Outbound Orders', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      ...availableOutbound.map((o) => CheckboxListTile(
                            title: Text('#${o.id} â€¢ ${o.customerName}'),
                            subtitle: Text('${o.totalItems} items â€¢ ${o.status.name}'),
                            value: selectedOutbound.contains(o.id),
                            onChanged: (v) {
                              setSheet(() {
                                if (v == true) {
                                  selectedOutbound.add(o.id);
                                } else {
                                  selectedOutbound.remove(o.id);
                                }
                              });
                            },
                          )),
                      const SizedBox(height: 12),
                      Text('Inbound Orders', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      ...availableInbound.map((o) => CheckboxListTile(
                            title: Text('#${o.id} â€¢ ${o.supplierName}'),
                            subtitle: Text('${o.totalItems} items â€¢ ${o.status.name}'),
                            value: selectedInbound.contains(o.id),
                            onChanged: (v) {
                              setSheet(() {
                                if (v == true) {
                                  selectedInbound.add(o.id);
                                } else {
                                  selectedInbound.remove(o.id);
                                }
                              });
                            },
                          )),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: () async {
                              final updated = vehicle.copyWith(
                                assignedOutboundOrderIds: selectedOutbound.toList(),
                                assignedInboundOrderIds: selectedInbound.toList(),
                                currentLoadUnits: calcLoadUnits(selectedOutbound, selectedInbound),
                                status: (selectedOutbound.isNotEmpty || selectedInbound.isNotEmpty)
                                    ? VehicleStatus.inUse
                                    : VehicleStatus.available,
                              );
                              await DataService.instance.updateVehicle(updated);
                              if (mounted) {
                                Navigator.pop(context);
                                _loadData();
                              }
                            },
                            icon: const Icon(Icons.save),
                            label: const Text('Save Assignments'),
                          ),
                        ],
                      )
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _clearAssignments(Vehicle vehicle) async {
    final updated = vehicle.copyWith(
      assignedOutboundOrderIds: [],
      assignedInboundOrderIds: [],
      currentLoadUnits: 0,
      status: VehicleStatus.available,
    );
    await DataService.instance.updateVehicle(updated);
    _loadData();
  }

  Future<void> _markAvailable(Vehicle vehicle) async {
    final updated = vehicle.copyWith(status: VehicleStatus.available);
    await DataService.instance.updateVehicle(updated);
    _loadData();
  }

  IconData _getVehicleIcon(VehicleType type) {
    switch (type) {
      case VehicleType.forklift:
        return Icons.precision_manufacturing;
      case VehicleType.truck:
        return Icons.local_shipping;
      case VehicleType.van:
        return Icons.airport_shuttle;
      case VehicleType.dolly:
        return Icons.luggage;
      case VehicleType.crane:
        return Icons.construction;
    }
  }

  Color _getStatusColor(VehicleStatus status) {
    switch (status) {
      case VehicleStatus.available:
        return Colors.green;
      case VehicleStatus.inUse:
        return Colors.blue;
      case VehicleStatus.maintenance:
        return Colors.orange;
      case VehicleStatus.outOfService:
        return Colors.red;
    }
  }
}
