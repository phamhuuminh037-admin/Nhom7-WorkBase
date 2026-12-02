import 'package:flutter/material.dart';
import '../models/station.dart';
import '../services/api_service.dart';

class StationHistoryScreen extends StatefulWidget {
  const StationHistoryScreen({super.key});

  @override
  State<StationHistoryScreen> createState() => _StationHistoryScreenState();
}

class _StationHistoryScreenState extends State<StationHistoryScreen> {
  late Station _station;
  bool _initialized = false;
  late Future<List<dynamic>> _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _station = ModalRoute.of(context)!.settings.arguments as Station;
      _future = ApiService.getStationHistory(_station.stationId);
      _initialized = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.green,
        title: Text('LỊCH SỬ VẬN HÀNH TRẠM ${_station.id}'),
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Lỗi: ${snapshot.error}'));
          }
          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return const Center(child: Text('Chưa có lịch sử vận hành'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final isPower = item['type'] == 'power';
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Icon(
                    isPower ? Icons.bolt : Icons.build,
                    color: isPower ? Colors.amber : Colors.blue,
                  ),
                  title: Text(
                    item['title'] ?? '',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${item['content'] ?? ''}\n${item['date'] ?? ''}',
                  ),
                  isThreeLine: true,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
