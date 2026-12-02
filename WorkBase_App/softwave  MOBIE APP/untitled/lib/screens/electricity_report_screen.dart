import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import '../models/station.dart';
import '../services/api_service.dart';

class ElectricityReportScreen extends StatefulWidget {
  const ElectricityReportScreen({super.key});

  @override
  State<ElectricityReportScreen> createState() =>
      _ElectricityReportScreenState();
}

class _ElectricityReportScreenState extends State<ElectricityReportScreen> {
  final TextEditingController _newIndexController = TextEditingController();

  int _oldIndex = 0;
  Uint8List? _capturedImage;
  bool _isLoading = true;
  bool _isSubmitting = false;
  late Station _station;
  bool _initialized = false;
  int? _requestedMeterDeviceId;

  int? _meterDeviceId;
  String _serialNumber = 'Chưa cập nhật';
  int _maxIndex = 99999;
  bool _meterFound = true;
  List<Map<String, dynamic>> _meters = [];
  bool _needsMeterSelection = false;

  int? _existingReportId;
  int? _taskId;
  bool _needsReading = false;
  bool _canSubmit = false;
  String? _taskStatus;
  DateTime? _dueAt;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)!.settings.arguments;
      if (args is Map) {
        _station = args['station'] as Station;
        _requestedMeterDeviceId = args['deviceId'] as int?;
      } else {
        _station = args as Station;
      }
      _loadData();
      _initialized = true;
    }
  }

  Future<void> _loadData() async {
    final meters = await ApiService.getMeters(_station.stationId);

    if (meters.isEmpty) {
      setState(() {
        _meterFound = false;
        _isLoading = false;
      });
      return;
    }

    if (_requestedMeterDeviceId != null) {
      final requested = meters.cast<Map<String, dynamic>?>().firstWhere(
        (meter) => meter?['deviceId'] == _requestedMeterDeviceId,
        orElse: () => null,
      );
      if (requested != null) {
        await _selectMeter(requested);
        return;
      }
    }

    if (meters.length == 1) {
      // Trạm chỉ có 1 đồng hồ -> tự động chọn luôn, giữ nguyên trải nghiệm cũ
      await _selectMeter(meters.first);
      return;
    }

    // Trạm có nhiều đồng hồ -> hiện danh sách để kỹ thuật viên tự chọn
    setState(() {
      _meters = meters;
      _needsMeterSelection = true;
      _isLoading = false;
    });
  }

  Future<void> _selectMeter(Map<String, dynamic> meter) async {
    setState(() {
      _meterDeviceId = meter['deviceId'];
      _serialNumber = meter['serialNumber']?.toString() ?? 'Chưa cập nhật';
      _maxIndex = meter['maxIndex'] ?? 99999;
      _needsMeterSelection = false;
      _isLoading = true;
    });

    final report = await ApiService.getLatestReport(
      _station.stationId,
      _meterDeviceId!,
    );

    setState(() {
      _oldIndex = report['oldIndex'] ?? 0;
      _taskId = meter['taskId'] as int?;
      _needsReading = meter['needsReading'] == true;
      _canSubmit = meter['canSubmit'] == true;
      _existingReportId = _needsReading ? null : report['reportId'] as int?;
      _taskStatus = meter['taskStatus']?.toString();
      _dueAt = DateTime.tryParse(meter['dueAt']?.toString() ?? '');
      _newIndexController.clear();
      _isLoading = false;
    });
  }

  Uint8List _addWatermark(Uint8List original) {
    final decoded = img.decodeImage(original);
    if (decoded == null) return original;

    final now = DateTime.now();
    final dateStr =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final gpsStr =
        '${_station.latitude.toStringAsFixed(6)}, ${_station.longitude.toStringAsFixed(6)}';

    img.fillRect(
      decoded,
      x1: 0,
      y1: decoded.height - 50,
      x2: decoded.width,
      y2: decoded.height,
      color: img.ColorRgba8(0, 0, 0, 140),
    );
    img.drawString(
      decoded,
      dateStr,
      font: img.arial14,
      x: 10,
      y: decoded.height - 42,
      color: img.ColorRgb8(255, 255, 0),
    );
    img.drawString(
      decoded,
      'GPS: $gpsStr',
      font: img.arial14,
      x: 10,
      y: decoded.height - 22,
      color: img.ColorRgb8(255, 255, 0),
    );

    return Uint8List.fromList(img.encodeJpg(decoded, quality: 85));
  }

  Future<void> _captureImage() async {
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
        // (đã nén sẵn ở mức imageQuality: 90 lúc chụp qua ImagePicker).
        compressed = await photo.readAsBytes();
      } else {
        compressed = await FlutterImageCompress.compressWithFile(
          photo.path,
          quality: 70,
          minWidth: 1024,
          minHeight: 1024,
        );
        if (compressed != null && compressed.lengthInBytes > 500 * 1024) {
          compressed = await FlutterImageCompress.compressWithFile(
            photo.path,
            quality: 40,
            minWidth: 800,
            minHeight: 800,
          );
        }
      }

      if (compressed == null) {
        _showError('Không thể xử lý ảnh vừa chụp, vui lòng thử lại');
        return;
      }

      setState(() => _capturedImage = _addWatermark(compressed!));
    } catch (e) {
      _showError('Lỗi xử lý ảnh: $e');
    }
  }

  Future<void> _submit() async {
    if (_meterDeviceId == null) {
      return _showError('Trạm này chưa có đồng hồ điện, không thể báo cáo');
    }
    if (_existingReportId == null && (!_needsReading || _taskId == null)) {
      return _showError(
        'Đồng hồ này chưa có nhiệm vụ chốt số điện đang cần xử lý',
      );
    }
    if (_existingReportId == null && !_canSubmit) {
      return _showError('Hãy nhận nhiệm vụ được giao trước khi ghi số điện');
    }
    final newIndexText = _newIndexController.text.trim();
    if (newIndexText.isEmpty) {
      return _showError('Vui lòng nhập chỉ số điện mới');
    }
    final newIndex = int.tryParse(newIndexText);
    if (newIndex == null) return _showError('Chỉ số điện phải là số');
    if (newIndex < _oldIndex) {
      return _showError('Chỉ số mới phải >= chỉ số cũ ($_oldIndex)');
    }
    if (newIndex > _maxIndex) {
      return _showError('Chỉ số vượt quá giới hạn tối đa ($_maxIndex)');
    }
    if (_capturedImage == null) {
      return _showError('Bắt buộc phải chụp ảnh công tơ điện');
    }

    setState(() => _isSubmitting = true);
    try {
      final fileName = 'meter_${DateTime.now().millisecondsSinceEpoch}.jpg';

      if (_existingReportId == null) {
        await ApiService.submitPowerReport(
          stationId: _station.stationId,
          deviceId: _meterDeviceId!,
          oldIndex: _oldIndex,
          newIndex: newIndex,
          taskId: _taskId!,
          imageBytes: _capturedImage!,
          imageFileName: fileName,
        );
      } else {
        await ApiService.updatePowerReport(
          reportId: _existingReportId!,
          stationId: _station.stationId,
          deviceId: _meterDeviceId!,
          oldIndex: _oldIndex,
          newIndex: newIndex,
          imageBytes: _capturedImage!,
          imageFileName: fileName,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã ghi số điện và hoàn tất nhiệm vụ'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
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

  String _formatDate(DateTime? d) {
    if (d == null) return '--/--/----';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  // Nhãn trạng thái hiển thị cho người dùng, tương ứng đúng ConfirmStatus từ Backend.
  String get _statusText => _needsReading
      ? 'Yêu cầu ghi số điện · ${_taskStatus ?? "Mới"}'
      : 'Đã hoàn tất';

  Color get _statusColor {
    return _needsReading ? Colors.orange : Colors.green;
  }

  // Nút đổi giữa "Gửi báo cáo" (chưa có report) và "Cập nhật" (đã có, cần chụp lại).
  String get _submitButtonText =>
      _existingReportId == null ? 'GỬI BÁO CÁO' : 'CẬP NHẬT';

  bool get _isFormLocked =>
      _existingReportId == null && (!_needsReading || !_canSubmit);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: Colors.green,
        title: const Text('CẬP NHẬT SỐ ĐIỆN'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : !_meterFound
          ? const Center(
              child: Text(
                'Trạm này chưa có đồng hồ điện trong danh sách thiết bị.',
              ),
            )
          : _needsMeterSelection
          ? _buildMeterSelection()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Mã trạm:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        _station.id,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        _infoRow(
                          'Nhiệm vụ:',
                          _taskId == null ? 'Không có' : '#$_taskId',
                        ),
                        const Divider(),
                        _infoRow(
                          'Trạng thái:',
                          _statusText,
                          valueColor: _statusColor,
                        ),
                        const Divider(),
                        _infoRow('Hạn xử lý:', _formatDate(_dueAt)),
                      ],
                    ),
                  ),
                  if (_needsReading && !_canSubmit)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: const Text(
                        'Bạn chưa nhận nhiệm vụ này hoặc nhiệm vụ được giao cho nhân viên khác.',
                        style: TextStyle(color: Colors.red, fontSize: 13),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Text(
                            'SỐ ĐỒNG HỒ: $_serialNumber',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 8),
                        _infoRow('Trạng thái:', 'Bình thường'),
                        const SizedBox(height: 12),
                        _numberRow('Số cũ:', '$_oldIndex', readonly: true),
                        const SizedBox(height: 8),
                        _numberFieldRow(
                          'Số mới:',
                          _newIndexController,
                          enabled: !_isFormLocked,
                        ),
                        const SizedBox(height: 8),
                        _numberRow('Số tối đa:', '$_maxIndex', readonly: true),
                        const SizedBox(height: 16),
                        GestureDetector(
                          onTap: _isFormLocked ? null : _captureImage,
                          child: Container(
                            height: 180,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: _capturedImage == null
                                ? const Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.camera_alt,
                                          size: 40,
                                          color: Colors.grey,
                                        ),
                                        SizedBox(height: 6),
                                        Text(
                                          'Chụp ảnh công tơ điện',
                                          style: TextStyle(
                                            color: Colors.grey,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.memory(
                                      _capturedImage!,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: (_isSubmitting || _isFormLocked)
                          ? null
                          : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: Colors.green, width: 1.5),
                      ),
                      child: _isSubmitting
                          ? const CircularProgressIndicator()
                          : Text(
                              _submitButtonText,
                              style: const TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildMeterSelection() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          color: Colors.green.shade50,
          child: const Text(
            'Trạm này có nhiều đồng hồ điện — chọn đồng hồ bạn đang ghi số:',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: _meters.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final meter = _meters[index];
              final needsReading = meter['needsReading'] == true;
              final canSubmit = meter['canSubmit'] == true;
              return Card(
                color: needsReading ? Colors.amber.shade50 : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: needsReading ? Colors.orange : Colors.grey.shade200,
                    width: needsReading ? 2 : 1,
                  ),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: needsReading
                        ? Colors.orange
                        : Colors.green.shade100,
                    foregroundColor: needsReading
                        ? Colors.white
                        : Colors.green.shade800,
                    child: const Icon(Icons.speed),
                  ),
                  title: Text(
                    meter['deviceName']?.toString() ??
                        'Đồng hồ ${meter['deviceId']}',
                  ),
                  subtitle: Text(
                    'Số serial: ${meter['serialNumber'] ?? 'Chưa cập nhật'}'
                    '\n${needsReading ? (canSubmit ? 'YÊU CẦU GHI SỐ ĐIỆN' : 'Đang giao cho nhân viên khác') : 'Không có nhiệm vụ chốt số'}',
                    style: TextStyle(
                      color: needsReading
                          ? Colors.orange.shade900
                          : Colors.grey.shade700,
                      fontWeight: needsReading ? FontWeight.w700 : null,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _selectMeter(meter),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _infoRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(color: valueColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _numberRow(String label, String value, {bool readonly = false}) {
    return Row(
      children: [
        SizedBox(width: 90, child: Text(label)),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(value),
          ),
        ),
        const SizedBox(width: 8),
        const Text('kWh'),
      ],
    );
  }

  Widget _numberFieldRow(
    String label,
    TextEditingController controller, {
    bool enabled = true,
  }) {
    return Row(
      children: [
        SizedBox(width: 90, child: Text(label)),
        Expanded(
          child: TextField(
            controller: controller,
            enabled: enabled,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        const Text('kWh'),
      ],
    );
  }
}
