import 'dart:async';

import 'package:flutter/material.dart';
import '../models/station.dart';
import '../services/api_service.dart';

class StationListScreen extends StatefulWidget {
  const StationListScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<StationListScreen> createState() => _StationListScreenState();
}

class _StationListScreenState extends State<StationListScreen> {
  int _selectedBottomNavIndex = 0;
  String _selectedFilterTab = 'ALL';
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late Future<List<Station>> _futureStations;
  List<Station> _allStations = [];
  Timer? _refreshTimer;
  bool _refreshing = false;
  Map<String, dynamic> _workspace = {};

  @override
  void initState() {
    super.initState();
    _loadData();
    _loadWorkspace();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _refreshData(),
    );
  }

  void _loadData() {
    setState(() {
      _futureStations = ApiService.getStations();
    });
  }

  Future<void> _loadWorkspace() async {
    try {
      final configuration = await ApiService.getWorkspaceConfiguration();
      if (mounted) setState(() => _workspace = configuration);
    } catch (error) {
      debugPrint('Không thể tải cấu hình WorkBase: $error');
    }
  }

  Future<void> _refreshData() async {
    if (_refreshing || !mounted) return;
    _refreshing = true;
    try {
      final stations = await ApiService.getStations();
      if (!mounted) return;
      setState(() {
        _futureStations = Future.value(stations);
      });
    } catch (error) {
      debugPrint('Không thể tự làm mới danh sách trạm: $error');
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _editStation([Station? station]) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: _StationEditor(
          station: station,
          locationLabel: _workspace['locationLabel']?.toString() ?? 'Địa điểm',
        ),
      ),
    );
    if (changed == true) _loadData();
  }

  Future<void> _deleteStation(Station station) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Xóa ${_workspace['locationLabel'] ?? 'địa điểm'}?'),
        content: Text(
          'Xóa ${_workspace['locationLabel'] ?? 'địa điểm'} "${station.name}" sẽ đồng thời xóa tài sản, nhiệm vụ, báo cáo và dữ liệu vận hành liên quan. Bạn không thể hoàn tác.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ApiService.deleteStation(station.stationId);
      if (mounted) _loadData();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString()),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<Station> _filterStations(List<Station> stations) {
    return stations.where((station) {
      bool matchesTab = true;
      if (_selectedFilterTab == 'PENDING') {
        matchesTab = station.status == 'PENDING';
      } else if (_selectedFilterTab == 'COMPLETED') {
        matchesTab = station.status == 'COMPLETED';
      }

      final query = _searchController.text.toLowerCase().trim();
      bool matchesSearch =
          station.name.toLowerCase().contains(query) ||
          station.id.toLowerCase().contains(query) ||
          station.address.toLowerCase().contains(query);

      return matchesTab && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: Colors.green,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Container(
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: TextField(
            controller: _searchController,
            onChanged: (val) => setState(() {}),
            decoration: InputDecoration(
              hintText:
                  'Tìm kiếm mã, tên ${_workspace['locationLabel']?.toString().toLowerCase() ?? 'địa điểm'}...',
              hintStyle: const TextStyle(fontSize: 13, color: Colors.grey),
              prefixIcon: const Icon(
                Icons.search,
                size: 20,
                color: Colors.grey,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Thêm ${_workspace['locationLabel'] ?? 'địa điểm'}',
            icon: const Icon(
              Icons.add_location_alt_outlined,
              color: Colors.white,
            ),
            onPressed: () => _editStation(),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadData,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            child: Row(
              children: [
                _buildFilterChip('Tất cả', 'ALL'),
                const SizedBox(width: 8),
                _buildFilterChip('Cần xử lý', 'PENDING'),
                const SizedBox(width: 8),
                _buildFilterChip('Hoàn thành', 'COMPLETED'),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: FutureBuilder<List<Station>>(
              future: _futureStations,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                } else if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.red,
                          size: 48,
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            'Lỗi: ${snapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadData,
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  );
                } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Center(
                    child: Text(
                      'Chưa có dữ liệu ${_workspace['locationLabel']?.toString().toLowerCase() ?? 'địa điểm'}',
                    ),
                  );
                }

                _allStations = snapshot.data!;
                final displayStations = _filterStations(_allStations);

                if (displayStations.isEmpty) {
                  return Center(
                    child: Text(
                      'Không tìm thấy ${_workspace['locationLabel']?.toString().toLowerCase() ?? 'địa điểm'} phù hợp',
                    ),
                  );
                }

                return Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: true,
                  thickness: 6.0,
                  radius: const Radius.circular(10),
                  child: ListView.builder(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(12),
                    itemCount: displayStations.length,
                    itemBuilder: (context, index) =>
                        _buildStationCard(displayStations[index]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: widget.embedded
          ? null
          : BottomNavigationBar(
              currentIndex: _selectedBottomNavIndex,
              selectedItemColor: Colors.green,
              unselectedItemColor: Colors.grey,
              onTap: (index) async {
                if (index == 1) {
                  // Chuyển sang màn hình Thông tin cá nhân
                  await Navigator.pushNamed(context, '/profile');
                  // Reset lại tab highlight về Trang chủ khi bấm nút back quay về
                  if (mounted) {
                    setState(() => _selectedBottomNavIndex = 0);
                  }
                } else {
                  setState(() {
                    _selectedBottomNavIndex = index;
                  });
                }
              },
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.home_outlined),
                  activeIcon: Icon(Icons.home),
                  label: 'Trang chủ',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline),
                  activeIcon: Icon(Icons.person),
                  label: 'Cá nhân',
                ),
              ],
            ),
    );
  }

  Widget _buildFilterChip(String label, String tabKey) {
    final isSelected = _selectedFilterTab == tabKey;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedFilterTab = tabKey),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? Colors.green : Colors.grey.shade200,
            borderRadius: BorderRadius.circular(6),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isSelected ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStationCard(Station station) {
    final bool isCompleted = station.status == 'COMPLETED';
    // Sự cố thiết bị (hasWarning) ưu tiên hiển thị hơn cảnh báo chốt điện (hasBillingAlert)
    // khi cả 2 cùng xảy ra — vì sự cố thiết bị thường cấp bách hơn.
    final bool showBillingAccent =
        !station.hasWarning && station.hasBillingAlert;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: station.hasWarning
              ? Colors.red.shade300
              : (showBillingAccent
                    ? Colors.amber.shade400
                    : Colors.grey.shade300),
          width: 1,
        ),
      ),
      elevation: 2,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: station.hasWarning
                ? Colors.red.shade50
                : (showBillingAccent
                      ? Colors.amber.shade50
                      : (isCompleted
                            ? Colors.green.shade50
                            : Colors.orange.shade50)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            station.hasWarning
                ? Icons.warning_amber_rounded
                : (showBillingAccent
                      ? Icons.bolt
                      : (isCompleted
                            ? Icons.check_circle_outline
                            : Icons.build_circle_outlined)),
            color: station.hasWarning
                ? Colors.red
                : (showBillingAccent
                      ? Colors.amber.shade800
                      : (isCompleted ? Colors.green : Colors.orange)),
            size: 28,
          ),
        ),
        title: Row(
          children: [
            Text(
              station.id,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isCompleted
                    ? Colors.green.shade100
                    : Colors.orange.shade100,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                isCompleted ? 'Hoàn thành' : 'Cần xử lý',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isCompleted
                      ? Colors.green.shade900
                      : Colors.orange.shade900,
                ),
              ),
            ),
            if (station.hasBillingAlert) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bolt, size: 12, color: Colors.amber.shade900),
                    const SizedBox(width: 2),
                    Text(
                      'Cần chốt điện',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                station.name,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 14,
                    color: Colors.grey,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      station.address,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Sửa trạm',
              onPressed: () => _editStation(station),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Xóa trạm',
              onPressed: () => _deleteStation(station),
              icon: const Icon(Icons.delete_outline, color: Colors.red),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
        onTap: () async {
          await Navigator.pushNamed(
            context,
            '/station_detail',
            arguments: station,
          );
          if (!mounted) return;
          _loadData();
        },
      ),
    );
  }
}

