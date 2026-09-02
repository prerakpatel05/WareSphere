import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/utils/helpers.dart';

/// Zone Management screen — Admin can view, create, edit, and delete zones.
/// Each zone card shows occupancy bar, item count, and "Last updated" timestamp.
class ZonesScreen extends StatefulWidget {
  const ZonesScreen({super.key});
  @override
  State<ZonesScreen> createState() => _ZonesScreenState();
}

class _ZonesScreenState extends State<ZonesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ZoneProvider>().loadZones();
      context.read<InventoryProvider>().loadProducts();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final zoneProv = context.watch<ZoneProvider>();
    final invProv = context.watch<InventoryProvider>();

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Zone Management'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: () => zoneProv.loadZones()),
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Add Zone',
            onPressed: () => _showZoneSheet(context, zoneProv),
          ),
        ],
      ),
      body: SafeArea(
        child: zoneProv.isLoading
            ? const Center(child: CircularProgressIndicator())
            : zoneProv.zones.isEmpty
                ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.grid_view_rounded, size: 64, color: theme.colorScheme.onSurface.withAlpha(60)),
                    const SizedBox(height: 12),
                    Text('No zones yet', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 6),
                    FilledButton.icon(
                      onPressed: () => _showZoneSheet(context, zoneProv),
                      icon: const Icon(Icons.add),
                      label: const Text('Create first zone'),
                    ),
                  ]))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: zoneProv.zones.length,
                    itemBuilder: (ctx, i) {
                      final zone = zoneProv.zones[i];
                      final itemsInZone = invProv.getByZone(zone.id);
                      return _ZoneCard(
                        zone: zone,
                        itemCount: itemsInZone.length,
                        onEdit: () => _showZoneSheet(context, zoneProv, existing: zone),
                        onDelete: () => _confirmDelete(context, zone, zoneProv),
                      );
                    },
                  ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext ctx, Zone zone, ZoneProvider prov) async {
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (c) => AlertDialog(
        title: const Text('Delete Zone'),
        content: Text('Delete "${zone.name}"? Items in this zone will be unassigned.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), style: FilledButton.styleFrom(backgroundColor: Colors.red), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true && mounted) await prov.deleteZone(zone.id);
  }

  Future<void> _showZoneSheet(BuildContext context, ZoneProvider prov, {Zone? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final capCtrl = TextEditingController(text: existing?.capacity.toString() ?? '');
    ZoneType type = existing?.type ?? ZoneType.storage;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setModal) => Container(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 24, top: 24, left: 24, right: 24),
        decoration: BoxDecoration(color: Theme.of(ctx).colorScheme.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.withAlpha(80), borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 16),
          Text(existing == null ? 'Create Zone' : 'Edit Zone', style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          _field(nameCtrl, 'Zone Name *', Icons.label_outline_rounded),
          const SizedBox(height: 12),
          _field(codeCtrl, 'Zone Code (e.g. STG-A) *', Icons.qr_code_rounded),
          const SizedBox(height: 12),
          _field(descCtrl, 'Description', Icons.description_outlined),
          const SizedBox(height: 12),
          _field(capCtrl, 'Capacity (units) *', Icons.storage_rounded, type: TextInputType.number),
          const SizedBox(height: 12),
          DropdownButtonFormField<ZoneType>(
            value: type,
            decoration: InputDecoration(labelText: 'Zone Type', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true),
            items: ZoneType.values.map((t) => DropdownMenuItem(value: t, child: Text(enumLabel(t.name)))).toList(),
            onChanged: (v) => setModal(() => type = v!),
          ),
          const SizedBox(height: 20),
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty || codeCtrl.text.trim().isEmpty || capCtrl.text.trim().isEmpty) return;
              final cap = int.tryParse(capCtrl.text.trim()) ?? 0;
              if (cap <= 0) return;

              if (existing == null) {
                final zone = prov.createZone(name: nameCtrl.text.trim(), code: codeCtrl.text.trim().toUpperCase(), type: type, capacity: cap, description: descCtrl.text.trim());
                await prov.addZone(zone);
              } else {
                await prov.updateZone(existing.copyWith(name: nameCtrl.text.trim(), code: codeCtrl.text.trim().toUpperCase(), type: type, capacity: cap, description: descCtrl.text.trim()));
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            child: Text(existing == null ? 'Create Zone' : 'Save Changes', style: const TextStyle(fontSize: 16)),
          )),
        ])),
      )),
    );
    nameCtrl.dispose(); codeCtrl.dispose(); descCtrl.dispose(); capCtrl.dispose();
  }

  Widget _field(TextEditingController ctrl, String label, IconData icon, {TextInputType? type}) =>
      TextField(controller: ctrl, keyboardType: type, decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true));
}

class _ZoneCard extends StatelessWidget {
  final Zone zone;
  final int itemCount;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _ZoneCard({required this.zone, required this.itemCount, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = zone.occupancyPercentage / 100;
    final barColor = zone.isAtCapacity ? Colors.red : zone.isNearCapacity ? Colors.orange : Colors.green;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(12)), child: Icon(Icons.grid_view_rounded, color: theme.colorScheme.onPrimaryContainer, size: 20)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(zone.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15), overflow: TextOverflow.ellipsis),
              Text('${zone.code} • ${enumLabel(zone.type.name)}', style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withAlpha(150))),
            ])),
            Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(icon: const Icon(Icons.edit_outlined, size: 18), onPressed: onEdit, tooltip: 'Edit'),
              IconButton(icon: const Icon(Icons.delete_outline_rounded, size: 18), color: theme.colorScheme.error, onPressed: onDelete, tooltip: 'Delete'),
            ]),
          ]),
          if (zone.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(zone.description, style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurface.withAlpha(170)), maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
          const SizedBox(height: 12),
          // Occupancy bar
          Row(children: [
            Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: pct.clamp(0.0, 1.0), minHeight: 8, backgroundColor: theme.colorScheme.surfaceVariant, color: barColor))),
            const SizedBox(width: 10),
            Text('${zone.currentOccupancy}/${zone.capacity}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: barColor)),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            _chip(theme, Icons.inventory_2_outlined, '$itemCount items'),
            _chip(theme, Icons.percent_rounded, '${zone.occupancyPercentage.toStringAsFixed(0)}% full'),
            if (zone.updatedAt != null)
              _chip(theme, Icons.access_time_rounded, 'Updated ${DateFormat('h:mm a').format(zone.updatedAt!)}'),
            if (!zone.isActive)
              _chip(theme, Icons.block_rounded, 'Inactive', color: Colors.red),
          ]),
        ]),
      ),
    );
  }

  Widget _chip(ThemeData theme, IconData icon, String label, {Color? color}) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 13, color: color ?? theme.colorScheme.onSurface.withAlpha(140)),
    const SizedBox(width: 3),
    Text(label, style: TextStyle(fontSize: 12, color: color ?? theme.colorScheme.onSurface.withAlpha(160))),
  ]);
}