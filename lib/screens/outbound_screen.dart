import 'package:flutter/material.dart';
import 'package:waresphere/models/outbound_order.dart';
import 'package:waresphere/services/data_service.dart';

class OutboundScreen extends StatefulWidget {
  const OutboundScreen({super.key});

  @override
  State<OutboundScreen> createState() => _OutboundScreenState();
}

class _OutboundScreenState extends State<OutboundScreen> {
  List<OutboundOrder> _orders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final orders = await DataService.instance.getOutboundOrders();
      setState(() {
        _orders = orders;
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
        title: const Text('Outbound Management'),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.add),
            tooltip: 'Create Outbound Order',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _orders.isEmpty
              ? const Center(child: Text('No outbound orders'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _orders.length,
                  itemBuilder: (context, index) {
                    final order = _orders[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        title: Text(order.customerName),
                        subtitle: Text('${order.totalItems} items â€¢ \$${order.totalValue.toStringAsFixed(2)}'),
                        trailing: Chip(
                          label: Text(order.status.name.toUpperCase()),
                          backgroundColor: _getStatusColor(order.status).withOpacity( 0.2),
                          labelStyle: TextStyle(color: _getStatusColor(order.status)),
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  Color _getStatusColor(OutboundStatus status) {
    switch (status) {
      case OutboundStatus.pending:
        return Colors.orange;
      case OutboundStatus.picking:
        return Colors.blue;
      case OutboundStatus.packed:
        return Colors.purple;
      case OutboundStatus.dispatched:
        return Colors.indigo;
      case OutboundStatus.delivered:
        return Colors.green;
    }
  }
}