import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/utils/helpers.dart';

/// Worker-facing Zones browser — shows all warehouse zones with their items.
class WorkerZonesScreen extends StatefulWidget {
  const WorkerZonesScreen({super.key});
  @override
  State<WorkerZonesScreen> createState() => _WorkerZonesScreenState();
}

class _WorkerZonesScreenState extends State<WorkerZonesScreen> {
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
      appBar: AppBar(automaticallyImplyLeading: false, title: const Text('Zones')),
      body: SafeArea(
        child: zoneProv.isLoading
            ? const Center(child: CircularProgressIndicator())
            : zoneProv.zones.isEmpty
                ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.grid_view_rounded, size: 56, color: theme.colorScheme.onSurface.withAlpha(60)),
                    const SizedBox(height: 12),
                    Text('No zones configured yet', style: theme.textTheme.titleMedium),
                    Text('Ask your admin to create zones', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(120))),
                  ]))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: zoneProv.zones.length,
                    itemBuilder: (ctx, i) {
                      final zone = zoneProv.zones[i];
                      final items = invProv.getByZone(zone.id);
                      return _ZoneExpandable(zone: zone, items: items, theme: theme);
                    },
                  ),
      ),
    );
  }
}

class _ZoneExpandable extends StatefulWidget {
  final Zone zone;
  final List<Product> items;
  final ThemeData theme;
  const _ZoneExpandable({required this.zone, required this.items, required this.theme});
  @override
  State<_ZoneExpandable> createState() => _ZoneExpandableState();
}

class _ZoneExpandableState extends State<_ZoneExpandable> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final pct = widget.zone.occupancyPercentage / 100;
    final barColor = widget.zone.isAtCapacity ? Colors.red : widget.zone.isNearCapacity ? Colors.orange : Colors.teal;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: theme.colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(10)), child: Icon(Icons.grid_view_rounded, color: theme.colorScheme.onSecondaryContainer, size: 18)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.zone.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15), overflow: TextOverflow.ellipsis),
                  Text('${widget.zone.code} • ${enumLabel(widget.zone.type.name)} • ${widget.items.length} items',
                      style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withAlpha(150))),
                ])),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.expand_more_rounded),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: pct.clamp(0.0, 1.0), minHeight: 8, backgroundColor: theme.colorScheme.surfaceVariant, color: barColor))),
                const SizedBox(width: 10),
                Text('${widget.zone.currentOccupancy}/${widget.zone.capacity}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: barColor)),
              ]),
            ]),
          ),
        ),
        if (_expanded) ...[
          const Divider(height: 1),
          if (widget.items.isEmpty)
            const Padding(padding: EdgeInsets.all(16), child: Text('No items in this zone', style: TextStyle(color: Colors.grey)))
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: widget.items.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 16, endIndent: 16),
              itemBuilder: (ctx, i) {
                final p = widget.items[i];
                return ListTile(
                  leading: Icon(Icons.inventory_2_rounded, color: p.isLowStock ? Colors.red : theme.colorScheme.primary, size: 20),
                  title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                  subtitle: Text('SKU: ${p.sku} • Qty: ${p.quantity}', style: const TextStyle(fontSize: 12)),
                  trailing: p.isLowStock
                      ? Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: Colors.red.withAlpha(30), borderRadius: BorderRadius.circular(8)), child: const Text('LOW', style: TextStyle(color: Colors.red, fontSize: 11, fontWeight: FontWeight.w700)))
                      : null,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                );
              },
            ),
        ],
      ]),
    );
  }
}
