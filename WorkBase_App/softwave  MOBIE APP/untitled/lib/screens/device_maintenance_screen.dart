import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import '../models/station.dart';
import '../models/device.dart';
import '../services/api_service.dart';
import '../services/session_service.dart';

class DeviceMaintenanceScreen extends StatefulWidget {
  const DeviceMaintenanceScreen({super.key});

  @override
  State<DeviceMaintenanceScreen> createState() =>
      _DeviceMaintenanceScreenState();
}

class _DeviceMaintenanceScreenState extends State<DeviceMaintenanceScreen> {
  late Station _station;
  bool _initialized = false;

  late Future<List<Device>> _futureDevices;
  Device? _selectedDevice;

  final TextEditingController _noteController = TextEditingController();
  Uint8List? _imageBefore;
  Uint8List? _imageAfter;
  String? _selectedAction; // null / 'CHO_XU_LY' / 'HOAN_THANH'
  bool _isSubmitting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _station = ModalRoute.of(context)!.settings.arguments as Station;
      _futureDevices = ApiService.getDevicesByStation(_station.stationId);
      _initialized = true;
    }
  }

  void _selectDevice(Device device) {
    setState(() {
      _selectedDevice = device;
      _resetForm();
    });
  }

  void _resetForm() {
    _noteController.clear();
    _imageBefore = null;
    _imageAfter = null;
    _selectedAction = null;
  }

  void _chooseAction(String action) {
    setState(() {
      _selectedAction = action;
      _imageBefore = null;
      _imageAfter = null;
      _noteController.clear();
    });
  }

  Future<void> _captureImage(bool isBefore) async {
    try {
      final picker = ImagePicker();
      final photo = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 90,
      );
      if (photo == null) return;

      Uint8List? compressed;
      if (kIsWeb) {
        // flutter_image_compress KHÔNG hỗ trợ Flutter Web — dùng thẳng ảnh gốc
        compressed = await photo.readAsBytes();
      } else {
        compressed = await FlutterImageCompress.compressWithFile(
          photo.path,
          quality: 70,
          minWidth: 1024,
          minHeight: 1024,
        );
      }

      if (compressed == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể xử lý ảnh vừa chụp, vui lòng thử lại'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      setState(() {
        if (isBefore) {
          _imageBefore = compressed;
        } else {
          _imageAfter = compressed;
        }
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi xử lý ảnh: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  bool get _canSubmit {
    if (_selectedAction == 'CHO_XU_LY') {
      return _imageBefore != null && _noteController.text.trim().isNotEmpty;
    }
    if (_selectedAction == 'HOAN_THANH') {
      return _imageAfter != null;
    }
    return false;
  }

  Future<void> _submit() async {
    if (_selectedAction == 'CHO_XU_LY' && _noteController.text.trim().isEmpty) {
      _showError('Bắt buộc nhập lý do chưa thể sửa chữa');
      return;
    }
    if (_selectedAction == 'CHO_XU_LY' && _imageBefore == null) {
      _showError('Bắt buộc chụp ảnh hiện trạng lỗi');
      return;
    }
    if (_selectedAction == 'HOAN_THANH' && _imageAfter == null) {
      _showError('Bắt buộc chụp ảnh sau khi hoàn thành');
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ApiService.submitMaintenanceLog(
        deviceId: _selectedDevice!.id,
        actionType: _selectedAction!,
        note: _noteController.text.trim(),
        createdBy: await SessionService.getUserId(),
        imageBefore: _imageBefore,
        imageAfter: _imageAfter,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã ghi nhận báo cáo!'),
            backgroundColor: Colors.green,
          ),
        );
        setState(() {
          _selectedDevice = null;
          _futureDevices = ApiService.getDevicesByStation(_station.stationId);
        });
      }
    } catch (e) {
      _showError('Lỗi: $e');
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  IconData _iconFor(Device d) =>
      d.hasPendingTask ? Icons.warning_amber_rounded : Icons.check_circle;
  Color _colorFor(Device d) => d.hasPendingTask ? Colors.red : Colors.green;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.green,
        title: Text('DANH SÁCH THIẾT BỊ TRẠM ${_station.id}'),
      ),
      body: Column(
        children: [
          Expanded(
            flex: 1,
            child: FutureBuilder<List<Device>>(
              future: _futureDevices,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Lỗi: ${snapshot.error}'));
                }
                final devices = snapshot.data ?? [];
                // Đưa thiết bị "Chờ xử lý" lên đầu danh sách
                devices.sort(
                  (a, b) => (b.hasPendingTask ? 1 : 0).compareTo(
                    a.hasPendingTask ? 1 : 0,
                  ),
                );

                return ListView.builder(
                  itemCount: devices.length,
                  itemBuilder: (context, index) {
                    final d = devices[index];
                    return ListTile(
                      title: Text(d.name),
                      trailing: Icon(_iconFor(d), color: _colorFor(d)),
                      selected: _selectedDevice?.id == d.id,
                      selectedTileColor: Colors.green.shade50,
                      onTap: () => _selectDevice(d),
                    );
                  },
                );
              },
            ),
          ),

          if (_selectedDevice != null)
            Expanded(
              flex: 2,
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Colors.green, width: 2),
                  ),
                ),
                padding: const EdgeInsets.all(12),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _selectedDevice!.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          if (_selectedAction != null)
                            TextButton(
                              onPressed: () => setState(() => _resetForm()),
                              child: const Text('Đổi lựa chọn'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      if (_selectedAction == null) ...[
                        const Text(
                          'Bạn phát hiện lỗi hay đã khắc phục xong?',
                          style: TextStyle(fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _chooseAction('CHO_XU_LY'),
                            icon: const Icon(
                              Icons.warning_amber_rounded,
                              color: Colors.red,
                            ),
                            label: const Text(
                              'Phát hiện lỗi - chưa sửa được',
                              style: TextStyle(color: Colors.red),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Colors.red),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _chooseAction('HOAN_THANH'),
                            icon: const Icon(
                              Icons.check_circle,
                              color: Colors.green,
                            ),
                            label: const Text(
                              'Đã khắc phục xong',
                              style: TextStyle(color: Colors.green),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Colors.green),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],

                      if (_selectedAction == 'CHO_XU_LY') ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Row(
                            children: const [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: Colors.red,
                                size: 18,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Quy trình: Chờ xử lý',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _noteController,
                          maxLines: 3,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Lý do chưa thể sửa chữa (bắt buộc)',
                            hintText: 'VD: thiếu linh kiện, cần xe thang...',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: 140,
                            child: _buildImageBox(
                              'Ảnh hiện trạng lỗi',
                              _imageBefore,
                              () => _captureImage(true),
                            ),
                          ),
                        ),
                      ],

                      if (_selectedAction == 'HOAN_THANH') ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.green.shade200),
                          ),
                          child: Row(
                            children: const [
                              Icon(
                                Icons.check_circle,
                                color: Colors.green,
                                size: 18,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Quy trình: Hoàn thành',
                                style: TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _noteController,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Ghi chú (không bắt buộc)',
                            hintText:
                                'VD: đã thay bóng đèn mới cùng chủng loại',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: 140,
                            child: _buildImageBox(
                              'Ảnh sau khắc phục',
                              _imageAfter,
                              () => _captureImage(false),
                            ),
                          ),
                        ),
                      ],

                      if (_selectedAction != null) ...[
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton(
                            onPressed: (_canSubmit && !_isSubmitting)
                                ? _submit
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                            ),
                            child: _isSubmitting
                                ? const CircularProgressIndicator(
                                    color: Colors.white,
                                  )
                                : const Text(
                                    'GỬI BÁO CÁO',
                                    style: TextStyle(color: Colors.white),
                                  ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildImageBox(String label, Uint8List? image, VoidCallback onTap) {
    return Column(
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            height: 100,
            width: double.infinity,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey),
              borderRadius: BorderRadius.circular(6),
            ),
            child: image == null
                ? const Center(
                    child: Icon(Icons.camera_alt, color: Colors.grey),
                  )
                : Image.memory(image, fit: BoxFit.cover),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }
}