class _StationEditor extends StatefulWidget {
  const _StationEditor({this.station, this.locationLabel = 'Địa điểm'});

  final Station? station;
  final String locationLabel;

  @override
  State<_StationEditor> createState() => _StationEditorState();
}

class _StationEditorState extends State<_StationEditor> {
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _wardCode = TextEditingController();
  final _wardName = TextEditingController();
  final _address = TextEditingController();
  final _gps = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final station = widget.station;
    if (station != null) {
      _code.text = station.id;
      _name.text = station.name;
      _wardCode.text = station.wardCode;
      _wardName.text = station.wardName;
      _address.text = station.address;
      _gps.text = station.latitude == 0 && station.longitude == 0
          ? ''
          : '${station.latitude},${station.longitude}';
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(
        () =>
            _error = 'Vui lòng nhập tên ${widget.locationLabel.toLowerCase()}.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ApiService.saveStation(
        stationId: widget.station?.stationId,
        stationCode: _code.text.trim(),
        stationName: _name.text.trim(),
        wardCode: _wardCode.text.trim(),
        wardName: _wardName.text.trim(),
        address: _address.text.trim(),
        gpsCoordinates: _gps.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _wardCode.dispose();
    _wardName.dispose();
    _address.dispose();
    _gps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.station == null
                        ? 'Thêm ${widget.locationLabel.toLowerCase()}'
                        : 'Sửa thông tin ${widget.locationLabel.toLowerCase()}',
                    style: const TextStyle(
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
            const SizedBox(height: 12),
            TextField(
              controller: _code,
              decoration: InputDecoration(
                labelText: 'Mã ${widget.locationLabel.toLowerCase()}',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _name,
              decoration: InputDecoration(
                labelText: 'Tên ${widget.locationLabel.toLowerCase()}',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _wardCode,
                    decoration: const InputDecoration(
                      labelText: 'Mã phường/xã',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _wardName,
                    decoration: const InputDecoration(
                      labelText: 'Tên phường/xã',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _address,
              decoration: const InputDecoration(
                labelText: 'Địa chỉ',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _gps,
              decoration: const InputDecoration(
                labelText: 'Tọa độ GPS',
                hintText: '10.762622,106.660172',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(
                _saving
                    ? 'Đang lưu...'
                    : 'Lưu ${widget.locationLabel.toLowerCase()}',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
