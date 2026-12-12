import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/theme.dart';
import 'package:waresphere/widgets/empty_state.dart';
import 'package:waresphere/widgets/wms_ui.dart';

/// Worker-facing Item Locator — search any product by name/SKU and see its zone.
class WorkerItemLocatorScreen extends StatefulWidget {
  const WorkerItemLocatorScreen({super.key});
  @override
  State<WorkerItemLocatorScreen> createState() =>
      _WorkerItemLocatorScreenState();
}

class _WorkerItemLocatorScreenState extends State<WorkerItemLocatorScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _selectedCategory = 'All';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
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

    final categories = ['All', ...invProv.categories];
    final results = invProv.allProducts.where((p) {
      if (_selectedCategory != 'All' && p.category != _selectedCategory) {
        return false;
      }
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return p.name.toLowerCase().contains(q) ||
          p.sku.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Find Item'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: WmsSearchField(
                controller: _searchCtrl,
                hintText: 'Search by name or SKU...',
                hasQuery: _query.isNotEmpty,
                onChanged: (v) => setState(() => _query = v),
                onClear: () {
                  _searchCtrl.clear();
                  setState(() => _query = '');
                },
              ),
            ),
            if (categories.length > 1)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: categories.map((cat) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(cat),
                        selected: _selectedCategory == cat,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = cat),
                      ),
                    );
                  }).toList(),
                ),
              ),
            if (_query.isNotEmpty || _selectedCategory != 'All')
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${results.length} result${results.length == 1 ? '' : 's'}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
            Expanded(
              child: invProv.isLoading && invProv.allProducts.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(16),
                      children: const [
                        WmsSkeletonBox(height: 92, radius: 18),
                        SizedBox(height: 10),
                        WmsSkeletonBox(height: 92, radius: 18),
                      ],
                    )
                  : results.isEmpty
                      ? EmptyState(
                          icon: Icons.search_off_rounded,
                          title: _query.isEmpty
                              ? 'No items available'
                              : 'No items found for "$_query"',
                          subtitle: 'Try searching another SKU or category.',
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                          itemCount: results.length,
                          itemBuilder: (ctx, i) {
                            final p = results[i];
                            final zone = zoneProv.findById(p.zoneId);
                            return _ItemCard(
                              product: p,
                              zoneName: zone?.name ?? 'Unknown Zone',
                            );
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
  const _ItemCard({required this.product, required this.zoneName});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return WmsSurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      borderColor:
          product.isLowStock ? WareSphereColors.error.withAlpha(110) : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: product.isLowStock
                  ? WareSphereColors.error.withAlpha(24)
                  : WareSphereColors.softMustard,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.inventory_2_rounded,
              color: product.isLowStock
                  ? WareSphereColors.error
                  : WareSphereColors.charcoal,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text('SKU: ${product.sku}', style: theme.textTheme.bodySmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    WmsStatusPill.mustard(
                      label: zoneName,
                      icon: Icons.location_on_rounded,
                    ),
                    product.isLowStock
                        ? WmsStatusPill.error(
                            label: 'Qty: ${product.quantity}',
                            icon: Icons.inventory_rounded,
                          )
                        : WmsStatusPill.success(
                            label: 'Qty: ${product.quantity}',
                            icon: Icons.inventory_rounded,
                          ),
                    WmsStatusPill.neutral(
                      context: context,
                      label: product.category,
                      icon: Icons.category_rounded,
                    ),
                    if (product.updatedAt != null)
                      WmsStatusPill.neutral(
                        context: context,
                        label:
                            'Updated ${DateFormat('h:mm a').format(product.updatedAt!)}',
                        icon: Icons.access_time_rounded,
                      ),
                  ],
                ),
                if (product.isLowStock) ...[
                  const SizedBox(height: 8),
                  WmsStatusPill.error(
                    label: 'Low Stock Alert',
                    icon: Icons.warning_amber_rounded,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
