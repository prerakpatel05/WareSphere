import 'package:flutter/material.dart';
import 'package:waresphere/models/inbound_order.dart';
import 'package:waresphere/services/data_service.dart';

class InboundScreen extends StatefulWidget {
  const InboundScreen({super.key});

  @override
  State<InboundScreen> createState() => _InboundScreenState();
}

class _InboundScreenState extends State<InboundScreen> {
  List<InboundOrder> _orders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final orders = await DataService.instance.getInboundOrders();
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
        title: const Text('Inbound Management'),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.add),
            tooltip: 'Add Inbound Order',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _orders.isEmpty
              ? const Center(child: Text('No inbound orders'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _orders.length,
                  itemBuilder: (context, index) {
                    final order = _orders[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        title: Text(order.supplierName),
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

  Color _getStatusColor(InboundStatus status) {
    switch (status) {
      case InboundStatus.pending:
        return Colors.orange;
      case InboundStatus.inTransit:
        return Colors.blue;
      case InboundStatus.received:
        return Colors.purple;
      case InboundStatus.processed:
        return Colors.green;
    }
  }
}