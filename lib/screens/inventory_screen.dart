import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waresphere/providers/inventory_provider.dart';
import 'package:waresphere/providers/auth_provider.dart';
import 'package:waresphere/providers/zone_provider.dart';
import 'package:waresphere/models/product.dart';
import 'package:waresphere/models/zone.dart';
import 'package:waresphere/theme.dart';
import 'package:intl/intl.dart';


/// Full inventory management screen with quantity adjustment, edit, delete, and timestamps.
class InventoryScreen extends StatefulWidget {
  final bool openCreateOnLaunch;
  final bool initialLowStockOnly;

  const InventoryScreen({
    super.key,
    this.openCreateOnLaunch = false,
    this.initialLowStockOnly = false,
  });
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _searchCtrl = TextEditingController();
  late bool _showLowStockOnly;
  String _selectedCategory = 'All';

  @override
  void initState() {
    super.initState();
    _showLowStockOnly = widget.initialLowStockOnly;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<InventoryProvider>().loadProducts();
      context.read<ZoneProvider>().loadZones();
      if (widget.openCreateOnLaunch) {
        _showProductSheet(
          context,
          context.read<InventoryProvider>(),
          context.read<ZoneProvider>(),
          context.read<AuthProvider>(),
        );
      }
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
            color: theme.scaffoldBackgroundColor,
            child: Column(children: [
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Search by name or SKU...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(icon: const Icon(Icons.clear_rounded), onPressed: () { _searchCtrl.clear(); setState(() {}); })
                      : null,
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
                    label: const Text('Low Stock'),
                    selected: _showLowStockOnly,
                    selectedColor: WareSphereColors.errorSoft,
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
                            onIncrease: () => _adjustQty(context, invProv, p.id, 1, auth),
                            onDecrease: () => _adjustQty(context, invProv, p.id, -1, auth),
                            onDelete: () => _confirmDelete(context, p, invProv, auth),
                          );
                        },
                      ),
          ),
        ]),
      ),
    );
  }

  Future<void> _adjustQty(BuildContext context, InventoryProvider prov, String productId, int delta, AuthProvider auth) async {
    try {
      await prov.adjustQuantity(
        productId,
        delta,
        actorId: auth.currentUser?.id,
        actorName: auth.currentUser?.name,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Stock update failed: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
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
    if (ok == true && mounted) {
      try {
        await prov.deleteProduct(p.id, actorId: auth.currentUser?.id, actorName: auth.currentUser?.name);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e'), backgroundColor: Theme.of(context).colorScheme.error),
        );
      }
    }
  }

  Future<void> _showProductSheet(
    BuildContext context,
    InventoryProvider invProv,
    ZoneProvider zoneProv,
    AuthProvider auth, {
    Product? existing,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ProductSheet(
        invProv: invProv,
        zoneProv: zoneProv,
        auth: auth,
        existing: existing,
      ),
    );
  }
}

class _ProductSheet extends StatefulWidget {
  final InventoryProvider invProv;
  final ZoneProvider zoneProv;
  final AuthProvider auth;
  final Product? existing;

  const _ProductSheet({
    required this.invProv,
    required this.zoneProv,
    required this.auth,
    this.existing,
  });

  @override
  State<_ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends State<_ProductSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _batchCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _minCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _catCtrl;

  String? _zoneId;
  DateTime? _expiry;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _skuCtrl = TextEditingController(text: existing?.sku ?? '');
    _batchCtrl = TextEditingController(text: existing?.batchNumber ?? '');
    _qtyCtrl = TextEditingController(text: existing?.quantity.toString() ?? '');
    _minCtrl = TextEditingController(text: existing?.minStockLevel.toString() ?? '');
    _priceCtrl = TextEditingController(text: existing?.unitPrice.toStringAsFixed(2) ?? '');
    _catCtrl = TextEditingController(text: existing?.category ?? '');

