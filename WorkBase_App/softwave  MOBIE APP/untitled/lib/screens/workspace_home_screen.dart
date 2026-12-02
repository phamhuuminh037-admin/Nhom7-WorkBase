import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/station.dart';
import '../services/api_service.dart';
import '../services/session_service.dart';
import '../services/attachment_picker_stub.dart'
    if (dart.library.html) '../services/attachment_picker_web.dart';
import 'station_list_screen.dart';

class WorkspaceHomeScreen extends StatefulWidget {
  const WorkspaceHomeScreen({super.key});

  @override
  State<WorkspaceHomeScreen> createState() => _WorkspaceHomeScreenState();
}

class _WorkspaceHomeScreenState extends State<WorkspaceHomeScreen> {
  int _index = 0;
  List<Map<String, dynamic>> _tasks = [];
  List<Map<String, dynamic>> _employees = [];
  List<Map<String, dynamic>> _carriers = [];
  Map<String, dynamic> _workspace = {};
  final Set<int> _highlightedTaskIds = {};
  String _fullName = '';
  int _currentUserId = 0;
  bool _loading = true;
  String _filter = 'Tất cả';
  Timer? _refreshTimer;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _load();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _refreshSilently(),
    );
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait<dynamic>([
        ApiService.getBacklogTasks(),
        ApiService.getUsers(),
        ApiService.getCarriers(),
        ApiService.getWorkspaceConfiguration(),
        SessionService.getFullName(),
        SessionService.getUserId(),
      ]);
      if (!mounted) return;
      setState(() {
        _tasks = results[0] as List<Map<String, dynamic>>;
        _employees = results[1] as List<Map<String, dynamic>>;
        _carriers = results[2] as List<Map<String, dynamic>>;
        _workspace = results[3] as Map<String, dynamic>;
        _fullName = results[4] as String;
        _currentUserId = results[5] as int;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString()),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshSilently() async {
    if (_refreshing || !mounted) return;
    _refreshing = true;
    try {
      final results = await Future.wait<dynamic>([
        ApiService.getBacklogTasks(),
        ApiService.getUsers(),
        ApiService.getCarriers(),
        ApiService.getWorkspaceConfiguration(),
        SessionService.getFullName(),
        SessionService.getUserId(),
      ]);
      if (!mounted) return;
      setState(() {
        _tasks = results[0] as List<Map<String, dynamic>>;
        _employees = results[1] as List<Map<String, dynamic>>;
        _carriers = results[2] as List<Map<String, dynamic>>;
        _workspace = results[3] as Map<String, dynamic>;
        _fullName = results[4] as String;
        _currentUserId = results[5] as int;
      });
    } catch (error) {
      debugPrint('Không thể tự làm mới dashboard: $error');
    } finally {
      _refreshing = false;
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _openReport(Map<String, dynamic> task) async {
    setState(() => _highlightedTaskIds.remove(task['taskId'] as int));
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: _TaskReportSheet(
          task: task,
          employees: _employees,
          carriers: _carriers,
        ),
      ),
    );
    if (saved == true) await _load();
  }

  Future<void> _openTaskDetail(Map<String, dynamic> task) async {
    setState(() => _highlightedTaskIds.remove(task['taskId'] as int));
    if (task['taskType'] == 'Định kỳ' && task['stationId'] != null) {
      final stations = await ApiService.getStations();
      final station = stations
          .where((item) => item.stationId == task['stationId'])
          .firstOrNull;
      if (station != null && mounted) {
        await Navigator.pushNamed(
          context,
          '/station_detail',
          arguments: station,
        );
        await _load();
      }
      return;
    }
    await _openReport(task);
  }

  Future<void> _acceptTask(Map<String, dynamic> task) async {
    setState(() => _highlightedTaskIds.remove(task['taskId'] as int));
    await ApiService.acceptBacklogTask(task['taskId'] as int);
    await _load();
  }

  Future<void> _openEdit(Map<String, dynamic> task) async {
    final taskId = await showDialog<int>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: _NewTaskSheet(task: task),
      ),
    );
    if (taskId != null) {
      await _load();
      if (mounted) setState(() => _highlightedTaskIds.add(taskId));
    }
  }

  Future<void> _createTask() async {
    final createdTaskId = await showDialog<int>(
      context: context,
      builder: (context) => const Dialog(
        insetPadding: EdgeInsets.all(16),
        child: _NewTaskSheet(),
      ),
    );
    if (createdTaskId != null) {
      await _load();
      if (mounted) {
        setState(() {
          _index = 0;
          _filter = 'Tất cả';
          _highlightedTaskIds.add(createdTaskId);
        });
      }
    }
  }

  Future<void> _logout() async {
    await SessionService.clear();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F6),
      body: SafeArea(
        child: IndexedStack(
          index: _index == 2 ? 1 : 0,
          children: [
            _index == 1 ? _buildTasksPage() : _buildOverview(),
            const StationListScreen(embedded: true),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) {
          if (index == 3) {
            Navigator.pushNamed(context, '/partners');
            return;
          }
          if (index == 4) {
            Navigator.pushNamed(context, '/equipment');
            return;
          }
          if (index == 5) {
            Navigator.pushNamed(context, '/archive');
            return;
          }
          setState(() => _index = index);
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.space_dashboard_outlined),
            selectedIcon: Icon(Icons.space_dashboard),
            label: 'Tổng quan',
          ),
          const NavigationDestination(
            icon: Icon(Icons.task_alt_outlined),
            selectedIcon: Icon(Icons.task_alt),
            label: 'Nhiệm vụ',
          ),
          NavigationDestination(
            icon: Icon(Icons.cell_tower_outlined),
            selectedIcon: Icon(Icons.cell_tower),
            label: _workspace['locationLabel']?.toString() ?? 'Địa điểm',
          ),
          NavigationDestination(
            icon: Icon(Icons.contacts_outlined),
            selectedIcon: Icon(Icons.contacts),
            label: _workspace['partnerLabel']?.toString() ?? 'Đối tác',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: _workspace['assetLabel']?.toString() ?? 'Tài sản',
          ),
          const NavigationDestination(
            icon: Icon(Icons.folder_open_outlined),
            selectedIcon: Icon(Icons.folder_open),
            label: 'Lưu trữ',
          ),
        ],
      ),
    );
  }

  Widget _buildOverview() {
    final pending = _tasks
        .where((task) => task['status']?.toString() != 'Hoàn thành')
        .length;
    final done = _tasks.length - pending;
    final assigned = _tasks
        .where(
          (task) =>
              (task['assignedUserIds'] as List<dynamic>? ?? []).isNotEmpty,
        )
        .length;
    final recent = _filteredTasks.take(3).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          _header(),
          const SizedBox(height: 18),
          const Text(
            'Hôm nay',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _statCard(
                  'Mới / tồn đọng',
                  pending,
                  Colors.deepOrange,
                  onTap: () => setState(() {
                    _filter = 'Tồn đọng';
                    _index = 1;
                  }),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _statCard(
                  'Đã phân công',
                  assigned,
                  Colors.blue,
                  onTap: () => setState(() {
                    _filter = 'Đã phân công';
                    _index = 1;
                  }),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _statCard(
                  'Hoàn thành',
                  done,
                  const Color(0xFF146C54),
                  onTap: () => setState(() {
                    _filter = 'Hoàn thành';
                    _index = 1;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Nhiệm vụ cần xử lý',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _index = 1),
                child: const Text('Tất cả'),
              ),
            ],
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (recent.isEmpty)
            _emptyCard()
          else
            ...recent.map(_taskCard),
        ],
      ),
    );
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF10271F),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFD4F06F),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Center(
              child: Text('WB', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () => Navigator.pushNamed(context, '/profile'),
                  child: Text(
                    _workspace['organizationName']?.toString().isNotEmpty ==
                            true
                        ? '${_workspace['organizationName']} · WorkBase'
                        : (_fullName.isEmpty
                              ? 'WorkBase'
                              : 'Xin chào, $_fullName'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 3,
            children: [
              IconButton(
                tooltip: 'Tạo nhiệm vụ',
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFFD4F06F),
                ),
                color: const Color(0xFF10271F),
                onPressed: _createTask,
                icon: const Icon(Icons.add_task, size: 18),
              ),
              IconButton(
                tooltip: 'Cá nhân',
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                padding: EdgeInsets.zero,
                color: Colors.white,
                onPressed: () => Navigator.pushNamed(context, '/profile'),
                icon: const Icon(Icons.person_outline, size: 18),
              ),
              IconButton(
                tooltip: 'Đăng xuất',
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                padding: EdgeInsets.zero,
                color: const Color(0xFFFFD6D2),
                onPressed: _logout,
                icon: const Icon(Icons.logout, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statCard(
    String label,
    int value,
    Color color, {
    VoidCallback? onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFDDE7E1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              maxLines: 2,
              style: const TextStyle(color: Color(0xFF68756D), fontSize: 10),
            ),
            const SizedBox(height: 3),
            Text(
              '$value',
              style: TextStyle(
                color: color,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTasksPage() {
    final tasks = _filteredTasks;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          const Text(
            'Nhiệm vụ',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          const Text(
            'Công việc định kỳ, phát sinh và tồn đọng trong một hàng việc.',
            style: TextStyle(color: Color(0xFF68756D)),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children:
                  [
                        'Tất cả',
                        'Định kỳ',
                        'Phát sinh',
                        'Tồn đọng',
                        'Đã phân công',
                        'Hoàn thành',
                      ]
                      .map(
                        (label) => Padding(
                          padding: const EdgeInsets.only(right: 7),
                          child: FilterChip(
                            selected: _filter == label,
                            label: Text(label),
                            onSelected: (_) => setState(() => _filter = label),
                          ),
                        ),
                      )
                      .toList(),
            ),
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (tasks.isEmpty)
            _emptyCard()
          else
            ...tasks.map(_taskCard),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> get _filteredTasks {
    if (_filter == 'Đã phân công') {
      return _tasks
          .where(
            (task) =>
                (task['assignedUserIds'] as List<dynamic>? ?? []).isNotEmpty,
          )
          .toList();
    }
    if (_filter == 'Định kỳ' || _filter == 'Phát sinh') {
      return _tasks.where((task) => task['taskType'] == _filter).toList();
    }
    if (_filter == 'Hoàn thành') {
      return _tasks
          .where((task) => task['status']?.toString() == 'Hoàn thành')
          .toList();
    }
    if (_filter == 'Tồn đọng') {
      return _tasks
          .where((task) => task['status']?.toString() != 'Hoàn thành')
          .toList();
    }
    return _tasks;
  }

  Widget _taskCard(Map<String, dynamic> task) {
    final done = task['status']?.toString() == 'Hoàn thành';
    final createdAt = DateTime.tryParse(task['createdAt']?.toString() ?? '');
    final isNew = _highlightedTaskIds.contains(task['taskId']);
    final assignedIds = (task['assignedUserIds'] as List<dynamic>? ?? const [])
        .map((id) => id as int)
        .toSet();
    final acceptedIds = (task['acceptedUserIds'] as List<dynamic>? ?? const [])
        .map((id) => id as int)
        .toSet();
    final assigneeNames = _employees
        .where((employee) => assignedIds.contains(employee['userId']))
        .map(_shortName)
        .join(', ');
    final canAccept =
        assignedIds.contains(_currentUserId) &&
        !acceptedIds.contains(_currentUserId) &&
        task['status'] != 'Hoàn thành';
    final canReport =
        acceptedIds.contains(_currentUserId) && task['status'] != 'Hoàn thành';
    final dueAt = DateTime.tryParse(task['dueAt']?.toString() ?? '');
    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isNew ? const Color(0xFFF3FBE7) : Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: isNew ? const Color(0xFF84CC16) : const Color(0xFFDDE7E1),
          width: isNew ? 2 : 1,
        ),
        boxShadow: isNew
            ? [
                BoxShadow(
                  color: Colors.lime.withValues(alpha: 0.28),
                  blurRadius: 16,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: Column(
        children: [
          ListTile(
            onTap: () => _openTaskDetail(task),
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: done ? const Color(0xFFE7F5ED) : const Color(0xFFFFF0EC),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                done ? Icons.check_circle_outline : Icons.pending_actions,
                color: done ? const Color(0xFF177154) : const Color(0xFFD24D38),
              ),
            ),
            title: Text(
              task['reason']?.toString() ?? 'Nhiệm vụ không có tiêu đề',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                '${task['stationName'] ?? task['location'] ?? task['deviceName'] ?? 'Vị trí khác'}'
                '${createdAt == null ? '' : ' · Tạo ${createdAt.day}/${createdAt.month}'}'
                '${dueAt == null ? '' : ' · Hạn ${dueAt.day}/${dueAt.month}'}',
              ),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: done ? const Color(0xFFE7F5ED) : const Color(0xFFFFF0EC),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                task['status']?.toString() ?? 'Chờ xử lý',
                style: TextStyle(
                  color: done
                      ? const Color(0xFF177154)
                      : const Color(0xFFD24D38),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: _taskMobileDetails(
              task,
              assigneeNames,
              isNew,
              canAccept,
              canReport,
            ),
          ),
        ],
      ),
    );
  }

  Widget _taskMobileDetails(
    Map<String, dynamic> task,
    String assigneeNames,
    bool isNew,
    bool canAccept,
    bool canReport,
  ) {
    final assignedIds = (task['assignedUserIds'] as List<dynamic>? ?? const [])
        .map((id) => id as int)
        .toSet();
    final assignedEmployees = _employees
        .where((employee) => assignedIds.contains(employee['userId']))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                assigneeNames.isEmpty
                    ? 'Chưa phân công'
                    : 'Người nhận: $assigneeNames',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF334139),
                ),
              ),
            ),
            if (isNew)
              const Text(
                'MỚI',
                style: TextStyle(
                  color: Color(0xFF4D7C0F),
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                ),
              ),
          ],
        ),
        if (assignedEmployees.isNotEmpty)
          Wrap(
            spacing: 8,
            children: assignedEmployees
                .where(
                  (employee) =>
                      employee['phoneNumber']?.toString().trim().isNotEmpty ==
                      true,
                )
                .map(
                  (employee) => InkWell(
                    onTap: () =>
                        launchUrl(Uri.parse('tel:${employee['phoneNumber']}')),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.call, size: 14, color: Colors.green),
                          const SizedBox(width: 3),
                          Text(
                            '${_shortName(employee)} · ${employee['phoneNumber']}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.green,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        if (task['status'] == 'Tồn đọng')
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              'Tiến độ: ${task['reportNote']?.toString().trim().isNotEmpty == true ? task['reportNote'] : 'Đã nhận, chưa cập nhật'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Color(0xFFD24D38)),
            ),
          ),
        const SizedBox(height: 5),
        Row(
          children: [
            TextButton.icon(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              ),
              onPressed: () => _openEdit(task),
              icon: const Icon(Icons.edit_outlined, size: 14),
              label: const Text('Sửa', style: TextStyle(fontSize: 11)),
            ),
            const Spacer(),
            if (canAccept)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                ),
                onPressed: () => _acceptTask(task),
                icon: const Icon(Icons.how_to_reg, size: 14),
                label: const Text('Nhận việc', style: TextStyle(fontSize: 11)),
              )
            else if (canReport)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                ),
                onPressed: () => _openReport(task),
                icon: const Icon(Icons.assignment_outlined, size: 14),
                label: const Text('Báo cáo', style: TextStyle(fontSize: 11)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _emptyCard() => Container(
    padding: const EdgeInsets.all(28),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFDDE7E1)),
    ),
    child: const Column(
      children: [
        Icon(Icons.inbox_outlined, size: 42, color: Color(0xFF819087)),
        SizedBox(height: 8),
        Text('Chưa có nhiệm vụ trong nhóm này.'),
      ],
    ),
  );

  String _shortName(Map<String, dynamic> employee) {
    final parts = (employee['fullName']?.toString() ?? '').trim().split(
      RegExp(r'\s+'),
    );
    return parts.length <= 2
        ? parts.join(' ')
        : '${parts[parts.length - 2]} ${parts.last}';
  }
}

