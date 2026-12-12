import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/utils/helpers.dart';

/// Zone Management screen — Admin can view, create, edit, and delete zones.
/// Each zone card shows occupancy bar, item count, and "Last updated" timestamp.
class ZonesScreen extends StatefulWidget {
  final bool openCreateOnLaunch;

  const ZonesScreen({super.key, this.openCreateOnLaunch = false});
  @override
  State<ZonesScreen> createState() => _ZonesScreenState();
}

class _ZonesScreenState extends State<ZonesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ZoneProvider>().loadZones();
      context.read<InventoryProvider>().loadProducts();
      if (widget.openCreateOnLaunch) {
        _showZoneSheet(context, context.read<ZoneProvider>());
      }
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
                        itemsInZone: itemsInZone,
                        onEdit: () => _showZoneSheet(context, zoneProv, existing: zone),
                        onDelete: () => _confirmDelete(context, zone, zoneProv, itemsInZone.length),
                      );
                    },
                  ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext ctx, Zone zone, ZoneProvider prov, int itemCount) async {
    if (itemCount > 0) {
      await showDialog<void>(
        context: ctx,
        builder: (c) => AlertDialog(
          title: const Text('Cannot Delete Zone'),
          content: Text(
            '"${zone.name}" still contains $itemCount product${itemCount == 1 ? '' : 's'}. Move or delete those products before deleting this zone.',
          ),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK')),
          ],
        ),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: ctx,
      builder: (c) => AlertDialog(
        title: const Text('Delete Zone'),
        content: Text('Delete "${zone.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), style: FilledButton.styleFrom(backgroundColor: Colors.red), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await prov.deleteZone(zone.id);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not delete zone: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _showZoneSheet(BuildContext context, ZoneProvider prov, {Zone? existing}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ZoneSheet(prov: prov, existing: existing),
    );
  }
}

class _ZoneSheet extends StatefulWidget {
  final ZoneProvider prov;
  final Zone? existing;

  const _ZoneSheet({required this.prov, this.existing});

  @override
  State<_ZoneSheet> createState() => _ZoneSheetState();
}

class _ZoneSheetState extends State<_ZoneSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _capCtrl;

  late ZoneType _type;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _codeCtrl = TextEditingController(text: existing?.code ?? '');
    _descCtrl = TextEditingController(text: existing?.description ?? '');
    _capCtrl = TextEditingController(text: existing?.capacity.toString() ?? '');
    _type = existing?.type ?? ZoneType.storage;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _descCtrl.dispose();
    _capCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;

    final name = _nameCtrl.text.trim();
    final code = _codeCtrl.text.trim().toUpperCase();
    final cap = int.tryParse(_capCtrl.text.trim()) ?? 0;

    if (name.isEmpty || code.isEmpty || cap <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields correctly.')),
      );
      return;
    }

    setState(() => _isSaving = true);

    final existing = widget.existing;
    final desc = _descCtrl.text.trim();

    try {
      if (existing == null) {
        final zone = widget.prov.createZone(
          name: name,
          code: code,
          type: _type,
          capacity: cap,
          description: desc,
        );
        await widget.prov.addZone(zone);
      } else {
        await widget.prov.updateZone(
          existing.copyWith(
            name: name,
            code: code,
            type: _type,
            capacity: cap,
            description: desc,
          ),
        );
      }
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save zone: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final existing = widget.existing;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
          top: 24,
          left: 24,
          right: 24,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      existing == null ? 'Create Zone' : 'Edit Zone',
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Cancel',
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _field(_nameCtrl, 'Zone Name *', Icons.label_outline_rounded),
              const SizedBox(height: 12),
              _field(_codeCtrl, 'Zone Code (e.g. STG-A) *', Icons.qr_code_rounded),
              const SizedBox(height: 12),
              _field(_descCtrl, 'Description', Icons.description_outlined),
              const SizedBox(height: 12),
              _field(_capCtrl, 'Capacity (product types)', Icons.storage_rounded, type: TextInputType.number),
              const SizedBox(height: 12),
              DropdownButtonFormField<ZoneType>(
                value: _type,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Zone Type',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                ),
                items: ZoneType.values
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(
                          enumLabel(t.name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _isSaving
                    ? null
                    : (v) {
                        if (v != null) setState(() => _type = v);
                      },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSaving ? null : _submit,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(
                          existing == null ? 'Create Zone' : 'Save Changes',
                          style: const TextStyle(fontSize: 16),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String label, IconData icon, {TextInputType? type}) =>
      TextField(
        controller: ctrl,
        enabled: !_isSaving,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true,
        ),
      );
}

class _ZoneCard extends StatelessWidget {
  final Zone zone;
  final List<Product> itemsInZone;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _ZoneCard({required this.zone, required this.itemsInZone, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final occupancy = zone.computeOccupancy(itemsInZone);
    final barColor = zoneOccupancyColor(occupancy.status);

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
            Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: occupancy.barValue, minHeight: 8, backgroundColor: theme.colorScheme.surfaceVariant, color: barColor))),
            const SizedBox(width: 10),
            Text(occupancy.counterLabel, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: barColor)),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            _chip(theme, Icons.inventory_2_outlined, '${itemsInZone.length} items'),
            _chip(theme, Icons.percent_rounded, occupancy.percentageLabel, color: occupancy.isAtCapacity ? barColor : null),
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