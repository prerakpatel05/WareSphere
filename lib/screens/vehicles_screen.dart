import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/inbound_order.dart';
import 'package:waresphere/models/outbound_order.dart';
import 'package:waresphere/models/vehicle.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/inbound_provider.dart';
import 'package:waresphere/providers/outbound_provider.dart';
import 'package:waresphere/providers/vehicle_provider.dart';
import 'package:waresphere/screens/inbound_screen.dart';
import 'package:waresphere/screens/outbound_screen.dart';

class VehiclesScreen extends StatefulWidget {
  final bool openCreateOnLaunch;

  const VehiclesScreen({super.key, this.openCreateOnLaunch = false});

  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.openCreateOnLaunch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showAddVehicle();
      });
    }
  }
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vehProv = context.watch<VehicleProvider>();
    final inboundProv = context.watch<InboundProvider>();
    final outboundProv = context.watch<OutboundProvider>();
    final vehicles = vehProv.vehicles;
    final inboundOrders = inboundProv.orders;
    final outboundOrders = outboundProv.orders;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Vehicle Management'),
        actions: [
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const InboundScreen()),
            ),
            icon: const Icon(Icons.move_to_inbox_rounded),
            tooltip: 'Inbound Orders',
          ),
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const OutboundScreen()),
            ),
            icon: const Icon(Icons.outbox_rounded),
            tooltip: 'Outbound Orders',
          ),
          IconButton(
            onPressed: _showAddVehicle,
            icon: const Icon(Icons.add),
            tooltip: 'Add Vehicle',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => Future.wait([
          vehProv.loadVehicles(),
          inboundProv.loadOrders(),
          outboundProv.loadOrders(),
        ]),
        child: vehProv.isLoading && vehicles.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : vehProv.error != null && vehicles.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.error_outline_rounded, size: 48, color: theme.colorScheme.error),
                          const SizedBox(height: 12),
                          Text(vehProv.error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: vehProv.loadVehicles,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : vehicles.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('No vehicles'),
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              onPressed: _showAddVehicle,
                              icon: const Icon(Icons.add),
                              label: const Text('Add Vehicle'),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: vehicles.length,
                        itemBuilder: (context, index) {
                          final vehicle = vehicles[index];
                          final assignedOutbound = outboundOrders
                              .where((o) =>
                                  o.vehicleId == vehicle.id ||
                                  vehicle.assignedOutboundOrderIds.contains(o.id))
                              .toList();
                          final assignedInbound = inboundOrders
                              .where((o) =>
                                  o.vehicleId == vehicle.id ||
                                  vehicle.assignedInboundOrderIds.contains(o.id))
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
                                                color: theme.colorScheme.onSurface.withOpacity(0.7),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: _getStatusColor(vehicle.status).withOpacity(0.2),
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
                                                backgroundColor:
                                                    theme.colorScheme.surfaceVariant.withOpacity(0.4),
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
                                          color: vehicle.isOverCapacity
                                              ? Colors.red
                                              : theme.colorScheme.onSurface.withOpacity(0.7),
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
                                        onPressed: () => _showAssignOrders(vehicle, inboundOrders, outboundOrders),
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
      ),
    );
  }

  Future<void> _showAddVehicle() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => const _VehicleFormSheet(),
    );
  }

  Future<void> _showEditVehicle(Vehicle vehicle) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => _VehicleFormSheet(existing: vehicle),
    );
  }

  Future<void> _confirmDelete(Vehicle vehicle) async {
    final inboundOrders = context.read<InboundProvider>().orders;
    final outboundOrders = context.read<OutboundProvider>().orders;
    final linkedInCount = inboundOrders.where((o) => o.vehicleId == vehicle.id).length;
    final linkedOutCount = outboundOrders.where((o) => o.vehicleId == vehicle.id).length;
    if (linkedInCount > 0 || linkedOutCount > 0) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Cannot Delete Vehicle'),
          content: Text(
            '${vehicle.name} is linked to $linkedInCount inbound and $linkedOutCount outbound order(s).',
          ),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK')),
          ],
        ),
      );
      return;
    }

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
    if (ok == true && mounted) {
      final auth = context.read<AuthProvider>().currentUser;
      try {
        await context.read<VehicleProvider>().deleteVehicle(
              vehicle.id,
              actorId: auth?.id,
              actorName: auth?.name,
            );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete vehicle: $e')),
        );
      }
    }
  }

  Future<void> _showAssignOrders(
    Vehicle vehicle,
    List<InboundOrder> inboundOrders,
    List<OutboundOrder> outboundOrders,
  ) async {
    final availableOutbound = outboundOrders
        .where((o) => ![OutboundStatus.dispatched, OutboundStatus.delivered].contains(o.status))
        .toList();
    final availableInbound = inboundOrders
        .where((o) => o.status != InboundStatus.processed)
        .toList();

    final selectedOutbound = outboundOrders
        .where((o) => o.vehicleId == vehicle.id || vehicle.assignedOutboundOrderIds.contains(o.id))
        .map((o) => o.id)
        .toSet();
    final selectedInbound = inboundOrders
        .where((o) => o.vehicleId == vehicle.id || vehicle.assignedInboundOrderIds.contains(o.id))
        .map((o) => o.id)
        .toSet();

    int calcLoadUnits(Set<String> outIds, Set<String> inIds) {
      final outUnits = outboundOrders
          .where((o) => outIds.contains(o.id))
          .fold<int>(0, (sum, o) => sum + o.totalItems);
      final inUnits = inboundOrders
          .where((o) => inIds.contains(o.id))
          .fold<int>(0, (sum, o) => sum + o.totalItems);
      return outUnits + inUnits;
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.8,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          builder: (_, scroll) {
            return StatefulBuilder(
              builder: (ctx, setSheet) {
                final prospectiveLoad = calcLoadUnits(selectedOutbound, selectedInbound);
                final over = prospectiveLoad > vehicle.capacity;

                return SingleChildScrollView(
                  controller: scroll,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Assign Goods to ${vehicle.name}', style: Theme.of(ctx).textTheme.titleLarge),
                      const SizedBox(height: 12),
                      Text(
                        'Planned Load: $prospectiveLoad / ${vehicle.capacity.toStringAsFixed(0)} units',
                        style: TextStyle(color: over ? Colors.red : null),
                      ),
                      const SizedBox(height: 12),
                      Text('Outbound Orders', style: Theme.of(ctx).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      ...availableOutbound.map((o) => CheckboxListTile(
                            title: Text('#${o.id} • ${o.customerName}'),
                            subtitle: Text('${o.totalItems} items • ${o.status.name}'),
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
                      Text('Inbound Orders', style: Theme.of(ctx).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      ...availableInbound.map((o) => CheckboxListTile(
                            title: Text('#${o.id} • ${o.supplierName}'),
                            subtitle: Text('${o.totalItems} items • ${o.status.name}'),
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
                          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: () async {
                              final auth = context.read<AuthProvider>().currentUser;
                              await context.read<VehicleProvider>().saveOrderAssignments(
                                    vehicle: vehicle,
                                    outboundOrderIds: selectedOutbound.toList(),
                                    inboundOrderIds: selectedInbound.toList(),
                                    currentLoadUnits: calcLoadUnits(selectedOutbound, selectedInbound),
                                    actorId: auth?.id,
                                    actorName: auth?.name,
                                  );
                              if (ctx.mounted) Navigator.pop(ctx);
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
    final auth = context.read<AuthProvider>().currentUser;
    final updated = vehicle.copyWith(
      assignedOutboundOrderIds: [],
      assignedInboundOrderIds: [],
      currentLoadUnits: 0,
      status: VehicleStatus.available,
    );
    await context.read<VehicleProvider>().updateVehicle(
          updated,
          actorId: auth?.id,
          actorName: auth?.name,
        );
  }

  Future<void> _markAvailable(Vehicle vehicle) async {
    final auth = context.read<AuthProvider>().currentUser;
    final updated = vehicle.copyWith(status: VehicleStatus.available);
    await context.read<VehicleProvider>().updateVehicle(
          updated,
          actorId: auth?.id,
          actorName: auth?.name,
        );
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

class _VehicleFormSheet extends StatefulWidget {
  final Vehicle? existing;
  const _VehicleFormSheet({this.existing});

  @override
  State<_VehicleFormSheet> createState() => _VehicleFormSheetState();
}

class _VehicleFormSheetState extends State<_VehicleFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _regCtrl;
  late final TextEditingController _capacityCtrl;
  late final TextEditingController _notesCtrl;

  late VehicleType _type;
  late VehicleStatus _status;
  late DateTime _lastMaint;
  late DateTime _nextMaint;
  late double _fuel;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _regCtrl = TextEditingController(text: e?.registrationNumber ?? '');
    _capacityCtrl = TextEditingController(text: e?.capacity.toString() ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _type = e?.type ?? VehicleType.truck;
    _status = e?.status ?? VehicleStatus.available;
    _lastMaint = e?.lastMaintenance ?? DateTime.now().subtract(const Duration(days: 30));
    _nextMaint = e?.nextMaintenanceDue ?? DateTime.now().add(const Duration(days: 60));
    _fuel = e?.fuelLevel ?? 100.0;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _regCtrl.dispose();
    _capacityCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final auth = context.read<AuthProvider>().currentUser;
    final vehProv = context.read<VehicleProvider>();
    final now = DateTime.now();
    final vehicle = (widget.existing ??
            Vehicle(
              id: 'veh_${now.millisecondsSinceEpoch}',
              name: _nameCtrl.text.trim(),
              registrationNumber: _regCtrl.text.trim(),
              type: _type,
              capacity: double.parse(_capacityCtrl.text.trim()),
              lastMaintenance: _lastMaint,
              nextMaintenanceDue: _nextMaint,
              fuelLevel: _fuel,
              notes: _notesCtrl.text.trim(),
              createdAt: now,
            ))
        .copyWith(
      name: _nameCtrl.text.trim(),
      registrationNumber: _regCtrl.text.trim(),
      type: _type,
      status: _status,
      capacity: double.parse(_capacityCtrl.text.trim()),
      lastMaintenance: _lastMaint,
      nextMaintenanceDue: _nextMaint,
      fuelLevel: _fuel,
      notes: _notesCtrl.text.trim(),
    );

    try {
      if (widget.existing == null) {
        await vehProv.addVehicle(vehicle, actorId: auth?.id, actorName: auth?.name);
      } else {
        await vehProv.updateVehicle(vehicle, actorId: auth?.id, actorName: auth?.name);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save vehicle: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: insets),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.existing == null ? 'Add Vehicle' : 'Edit Vehicle',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.directions_car)),
                validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _regCtrl,
                decoration: const InputDecoration(
                    labelText: 'Registration Number', prefixIcon: Icon(Icons.confirmation_number)),
                validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<VehicleType>(
                value: _type,
                items: VehicleType.values.map((t) => DropdownMenuItem(value: t, child: Text(t.name))).toList(),
                onChanged: _saving ? null : (v) => setState(() => _type = v ?? _type),
                decoration: const InputDecoration(labelText: 'Type', prefixIcon: Icon(Icons.category)),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<VehicleStatus>(
                value: _status,
                items: VehicleStatus.values.map((s) => DropdownMenuItem(value: s, child: Text(s.name))).toList(),
                onChanged: _saving ? null : (v) => setState(() => _status = v ?? _status),
                decoration: const InputDecoration(labelText: 'Status', prefixIcon: Icon(Icons.info)),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _capacityCtrl,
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
                          onPressed: _saving
                              ? null
                              : () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _lastMaint,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2100),
                                  );
                                  if (picked != null && mounted) setState(() => _lastMaint = picked);
                                },
                          child: Text(DateFormat('yMMMd').format(_lastMaint)),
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
                          onPressed: _saving
                              ? null
                              : () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _nextMaint,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2100),
                                  );
                                  if (picked != null && mounted) setState(() => _nextMaint = picked);
                                },
                          child: Text(DateFormat('yMMMd').format(_nextMaint)),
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
                      value: _fuel,
                      onChanged: _saving ? null : (v) => setState(() => _fuel = v),
                      divisions: 20,
                      min: 0,
                      max: 100,
                      label: '${_fuel.round()}%',
                    ),
                  ),
                  Text('${_fuel.round()}%'),
                ],
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes', prefixIcon: Icon(Icons.note_alt)),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _saving ? null : _save,
                    child: Text(widget.existing == null ? 'Add' : 'Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