class _NewTaskSheet extends StatefulWidget {
  const _NewTaskSheet({this.task});

  final Map<String, dynamic>? task;

  @override
  State<_NewTaskSheet> createState() => _NewTaskSheetState();
}

class _NewTaskSheetState extends State<_NewTaskSheet> {
  final _reason = TextEditingController();
  final _location = TextEditingController();
  final _scrollController = ScrollController();
  List<Station> _stations = [];
  List<dynamic> _devices = [];
  List<Map<String, dynamic>> _employees = [];
  List<Map<String, dynamic>> _carriers = [];
  List<Map<String, dynamic>> _equipment = [];
  Map<String, dynamic> _workspace = {};
  final _consumablesNote = TextEditingController();
  int? _stationId;
  int? _deviceId;
  int? _carrierId;
  int? _equipmentId;
  DateTime? _dueAt;
  final Set<int> _assignedUserIds = {};
  String _taskType = 'Phát sinh';
  String? _taskSubtype;
  bool _loading = true;
  bool _saving = false;
  bool _customLocation = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait<dynamic>([
        ApiService.getStations(),
        ApiService.getUsers(),
        ApiService.getCarriers(),
        ApiService.getCompanyEquipment(),
        ApiService.getWorkspaceConfiguration(),
      ]);
      if (mounted) {
        setState(() {
          _stations = results[0] as List<Station>;
          _employees = results[1] as List<Map<String, dynamic>>;
          _carriers = results[2] as List<Map<String, dynamic>>;
          _equipment = results[3] as List<Map<String, dynamic>>;
          _workspace = results[4] as Map<String, dynamic>;
          final task = widget.task;
          if (task != null) {
            _taskType = task['taskType']?.toString() ?? 'Phát sinh';
            _taskSubtype = task['taskSubtype']?.toString();
            _reason.text = task['reason']?.toString() ?? '';
            _location.text = task['location']?.toString() ?? '';
            _customLocation = task['deviceId'] == null;
            _stationId = task['stationId'] as int?;
            _deviceId = task['deviceId'] as int?;
            _carrierId = task['carrierId'] as int?;
            _equipmentId = task['equipmentId'] as int?;
            _consumablesNote.text = task['consumablesNote']?.toString() ?? '';
            _dueAt = DateTime.tryParse(task['dueAt']?.toString() ?? '');
            _assignedUserIds.addAll(
              (task['assignedUserIds'] as List<dynamic>? ?? const []).map(
                (id) => id as int,
              ),
            );
          }
        });
        if (_stationId != null) {
          final devices = await ApiService.getDevicesByStation(_stationId!);
          if (mounted) setState(() => _devices = devices);
        }
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectStation(int stationId) async {
    setState(() {
      _stationId = stationId;
      _deviceId = null;
      _devices = [];
    });
    final devices = await ApiService.getDevicesByStation(stationId);
    if (mounted) setState(() => _devices = devices);
  }

  Future<void> _save() async {
    if (_taskType == 'Định kỳ' && (_taskSubtype == null || _deviceId == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nhiệm vụ định kỳ cần chọn thiết bị và loại công việc'),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final int taskId;
      if (widget.task == null) {
        taskId = await ApiService.createBacklogTask(
          deviceId: _customLocation ? null : _deviceId,
          location: _customLocation ? _location.text.trim() : null,
          reason: _reason.text.trim(),
          taskType: _taskType,
          taskSubtype: _taskSubtype,
          dueAt: _dueAt,
          carrierId: _carrierId,
          assignedUserIds: _assignedUserIds.toList(),
          equipmentId: _equipmentId,
          consumablesNote: _consumablesNote.text.trim(),
        );
      } else {
        taskId = widget.task!['taskId'] as int;
        await ApiService.updateBacklogTask(
          taskId: taskId,
          deviceId: _customLocation ? null : _deviceId,
          reason: _reason.text.trim(),
          taskType: _taskType,
          taskSubtype: _taskSubtype,
          location: _customLocation ? _location.text.trim() : '',
          dueAt: _dueAt,
          carrierId: _carrierId,
          assignedUserIds: _assignedUserIds.toList(),
          equipmentId: _equipmentId,
          consumablesNote: _consumablesNote.text.trim(),
        );
      }
      if (mounted) Navigator.pop(context, taskId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString()),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    _location.dispose();
    _scrollController.dispose();
    _consumablesNote.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.84,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: _loading
            ? const SizedBox(
                height: 180,
                child: Center(child: CircularProgressIndicator()),
              )
            : Scrollbar(
                controller: _scrollController,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _scrollController,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              widget.task == null
                                  ? 'Tạo nhiệm vụ mới'
                                  : 'Chỉnh sửa giao việc',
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
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        initialValue: _stationId,
                        decoration: InputDecoration(
                          labelText: _customLocation
                              ? 'Vị trí xử lý khác'
                              : (_workspace['locationLabel']?.toString() ??
                                    'Địa điểm'),
                          border: const OutlineInputBorder(),
                          isDense: true,
                          suffixIcon: IconButton(
                            tooltip: _customLocation
                                ? 'Chọn địa điểm'
                                : 'Nhập vị trí khác',
                            onPressed: _taskType == 'Định kỳ'
                                ? null
                                : () => setState(() {
                                    _customLocation = !_customLocation;
                                    _stationId = null;
                                    _deviceId = null;
                                  }),
                            icon: Icon(
                              _customLocation
                                  ? Icons.cell_tower_outlined
                                  : Icons.add_location_alt_outlined,
                            ),
                          ),
                        ),
                        items: _customLocation
                            ? const []
                            : _stations
                                  .map(
                                    (station) => DropdownMenuItem(
                                      value: station.stationId,
                                      child: Text(
                                        '${station.id} · ${station.name}',
                                      ),
                                    ),
                                  )
                                  .toList(),
                        onChanged: _customLocation
                            ? null
                            : (value) {
                                if (value != null) _selectStation(value);
                              },
                      ),
                      if (_customLocation) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: _location,
                          decoration: const InputDecoration(
                            labelText: 'Nhập vị trí xử lý',
                            hintText: 'Kho, văn phòng, hiện trường...',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ] else if (_stationId != null) ...[
                        const SizedBox(height: 10),
                        DropdownButtonFormField<int>(
                          initialValue: _deviceId,
                          decoration: InputDecoration(
                            labelText:
                                '${_workspace['assetLabel'] ?? 'Thiết bị'} tại ${_workspace['locationLabel'] ?? 'địa điểm'}',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: _devices
                              .map(
                                (device) => DropdownMenuItem(
                                  value: device.id as int,
                                  child: Text(device.name as String),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _deviceId = value),
                        ),
                      ],
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _taskType,
                        decoration: const InputDecoration(
                          labelText: 'Dạng nhiệm vụ',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: ['Định kỳ', 'Phát sinh', 'Tồn đọng']
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ),
                            )
                            .toList(),
                        onChanged: (value) => setState(() {
                          _taskType = value ?? 'Phát sinh';
                          if (_taskType != 'Định kỳ') _taskSubtype = null;
                        }),
                      ),
                      if (_taskType == 'Định kỳ') ...[
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _taskSubtype,
                          decoration: const InputDecoration(
                            labelText: 'Công việc định kỳ',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items:
                              (_workspace['taskSubtypes'] as List<dynamic>? ??
                                      const [
                                        'Kiểm tra định kỳ',
                                        'Bảo dưỡng / sửa chữa',
                                        'Xử lý sự cố',
                                      ])
                                  .map(
                                    (value) => DropdownMenuItem(
                                      value: value.toString(),
                                      child: Text(value.toString()),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (value) =>
                              setState(() => _taskSubtype = value),
                        ),
                      ],
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        initialValue: _carrierId,
                        decoration: InputDecoration(
                          labelText:
                              '${_workspace['partnerLabel'] ?? 'Đối tác'} liên quan',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: _carriers
                            .map(
                              (carrier) => DropdownMenuItem(
                                value: carrier['carrierId'] as int,
                                child: Text(
                                  carrier['carrierName']?.toString() ?? '',
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setState(() => _carrierId = value),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        initialValue: _equipmentId,
                        decoration: const InputDecoration(
                          labelText: 'Thiết bị / vật tư từ thư viện công ty',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: _equipment
                            .map(
                              (item) => DropdownMenuItem(
                                value: item['equipmentId'] as int,
                                child: Text(
                                  '${item['equipmentName']}${item['isConsumable'] == true ? ' · Tiêu hao' : ''}',
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setState(() => _equipmentId = value),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _consumablesNote,
                        minLines: 2,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText:
                              'Thiết bị / vật tư tiêu hao trong công việc',
                          hintText: 'Ví dụ: 2m dây điện, 4 đầu cos...',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate: _dueAt ?? DateTime.now(),
                            firstDate: DateTime.now().subtract(
                              const Duration(days: 1),
                            ),
                            lastDate: DateTime.now().add(
                              const Duration(days: 3650),
                            ),
                          );
                          if (date == null || !context.mounted) return;
                          final time = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay.fromDateTime(
                              _dueAt ?? DateTime.now(),
                            ),
                          );
                          if (time != null) {
                            setState(
                              () => _dueAt = DateTime(
                                date.year,
                                date.month,
                                date.day,
                                time.hour,
                                time.minute,
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.schedule),
                        label: Text(
                          _dueAt == null
                              ? 'Đặt kỳ hạn xử lý'
                              : 'Hạn: ${_dueAt!.day}/${_dueAt!.month} ${_dueAt!.hour}:${_dueAt!.minute.toString().padLeft(2, '0')}',
                        ),
                      ),
                      const SizedBox(height: 12),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          _assignedUserIds.isEmpty
                              ? 'Phân công nhân viên'
                              : 'Phân công: ${_employees.where((e) => _assignedUserIds.contains(e['userId'])).map((e) => e['fullName']).join(', ')}',
                        ),
                        children: _employees.map((employee) {
                          final id = employee['userId'] as int;
                          return CheckboxListTile(
                            dense: true,
                            value: _assignedUserIds.contains(id),
                            title: Text(employee['fullName']?.toString() ?? ''),
                            onChanged: (checked) => setState(() {
                              if (checked == true) {
                                _assignedUserIds.add(id);
                              } else {
                                _assignedUserIds.remove(id);
                              }
                            }),
                          );
                        }).toList(),
                      ),
                      TextField(
                        controller: _reason,
                        minLines: 2,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Nội dung nhiệm vụ',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF146C54),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(
                          _saving
                              ? 'Đang lưu...'
                              : widget.task == null
                              ? 'Tạo và phân công'
                              : 'Lưu thay đổi',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _TaskReportSheet extends StatefulWidget {
  const _TaskReportSheet({
    required this.task,
    required this.employees,
    required this.carriers,
  });

  final Map<String, dynamic> task;
  final List<Map<String, dynamic>> employees;
  final List<Map<String, dynamic>> carriers;

  @override
  State<_TaskReportSheet> createState() => _TaskReportSheetState();
}

class _TaskReportSheetState extends State<_TaskReportSheet> {
  late final TextEditingController _note;
  late final TextEditingController _consumablesNote;
  bool _completed = false;
  bool _saving = false;
  Uint8List? _attachmentBytes;
  String? _attachmentName;
  String? _attachmentError;

  @override
  void initState() {
    super.initState();
    _note = TextEditingController(
      text: widget.task['reportNote']?.toString() ?? '',
    );
    _consumablesNote = TextEditingController(
      text: widget.task['consumablesNote']?.toString() ?? '',
    );
    _completed = widget.task['status']?.toString() == 'Hoàn thành';
  }

  @override
  void dispose() {
    _note.dispose();
    _consumablesNote.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_note.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập nội dung báo cáo')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ApiService.reportBacklogTask(
        taskId: widget.task['taskId'] as int,
        reportNote: _note.text.trim(),
        completed: _completed,
        consumablesNote: _consumablesNote.text.trim(),
      );
      if (_attachmentBytes != null && _attachmentName != null) {
        await ApiService.uploadStoredFile(
          entityType: 'task',
          entityId: widget.task['taskId'] as int,
          fileName: _attachmentName!,
          bytes: _attachmentBytes!,
          note: _note.text.trim(),
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString()),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickAttachment() async {
    setState(() => _attachmentError = null);
    try {
      final picked = await pickAttachment();
      if (picked == null) {
        if (mounted) {
          setState(
            () => _attachmentError =
                'Không chọn được tệp hoặc tệp vượt quá 20 MB.',
          );
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        _attachmentBytes = picked.bytes;
        _attachmentName = picked.name;
      });
    } catch (error) {
      if (mounted) setState(() => _attachmentError = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final ids = (widget.task['assignedUserIds'] as List<dynamic>? ?? const [])
        .map((value) => value.toString())
        .toSet();
    final names = widget.employees
        .where((employee) => ids.contains(employee['userId'].toString()))
        .map((employee) => employee['fullName']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .join(', ');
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
                const Expanded(
                  child: Text(
                    'Chi tiết & báo cáo nhiệm vụ',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              widget.task['reason']?.toString() ?? '',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Thiết bị: ${widget.task['deviceName'] ?? 'Không chọn thiết bị'}',
            ),
            Text(
              'Loại: ${widget.task['taskType'] ?? 'Phát sinh'}${widget.task['taskSubtype'] == null ? '' : ' · ${widget.task['taskSubtype']}'}',
            ),
            Text(
              'Vị trí: ${widget.task['stationName'] ?? widget.task['location'] ?? '—'}',
            ),
            Text(
              'Người được giao: ${names.isEmpty ? 'Chưa phân công' : names}',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _note,
              minLines: 4,
              maxLines: 7,
              decoration: const InputDecoration(
                labelText: 'Nội dung báo cáo / ghi chú tiến độ',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _consumablesNote,
              minLines: 2,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Thiết bị / vật tư đã tiêu hao',
                hintText: 'Tên, số lượng và đơn vị đã sử dụng',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final photo = await ImagePicker().pickImage(
                        source: ImageSource.camera,
                        imageQuality: 70,
                      );
                      if (photo != null) {
                        setState(() {
                          _attachmentBytes = null;
                        });
                        final bytes = await photo.readAsBytes();
                        if (mounted) {
                          setState(() {
                            _attachmentBytes = bytes;
                            _attachmentName = photo.name;
                          });
                        }
                      }
                    },
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Chụp hình'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickAttachment,
                    icon: const Icon(Icons.attach_file),
                    label: const Text('Đính kèm'),
                  ),
                ),
              ],
            ),
            if (_attachmentName != null)
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.only(top: 5),
                child: Row(
                  children: [
                    const Icon(Icons.attach_file, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Tệp: $_attachmentName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF53645A),
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() {
                        _attachmentBytes = null;
                        _attachmentName = null;
                      }),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              ),
            if (_attachmentError != null)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  _attachmentError!,
                  style: const TextStyle(fontSize: 12, color: Colors.red),
                ),
              ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _completed,
              title: const Text('Đã hoàn thành nhiệm vụ'),
              onChanged: (value) => setState(() => _completed = value),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF146C54),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(_saving ? 'Đang lưu...' : 'Lưu báo cáo'),
            ),
          ],
        ),
      ),
    );
  }
}
