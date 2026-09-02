import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/models/product.dart';
import 'package:intl/intl.dart';

/// Worker-facing Item Locator — search any product by name/SKU and see its zone.
class WorkerItemLocatorScreen extends StatefulWidget {
  const WorkerItemLocatorScreen({super.key});
  @override
  State<WorkerItemLocatorScreen> createState() => _WorkerItemLocatorScreenState();
}

class _WorkerItemLocatorScreenState extends State<WorkerItemLocatorScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<InventoryProvider>().loadProducts();
      context.read<ZoneProvider>().loadZones();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final invProv = context.watch<InventoryProvider>();
    final zoneProv = context.watch<ZoneProvider>();

    final results = _query.isEmpty
        ? invProv.allProducts
        : invProv.allProducts.where((p) {
            final q = _query.toLowerCase();
            return p.name.toLowerCase().contains(q) || p.sku.toLowerCase().contains(q);
          }).toList();

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Find Item'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchCtrl,
                autofocus: false,
                decoration: InputDecoration(
                  hintText: 'Search by name or SKU...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(icon: const Icon(Icons.clear_rounded), onPressed: () { _searchCtrl.clear(); setState(() => _query = ''); })
                      : null,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceVariant,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),

            // Result count
            if (_query.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('${results.length} result${results.length == 1 ? '' : 's'}',
                      style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withAlpha(150))),
                ),
              ),

            Expanded(
              child: invProv.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : results.isEmpty
                      ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.search_off_rounded, size: 56, color: theme.colorScheme.onSurface.withAlpha(60)),
                          const SizedBox(height: 12),
                          Text(_query.isEmpty ? 'Start typing to search' : 'No items found for "$_query"',
                              style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onSurface.withAlpha(130))),
                        ]))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                          itemCount: results.length,
                          itemBuilder: (ctx, i) {
                            final p = results[i];
                            final zone = zoneProv.findById(p.zoneId);
                            return _ItemCard(product: p, zoneName: zone?.name ?? 'Unknown Zone', theme: theme);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  final Product product;
  final String zoneName;
  final ThemeData theme;
  const _ItemCard({required this.product, required this.zoneName, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: product.isLowStock ? theme.colorScheme.errorContainer : theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.inventory_2_rounded,
                color: product.isLowStock ? theme.colorScheme.error : theme.colorScheme.onPrimaryContainer,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(product.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15), overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text('SKU: ${product.sku}', style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withAlpha(150))),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  _tag(theme, Icons.location_on_rounded, zoneName, theme.colorScheme.secondary),
                  _tag(theme, Icons.inventory_rounded, 'Qty: ${product.quantity}',
                      product.isLowStock ? Colors.red : Colors.green),
                  _tag(theme, Icons.category_rounded, product.category, theme.colorScheme.onSurface.withAlpha(150)),
                  if (product.updatedAt != null)
                    _tag(theme, Icons.access_time_rounded,
                        'Updated ${DateFormat('h:mm a').format(product.updatedAt!)}',
                        theme.colorScheme.onSurface.withAlpha(120)),
                ]),
                if (product.isLowStock) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: theme.colorScheme.errorContainer, borderRadius: BorderRadius.circular(8)),
                    child: Text('⚠️ Low Stock', style: TextStyle(fontSize: 11, color: theme.colorScheme.error, fontWeight: FontWeight.w700)),
                  ),
                ],
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tag(ThemeData theme, IconData icon, String label, Color color) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 13, color: color),
    const SizedBox(width: 3),
    Flexible(child: Text(label, style: TextStyle(fontSize: 12, color: color), overflow: TextOverflow.ellipsis)),
  ]);
}
