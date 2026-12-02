import 'dart:async';

import 'package:flutter/material.dart';
import '../models/station.dart';
import '../models/device.dart';
import '../services/api_service.dart';

class StationDetailScreen extends StatefulWidget {
  const StationDetailScreen({super.key});

  @override
  State<StationDetailScreen> createState() => _StationDetailScreenState();
}

class _StationDetailScreenState extends State<StationDetailScreen> {
  late Future<List<Device>> _futureDevices;
  late Future<List<Map<String, dynamic>>> _futureBillingAlerts;
  late Future<List<Map<String, dynamic>>> _futureTasks;
  Station? _station;
  Timer? _refreshTimer;
  bool _refreshing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_station == null) {
      _station = ModalRoute.of(context)!.settings.arguments as Station;
      _futureDevices = ApiService.getDevicesByStation(_station!.stationId);
      _futureBillingAlerts = ApiService.getBillingAlerts(_station!.stationId);
      _futureTasks = ApiService.getBacklogTasks();
      _refreshTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => _refresh(),
      );
    }
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _futureDevices = ApiService.getDevicesByStation(_station!.stationId);
      _futureBillingAlerts = ApiService.getBillingAlerts(_station!.stationId);
      _futureTasks = ApiService.getBacklogTasks();
    });
  }

  Future<void> _refresh() async {
    if (_refreshing || !mounted || _station == null) return;
    _refreshing = true;
    try {
      final values = await Future.wait([
        ApiService.getDevicesByStation(_station!.stationId),
        ApiService.getBillingAlerts(_station!.stationId),
        ApiService.getBacklogTasks(),
      ]);
      if (!mounted) return;
      setState(() {
        _futureDevices = Future.value(values[0] as List<Device>);
        _futureBillingAlerts = Future.value(
          values[1] as List<Map<String, dynamic>>,
        );
        _futureTasks = Future.value(values[2] as List<Map<String, dynamic>>);
      });
    } catch (error) {
      debugPrint('Không thể tự làm mới chi tiết trạm: $error');
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _addDevice() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: _AddDeviceSheet(stationId: _station!.stationId),
      ),
    );
    if (created == true && mounted) _reload();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_station == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.green,
        title: Text('CHI TIẾT TRẠM ${_station!.id}'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addDevice,
        backgroundColor: const Color(0xFF146C54),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_chart),
        label: const Text('Thêm thiết bị'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tên trạm: ${_station!.name}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Địa chỉ: ${_station!.address}',
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 20),

            _buildMenuItem(
              context,
              icon: Icons.bolt,
              color: Colors.amber,
              label: 'Báo cáo số điện định kỳ',
              onTap: () async {
                await Navigator.pushNamed(
                  context,
                  '/electricity_report',
                  arguments: _station,
                );
                _reload();
              },
            ),
            _buildMenuItem(
              context,
              icon: Icons.build,
              color: Colors.blue,
              label: 'Bảo dưỡng / Báo cáo sự cố thiết bị',
              onTap: () async {
                await Navigator.pushNamed(
                  context,
                  '/device_maintenance',
                  arguments: _station,
                );
                _reload();
              },
            ),
            _buildMenuItem(
              context,
              icon: Icons.history,
              color: Colors.purple,
              label: 'Xem lịch sử vận hành của trạm',
              onTap: () {
                Navigator.pushNamed(
                  context,
                  '/station_history',
                  arguments: _station,
                );
              },
            ),

            const SizedBox(height: 24),
            const Text(
              'Nhiệm vụ tại trạm',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _futureTasks,
              builder: (context, snapshot) {
                final tasks = (snapshot.data ?? [])
                    .where((task) => task['stationId'] == _station!.stationId)
                    .where((task) => task['status'] != 'Hoàn thành')
                    .toList();
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const LinearProgressIndicator();
                }
                if (tasks.isEmpty) {
                  return const Text(
                    'Không có nhiệm vụ đang xử lý tại trạm.',
                    style: TextStyle(color: Colors.grey),
                  );
                }
                return Column(
                  children: tasks.map((task) {
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          task['taskSubtype'] == 'Chốt chỉ số điện'
                              ? Icons.bolt
                              : Icons.build_outlined,
                          color: const Color(0xFF146C54),
                        ),
                        title: Text(
                          task['reason']?.toString().isNotEmpty == true
                              ? task['reason'].toString()
                              : task['taskSubtype']?.toString() ??
                                    'Nhiệm vụ định kỳ',
                        ),
                        subtitle: Text(
                          '${task['taskSubtype'] ?? task['taskType']} · ${task['status']}'
                          '${task['reportNote'] == null ? '' : '\nTiến độ: ${task['reportNote']}'}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pushNamed(
                          context,
                          task['taskSubtype'] == 'Chốt chỉ số điện'
                              ? '/electricity_report'
                              : '/device_maintenance',
                          arguments: _station,
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 20),
            const Text(
              'Thông báo',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            FutureBuilder<List<Map<String, dynamic>>>(
              future: _futureBillingAlerts,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                final alerts = snapshot.data ?? [];
                if (alerts.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade100),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.event_note, color: Colors.blue.shade700),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Không có cảnh báo kỳ chốt điện nào cho trạm này.',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.amber.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.bolt, color: Colors.amber.shade900),
                          const SizedBox(width: 10),
                          Text(
                            '${alerts.length} cảnh báo kỳ chốt điện',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.amber.shade900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...alerts.map((a) {
                        final isRetake = a['type'] == 'retake_required';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: InkWell(
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/electricity_report',
                              arguments: {
                                'station': _station,
                                'deviceId': a['deviceId'],
                              },
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  a['type'] == 'meter_task'
                                      ? Icons.assignment_turned_in_outlined
                                      : isRetake
                                      ? Icons.camera_alt
                                      : Icons.event_busy,
                                  size: 16,
                                  color: Colors.amber.shade800,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${a['deviceName'] ?? ''}: ${a['message'] ?? ''}',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                                const Icon(Icons.chevron_right, size: 16),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),

            const Text(
              'Thiết bị tại trạm',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            FutureBuilder<List<Device>>(
              future: _futureDevices,
              builder: (context, snapshot) {
                final devices = snapshot.data ?? const <Device>[];
                if (!snapshot.hasData) {
                  return const LinearProgressIndicator();
                }
                if (devices.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Trạm chưa có thiết bị. Bấm “Thêm thiết bị” để tạo mới.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  );
                }
                return Column(
                  children: devices
                      .map(
                        (device) => Card(
                          child: ListTile(
                            dense: true,
                            leading: Icon(
                              device.categoryName == 'Đồng hồ điện'
                                  ? Icons.electric_meter_outlined
                                  : Icons.precision_manufacturing_outlined,
                              color: const Color(0xFF146C54),
                            ),
                            title: Text(
                              device.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              [
                                if (device.categoryName.isNotEmpty)
                                  device.categoryName,
                                if (device.serialNumber.isNotEmpty)
                                  'S/N: ${device.serialNumber}',
                                if (device.carrierName.isNotEmpty)
                                  device.carrierName,
                                if (device.carrierStationCode.isNotEmpty)
                                  'Mã nhà mạng: ${device.carrierStationCode}',
                              ].join(' · '),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
            const SizedBox(height: 16),
            FutureBuilder<List<Device>>(
              future: _futureDevices,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  // 🟢 Bắt riêng lỗi FormatException (do server trả về HTML <!DOCTYPE...)
                  final isFormatError =
                      snapshot.error is FormatException ||
                      snapshot.error.toString().contains('FormatException') ||
                      snapshot.error.toString().contains('Unexpected token');

                  final displayError = isFormatError
                      ? 'Không thể tải trạng thái thiết bị (Dữ liệu chưa sẵn sàng)'
                      : 'Lỗi tải trạng thái thiết bị: ${snapshot.error}';

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Text(
                      displayError,
                      style: TextStyle(
                        color: Colors.orange.shade800,
                        fontSize: 13,
                      ),
                    ),
                  );
                }

                final devices = snapshot.data ?? [];
                final pendingDevices = devices
                    .where((d) => d.hasPendingTask)
                    .toList();

                if (pendingDevices.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade100),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green.shade700),
                        const SizedBox(width: 10),
                        const Text(
                          'Tất cả thiết bị đang hoạt động tốt',
                          style: TextStyle(fontSize: 13),
                        ),
                      ],
                    ),
                  );
                }

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade100),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.red.shade700,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${pendingDevices.length} thiết bị đang chờ xử lý: ${pendingDevices.map((d) => d.name).join(", ")}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, color: color, size: 28),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _AddDeviceSheet extends StatefulWidget {
  const _AddDeviceSheet({required this.stationId});

  final int stationId;

  @override
  State<_AddDeviceSheet> createState() => _AddDeviceSheetState();
}

class _AddDeviceSheetState extends State<_AddDeviceSheet> {
  final _name = TextEditingController();
  final _serial = TextEditingController();
  final _maxIndex = TextEditingController();
  final _carrierStationCode = TextEditingController();
  List<Map<String, dynamic>> _categories = const [];
  List<Map<String, dynamic>> _carriers = const [];
  List<Map<String, dynamic>> _equipment = const [];
  int? _categoryId;
  int? _carrierId;
  int? _sourceEquipmentId;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  bool get _isMeter =>
      _categories
          .where((item) => item['categoryId'] == _categoryId)
          .firstOrNull?['categoryName'] ==
      'Đồng hồ điện';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final values = await Future.wait([
        ApiService.getDeviceCategories(),
        ApiService.getCarriers(),
        ApiService.getCompanyEquipment(),
      ]);
      if (!mounted) return;
      setState(() {
        _categories = values[0];
        _carriers = values[1];
        _equipment = values[2];
        _categoryId =
            _categories
                    .where((item) => item['categoryName'] == 'Đồng hồ điện')
                    .firstOrNull?['categoryId']
                as int? ??
            (_categories.isEmpty
                ? null
                : _categories.first['categoryId'] as int);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _categoryId == null) {
      setState(() => _error = 'Vui lòng nhập tên và chọn loại thiết bị.');
      return;
    }

    if (_isMeter &&
        (_carrierId == null || _carrierStationCode.text.trim().isEmpty)) {
      setState(
        () =>
            _error = 'Đồng hồ điện cần chọn nhà mạng/đối tác và nhập mã trạm.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ApiService.createDevice(
        stationId: widget.stationId,
        deviceName: _name.text.trim(),
        categoryId: _categoryId!,
        serialNumber: _serial.text.trim().isEmpty ? null : _serial.text.trim(),
        maxIndex: int.tryParse(_maxIndex.text.trim()),
        carrierId: _isMeter ? _carrierId : null,
        carrierStationCode: _isMeter ? _carrierStationCode.text.trim() : null,
        sourceEquipmentId: _sourceEquipmentId,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addCategory() async {
    final controller = TextEditingController();
    final categoryName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Thêm loại thiết bị'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Tên loại thiết bị',
            hintText: 'Ví dụ: Máy phát điện',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
    if (categoryName == null || categoryName.isEmpty) return;

    try {
      final created = await ApiService.createDeviceCategory(categoryName);
      if (!mounted) return;
      setState(() {
        _categories = [..._categories, created];
        _categoryId = created['categoryId'] as int;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _serial.dispose();
    _maxIndex.dispose();
    _carrierStationCode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: _loading
          ? const SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator()),
            )
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Thêm thiết bị cho trạm',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: _sourceEquipmentId,
                    decoration: const InputDecoration(
                      labelText: 'Lấy từ thư viện thiết bị công ty',
                      border: OutlineInputBorder(),
                    ),
                    items: _equipment
                        .map(
                          (item) => DropdownMenuItem<int>(
                            value: item['equipmentId'] as int,
                            child: Text(item['equipmentName'].toString()),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      final item = _equipment
                          .where((entry) => entry['equipmentId'] == value)
                          .firstOrNull;
                      setState(() {
                        _sourceEquipmentId = value;
                        if (item != null) {
                          _name.text = item['equipmentName']?.toString() ?? '';
                          _categoryId = item['categoryId'] as int?;
                          _serial.text =
                              item['equipmentCode']?.toString() ?? '';
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _categoryId,
                          decoration: const InputDecoration(
                            labelText: 'Loại thiết bị',
                            border: OutlineInputBorder(),
                          ),
                          items: _categories
                              .map(
                                (item) => DropdownMenuItem<int>(
                                  value: item['categoryId'] as int,
                                  child: Text(item['categoryName'].toString()),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _categoryId = value),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 56,
                        child: OutlinedButton(
                          onPressed: _addCategory,
                          child: const Icon(Icons.add),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _name,
                    decoration: const InputDecoration(
                      labelText: 'Tên thiết bị',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _serial,
                    decoration: const InputDecoration(
                      labelText: 'Số serial',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (_isMeter) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _maxIndex,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Chỉ số tối đa',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      initialValue: _carrierId,
                      decoration: const InputDecoration(
                        labelText: 'Nhà mạng / đối tác',
                        border: OutlineInputBorder(),
                      ),
                      items: _carriers
                          .map(
                            (item) => DropdownMenuItem<int>(
                              value: item['carrierId'] as int,
                              child: Text(item['carrierName'].toString()),
                            ),
                          )
                          .toList(),
                      onChanged: (value) => setState(() => _carrierId = value),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _carrierStationCode,
                      decoration: const InputDecoration(
                        labelText: 'Mã trạm theo nhà mạng / đối tác',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  ],
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Đang lưu...' : 'Lưu thiết bị'),
                  ),
                ],
              ),
            ),
    );
  }
}