    final zones = widget.zoneProv.zones;
    if (existing != null &&
        existing.zoneId.isNotEmpty &&
        zones.any((z) => z.id == existing.zoneId)) {
      _zoneId = existing.zoneId;
    } else if (zones.isNotEmpty) {
      _zoneId = zones.first.id;
    }
    _expiry = existing?.expiryDate;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _batchCtrl.dispose();
    _qtyCtrl.dispose();
    _minCtrl.dispose();
    _priceCtrl.dispose();
    _catCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickExpiryDate() async {
    final now = DateTime.now();
    final initial = _expiry != null && _expiry!.isAfter(now)
        ? _expiry!
        : now.add(const Duration(days: 180));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now,
      lastDate: now.add(const Duration(days: 3650)),
    );
    if (!mounted || picked == null) return;
    setState(() => _expiry = picked);
  }

  Future<void> _submit() async {
    if (_isSaving) return;

    final name = _nameCtrl.text.trim();
    final sku = _skuCtrl.text.trim();
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? -1;
    final min = int.tryParse(_minCtrl.text.trim()) ?? -1;
    final price = double.tryParse(_priceCtrl.text.trim()) ?? -1;
    final cat = _catCtrl.text.trim();

    if ([name, sku, cat].any((s) => s.isEmpty) || qty < 0 || min < 0 || price < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields correctly.')),
      );
      return;
    }

    setState(() => _isSaving = true);

    final existing = widget.existing;
    final now = DateTime.now();
    final product = Product(
      id: existing?.id ?? 'prod_${now.millisecondsSinceEpoch}',
      name: name,
      sku: sku,
      batchNumber: _batchCtrl.text.trim().isEmpty ? 'BATCH-01' : _batchCtrl.text.trim(),
      quantity: qty,
      minStockLevel: min,
      unitPrice: price,
      category: cat,
      zoneId: _zoneId ?? '',
      supplierId: existing?.supplierId ?? 'sup1',
      createdAt: existing?.createdAt ?? now,
      expiryDate: _expiry,
      updatedAt: now,
    );

    try {
      final actorId = widget.auth.currentUser?.id;
      final actorName = widget.auth.currentUser?.name;
      if (existing == null) {
        await widget.invProv.addProduct(product, actorId: actorId, actorName: actorName);
      } else {
        await widget.invProv.updateProduct(product, actorId: actorId, actorName: actorName);
      }
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save product: $e')),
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

    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        top: 24,
        left: 20,
        right: 20,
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
            Text(
              existing == null ? 'Add Product' : 'Edit Product',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _field(_nameCtrl, 'Product Name *', Icons.inventory_2_outlined),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _field(_skuCtrl, 'SKU *', Icons.qr_code_rounded)),
                const SizedBox(width: 10),
                Expanded(child: _field(_batchCtrl, 'Batch', Icons.tag_rounded)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _field(_qtyCtrl, 'Quantity *', Icons.numbers_rounded, type: TextInputType.number),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _field(_minCtrl, 'Min Stock *', Icons.warning_amber_outlined, type: TextInputType.number),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _field(_priceCtrl, 'Unit Price *', Icons.currency_rupee_rounded, type: TextInputType.number),
                ),
                const SizedBox(width: 10),
                Expanded(child: _field(_catCtrl, 'Category *', Icons.category_outlined)),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _zoneId,
              decoration: InputDecoration(
                labelText: 'Zone',
                prefixIcon: const Icon(Icons.grid_view_outlined),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
              ),
              items: widget.zoneProv.zones
                  .map((z) => DropdownMenuItem(value: z.id, child: Text(z.name, overflow: TextOverflow.ellipsis)))
                  .toList(),
              onChanged: _isSaving ? null : (v) => setState(() => _zoneId = v),
            ),
            const SizedBox(height: 10),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_rounded),
              title: Text(
                _expiry == null ? 'Set Expiry Date (optional)' : 'Expiry: ${DateFormat('MMM dd, yyyy').format(_expiry!)}',
              ),
              trailing: _expiry != null && !_isSaving
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _expiry = null),
                    )
                  : null,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              tileColor: theme.colorScheme.surfaceVariant,
              onTap: _isSaving ? null : _pickExpiryDate,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isSaving ? null : _submit,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(
                        existing == null ? 'Add Product' : 'Save Changes',
                        style: const TextStyle(fontSize: 16),
                      ),
              ),
            ),
          ],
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
          contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        ),
      );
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
                  'Low Stock - only ${product.quantity} left (min: ${product.minStockLevel})',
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