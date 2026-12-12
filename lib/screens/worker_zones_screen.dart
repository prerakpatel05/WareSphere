import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/utils/helpers.dart';
import 'package:waresphere/widgets/empty_state.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// Worker-facing Zones browser — shows all warehouse zones with SKU occupancy.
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
      if (!mounted) return;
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
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Zones'),
      ),
      body: SafeArea(
        child: zoneProv.isLoading && zoneProv.zones.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(16),
                children: const [
                  WmsSkeletonBox(height: 112, radius: 18),
                  SizedBox(height: 12),
                  WmsSkeletonBox(height: 112, radius: 18),
                ],
              )
            : zoneProv.zones.isEmpty
                ? const EmptyState(
                    icon: Icons.grid_view_rounded,
                    title: 'No zones configured yet',
                    subtitle: 'Ask your administrator to create warehouse zones.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    itemCount: zoneProv.zones.length,
                    itemBuilder: (ctx, i) {
                      final zone = zoneProv.zones[i];
                      final items = invProv.getByZone(zone.id);
                      return _ZoneExpandable(zone: zone, items: items);
                    },
                  ),
      ),
    );
  }
}

class _ZoneExpandable extends StatefulWidget {
  final Zone zone;
  final List<Product> items;
  const _ZoneExpandable({required this.zone, required this.items});

  @override
  State<_ZoneExpandable> createState() => _ZoneExpandableState();
}

class _ZoneExpandableState extends State<_ZoneExpandable> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final occupancy = widget.zone.computeOccupancy(widget.items);
    final barColor = zoneOccupancyColor(occupancy.status);

    return WmsSurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.vertical(
              top: const Radius.circular(WareSphereRadius.card),
              bottom: Radius.circular(_expanded ? 0 : WareSphereRadius.card),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: WareSphereColors.softMustard,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.grid_view_rounded,
                          color: WareSphereColors.charcoal,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.zone.name,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${widget.zone.code} • ${enumLabel(widget.zone.type.name)} • ${widget.items.length} items • ${occupancy.percentageLabel}',
                              style: theme.textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      AnimatedRotation(
                        turns: _expanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: const Icon(Icons.expand_more_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: occupancy.barValue,
                            minHeight: 8,
                            backgroundColor: theme.brightness == Brightness.dark
                                ? WareSphereColors.darkElevatedCard
                                : WareSphereColors.subtleFillLight,
                            color: barColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        occupancy.counterLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: barColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Column(
              children: [
                const Divider(height: 1),
                if (widget.items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'No items in this zone',
                      style: theme.textTheme.bodySmall,
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: widget.items.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, indent: 16, endIndent: 16),
                    itemBuilder: (ctx, i) {
                      final p = widget.items[i];
                      return ListTile(
                        leading: Icon(
                          Icons.inventory_2_rounded,
                          color: p.isLowStock
                              ? WareSphereColors.error
                              : WareSphereColors.success,
                          size: 20,
                        ),
                        title: Text(
                          p.name,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          'SKU: ${p.sku} • Qty: ${p.quantity}',
                          style: theme.textTheme.bodySmall,
                        ),
                        trailing: p.isLowStock
                            ? WmsStatusPill.error(label: 'LOW')
                            : null,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                      );
                    },
                  ),
              ],
            ),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 220),
          ),
        ],
      ),
    );
  }
}
