import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/zone.dart';
import 'package:intl/intl.dart';


/// Full inventory management screen with quantity adjustment, edit, delete, and timestamps.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _searchCtrl = TextEditingController();
  bool _showLowStockOnly = false;
  String _selectedCategory = 'All';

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
    final auth = context.read<AuthProvider>();

    // apply local filters on top of provider filters
    var displayed = invProv.allProducts.where((p) {
      final q = _searchCtrl.text.toLowerCase();
      final matchSearch = q.isEmpty || p.name.toLowerCase().contains(q) || p.sku.toLowerCase().contains(q);
      final matchCat = _selectedCategory == 'All' || p.category == _selectedCategory;
      final matchLow = !_showLowStockOnly || p.isLowStock;
      return matchSearch && matchCat && matchLow;
    }).toList()
      ..sort((a, b) {
        if (a.isLowStock && !b.isLowStock) return -1;
        if (!a.isLowStock && b.isLowStock) return 1;
        return a.name.compareTo(b.name);
      });

    final categories = ['All', ...invProv.categories];

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Inventory Management'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: invProv.loadProducts),
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Add Product',
            onPressed: () => _showProductSheet(context, invProv, zoneProv, auth),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          // ── Search & Filter ──────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            color: theme.colorScheme.surface,
            child: Column(children: [
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Search by name or SKU...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(icon: const Icon(Icons.clear_rounded), onPressed: () { _searchCtrl.clear(); setState(() {}); })
                      : null,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceVariant,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  // Category chips
                  ...categories.map((cat) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(cat),
                      selected: _selectedCategory == cat,
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    ),
                  )),
                  FilterChip(
                    label: const Text('⚠️ Low Stock'),
                    selected: _showLowStockOnly,
                    selectedColor: theme.colorScheme.errorContainer,
                    onSelected: (v) => setState(() => _showLowStockOnly = v),
                  ),
                ]),
              ),
            ]),
          ),

          // Result count
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Row(children: [
              Text('${displayed.length} item${displayed.length == 1 ? '' : 's'}',
                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withAlpha(140))),
              const Spacer(),
              if (invProv.lowStockCount > 0)
                Text('${invProv.lowStockCount} low stock', style: TextStyle(fontSize: 12, color: theme.colorScheme.error, fontWeight: FontWeight.w600)),
            ]),
          ),

          // ── Product List ─────────────────────────────────────────────────
          Expanded(
            child: invProv.isLoading
                ? const Center(child: CircularProgressIndicator())
                : displayed.isEmpty
                    ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.inventory_2_outlined, size: 56, color: theme.colorScheme.onSurface.withAlpha(60)),
                        const SizedBox(height: 12),
                        Text('No products found', style: theme.textTheme.titleMedium),
                      ]))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: displayed.length,
                        itemBuilder: (ctx, i) {
                          final p = displayed[i];
                          final zone = zoneProv.findById(p.zoneId);
                          return _ProductCard(
                            product: p,
                            zone: zone,
                            onTap: () => _showProductSheet(context, invProv, zoneProv, auth, existing: p),
                            onIncrease: () => invProv.adjustQuantity(p.id, 1, actorId: auth.currentUser?.id, actorName: auth.currentUser?.name),
                            onDecrease: () => invProv.adjustQuantity(p.id, -1, actorId: auth.currentUser?.id, actorName: auth.currentUser?.name),
                            onDelete: () => _confirmDelete(context, p, invProv, auth),
                          );
                        },
                      ),
          ),
        ]),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext ctx, Product p, InventoryProvider prov, AuthProvider auth) async {
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (c) => AlertDialog(
        title: const Text('Delete Product'),
        content: Text('Delete "${p.name}"? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), style: FilledButton.styleFrom(backgroundColor: Colors.red), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true && mounted) await prov.deleteProduct(p.id, actorId: auth.currentUser?.id, actorName: auth.currentUser?.name);
  }

  Future<void> _showProductSheet(BuildContext context, InventoryProvider invProv, ZoneProvider zoneProv, AuthProvider auth, {Product? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final skuCtrl = TextEditingController(text: existing?.sku ?? '');
    final batchCtrl = TextEditingController(text: existing?.batchNumber ?? '');
    final qtyCtrl = TextEditingController(text: existing?.quantity.toString() ?? '');
    final minCtrl = TextEditingController(text: existing?.minStockLevel.toString() ?? '');
    final priceCtrl = TextEditingController(text: existing?.unitPrice.toStringAsFixed(2) ?? '');
    final catCtrl = TextEditingController(text: existing?.category ?? '');
    String? zoneId = existing?.zoneId.isNotEmpty == true ? existing?.zoneId : (zoneProv.zones.isNotEmpty ? zoneProv.zones.first.id : null);
    DateTime? expiry = existing?.expiryDate;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setModal) {
        final theme = Theme.of(ctx);
        return Container(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 24, top: 24, left: 20, right: 20),
          decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.withAlpha(80), borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            Text(existing == null ? 'Add Product' : 'Edit Product', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _field(nameCtrl, 'Product Name *', Icons.inventory_2_outlined),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _field(skuCtrl, 'SKU *', Icons.qr_code_rounded)),
              const SizedBox(width: 10),
              Expanded(child: _field(batchCtrl, 'Batch', Icons.tag_rounded)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _field(qtyCtrl, 'Quantity *', Icons.numbers_rounded, type: TextInputType.number)),
              const SizedBox(width: 10),
              Expanded(child: _field(minCtrl, 'Min Stock *', Icons.warning_amber_outlined, type: TextInputType.number)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _field(priceCtrl, 'Unit Price *', Icons.currency_rupee_rounded, type: TextInputType.number)),
              const SizedBox(width: 10),
              Expanded(child: _field(catCtrl, 'Category *', Icons.category_outlined)),
            ]),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: zoneId,
              decoration: InputDecoration(labelText: 'Zone', prefixIcon: const Icon(Icons.grid_view_outlined), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true),
              items: zoneProv.zones.map((z) => DropdownMenuItem(value: z.id, child: Text(z.name, overflow: TextOverflow.ellipsis))).toList(),
              onChanged: (v) => setModal(() => zoneId = v),
            ),
            const SizedBox(height: 10),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_rounded),
              title: Text(expiry == null ? 'Set Expiry Date (optional)' : 'Expiry: ${DateFormat('MMM dd, yyyy').format(expiry!)}'),
              trailing: expiry != null ? IconButton(icon: const Icon(Icons.clear), onPressed: () => setModal(() => expiry = null)) : null,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              tileColor: theme.colorScheme.surfaceVariant,
              onTap: () async {
                final d = await showDatePicker(context: ctx, initialDate: expiry ?? DateTime.now().add(const Duration(days: 180)), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 3650)));
                if (d != null) setModal(() => expiry = d);
              },
            ),
            const SizedBox(height: 20),
            SizedBox(width: double.infinity, child: FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final sku = skuCtrl.text.trim();
                final qty = int.tryParse(qtyCtrl.text.trim()) ?? -1;
                final min = int.tryParse(minCtrl.text.trim()) ?? -1;
                final price = double.tryParse(priceCtrl.text.trim()) ?? -1;
                final cat = catCtrl.text.trim();
                if ([name, sku, cat].any((s) => s.isEmpty) || qty < 0 || min < 0 || price < 0) {
                  ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Please fill all required fields correctly.')));
                  return;
                }
                final now = DateTime.now();
                final product = Product(
                  id: existing?.id ?? 'prod_${now.millisecondsSinceEpoch}',
                  name: name, sku: sku, batchNumber: batchCtrl.text.trim().isEmpty ? 'BATCH-01' : batchCtrl.text.trim(),
                  quantity: qty, minStockLevel: min, unitPrice: price, category: cat,
                  zoneId: zoneId ?? '', supplierId: existing?.supplierId ?? 'sup1',
                  createdAt: existing?.createdAt ?? now, expiryDate: expiry, updatedAt: now,
                );
                if (existing == null) {
                  await invProv.addProduct(product, actorId: auth.currentUser?.id, actorName: auth.currentUser?.name);
                } else {
                  await invProv.updateProduct(product, actorId: auth.currentUser?.id, actorName: auth.currentUser?.name);
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: Text(existing == null ? 'Add Product' : 'Save Changes', style: const TextStyle(fontSize: 16)),
            )),
          ])),
        );
      }),
    );
    for (final c in [nameCtrl, skuCtrl, batchCtrl, qtyCtrl, minCtrl, priceCtrl, catCtrl]) { c.dispose(); }
  }

  Widget _field(TextEditingController ctrl, String label, IconData icon, {TextInputType? type}) =>
      TextField(controller: ctrl, keyboardType: type,
          decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12)));
}

// ─────────────────────────────────────────────────────────────────────────────
// Product Card with inline quantity adjustment
// ─────────────────────────────────────────────────────────────────────────────

class _ProductCard extends StatelessWidget {
  final Product product;
  final Zone? zone;
  final VoidCallback onTap;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onDelete;

  const _ProductCard({required this.product, this.zone, required this.onTap, required this.onIncrease, required this.onDecrease, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Header
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(product.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15), overflow: TextOverflow.ellipsis, maxLines: 2),
                const SizedBox(height: 2),
                Text('SKU: ${product.sku}', style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withAlpha(150)), overflow: TextOverflow.ellipsis),
              ])),
              const SizedBox(width: 8),
              // FIX: Flexible prevents unbounded width on the right-side Column
              Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                Text('\$${product.unitPrice.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.primary, fontSize: 15), overflow: TextOverflow.ellipsis),
                Text('Cat: ${product.category}', style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withAlpha(130)), overflow: TextOverflow.ellipsis),
              ])),
            ]),

            const SizedBox(height: 10),

            // Quantity adjuster + zone + last updated
            Row(children: [
              // Decrease
              _QtyButton(icon: Icons.remove_rounded, onTap: product.quantity > 0 ? onDecrease : null),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: product.isLowStock ? theme.colorScheme.errorContainer : theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('${product.quantity}',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15,
                        color: product.isLowStock ? theme.colorScheme.error : theme.colorScheme.onPrimaryContainer)),
              ),
              const SizedBox(width: 8),
              // Increase
              _QtyButton(icon: Icons.add_rounded, onTap: onIncrease),

              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                if (zone != null)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.location_on_rounded, size: 13, color: theme.colorScheme.secondary),
                    const SizedBox(width: 3),
                    Flexible(child: Text(zone!.name, style: TextStyle(fontSize: 12, color: theme.colorScheme.secondary), overflow: TextOverflow.ellipsis)),
                  ]),
                if (product.updatedAt != null)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.access_time_rounded, size: 12, color: theme.colorScheme.onSurface.withAlpha(110)),
                    const SizedBox(width: 3),
                    // FIX: Flexible prevents overflow when timestamp text is long
                    Flexible(child: Text('Updated ${DateFormat('h:mm a').format(product.updatedAt!)}',
                        style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withAlpha(110)),
                        overflow: TextOverflow.ellipsis)),
                  ]),
              ])),

              // Edit & delete
              IconButton(icon: Icon(Icons.edit_outlined, size: 18, color: theme.colorScheme.primary), onPressed: onTap, tooltip: 'Edit'),
              IconButton(icon: Icon(Icons.delete_outline_rounded, size: 18, color: theme.colorScheme.error), onPressed: onDelete, tooltip: 'Delete'),
            ]),

            if (product.isLowStock) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: theme.colorScheme.errorContainer, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  '⚠️ Low Stock — only ${product.quantity} left (min: ${product.minStockLevel})',
                  style: TextStyle(fontSize: 11, color: theme.colorScheme.error, fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _QtyButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: onTap == null ? theme.colorScheme.surfaceVariant : theme.colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(width: 32, height: 32, child: Icon(icon, size: 18, color: onTap == null ? theme.colorScheme.onSurface.withAlpha(80) : theme.colorScheme.primary)),
      ),
    );
  }
}