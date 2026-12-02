import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/api_service.dart';
import '../services/file_download_stub.dart'
    if (dart.library.html) '../services/file_download_web.dart';

class PartnersScreen extends StatefulWidget {
  const PartnersScreen({super.key});

  @override
  State<PartnersScreen> createState() => _PartnersScreenState();
}

class _PartnersScreenState extends State<PartnersScreen> {
  late Future<List<Map<String, dynamic>>> _carriers;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _carriers = ApiService.getCarriers();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đối tác'),
        backgroundColor: const Color(0xFF146C54),
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF146C54),
        foregroundColor: Colors.white,
        onPressed: _create,
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _carriers,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            if (snapshot.hasError) {
              return Center(child: Text(snapshot.error.toString()));
            }
            return const Center(child: CircularProgressIndicator());
          }
          return ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: snapshot.data!.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final carrier = snapshot.data![index];
              final name = carrier['carrierName']?.toString() ?? '';
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFE7F3ED),
                    foregroundColor: const Color(0xFF146C54),
                    child: Text(name.isEmpty ? '?' : name.characters.first),
                  ),
                  title: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    carrier['note']?.toString().trim().isNotEmpty == true
                        ? carrier['note'].toString()
                        : 'Bấm để xem ghi chú và hồ sơ',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final changed = await showDialog<bool>(
                      context: context,
                      builder: (context) => Dialog(
                        insetPadding: const EdgeInsets.all(16),
                        child: _PartnerDetail(carrier: carrier),
                      ),
                    );
                    if (changed == true && mounted) setState(_reload);
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _create() async {
    final controller = TextEditingController();
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Thêm đối tác'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Tên đối tác'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () async {
              await ApiService.saveCarrier(controller.text.trim());
              if (context.mounted) Navigator.pop(context, true);
            },
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
    if (created == true && mounted) setState(_reload);
  }
}

class _PartnerDetail extends StatefulWidget {
  const _PartnerDetail({required this.carrier});
  final Map<String, dynamic> carrier;

  @override
  State<_PartnerDetail> createState() => _PartnerDetailState();
}

class _PartnerDetailState extends State<_PartnerDetail> {
  late final TextEditingController _note;
  late Future<List<Map<String, dynamic>>> _files;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _note = TextEditingController(
      text: widget.carrier['note']?.toString() ?? '',
    );
    _reload();
  }

  void _reload() => _files = ApiService.getStoredFiles(
    entityType: 'partner',
    entityId: widget.carrier['carrierId'] as int,
  );

  Future<void> _saveNote() async {
    setState(() => _saving = true);
    try {
      await ApiService.updateCarrierNote(
        widget.carrier['carrierId'] as int,
        widget.carrier['carrierName'].toString(),
        _note.text,
      );
      if (mounted) Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickFile({bool image = false}) async {
    final Uint8List bytes;
    final String name;
    if (image) {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      bytes = await picked.readAsBytes();
      name = picked.name;
    } else {
      final picked = await FilePicker.platform.pickFiles(withData: true);
      if (picked == null || picked.files.single.bytes == null) return;
      bytes = picked.files.single.bytes!;
      name = picked.files.single.name;
    }
    await ApiService.uploadStoredFile(
      entityType: 'partner',
      entityId: widget.carrier['carrierId'] as int,
      fileName: name,
      bytes: bytes,
      note: 'Hồ sơ ${widget.carrier['carrierName']}',
    );
    if (mounted) setState(_reload);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .82,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.carrier['carrierName']?.toString() ?? 'Đối tác',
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
              controller: _note,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Ghi chú đối tác',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _saving ? null : _saveNote,
              child: Text(_saving ? 'Đang lưu...' : 'Lưu ghi chú'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickFile(image: true),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Ảnh'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickFile,
                    icon: const Icon(Icons.attach_file),
                    label: const Text('Hồ sơ'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Tệp đã lưu',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 5),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _files,
                builder: (context, snapshot) {
                  final files = snapshot.data ?? const [];
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (files.isEmpty) {
                    return const Center(child: Text('Chưa có tệp.'));
                  }
                  return ListView.builder(
                    itemCount: files.length,
                    itemBuilder: (context, index) {
                      final file = files[index];
                      return ListTile(
                        dense: true,
                        leading: file['category'] == 'image'
                            ? _PartnerFileThumbnail(file: file)
                            : const Icon(Icons.description_outlined),
                        title: Text(file['originalName']?.toString() ?? ''),
                        subtitle: Text(file['note']?.toString() ?? ''),
                        trailing: IconButton(
                          onPressed: () async {
                            final bytes = await ApiService.downloadStoredFile(
                              file['downloadUrl'].toString(),
                            );
                            await saveDownloadedFile(
                              fileName:
                                  file['originalName']?.toString() ??
                                  'stationop-file',
                              contentType:
                                  file['contentType']?.toString() ??
                                  'application/octet-stream',
                              bytes: bytes,
                            );
                          },
                          icon: const Icon(Icons.download),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PartnerFileThumbnail extends StatelessWidget {
  const _PartnerFileThumbnail({required this.file});

  final Map<String, dynamic> file;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uri>(
      future: ApiService.storedFileDownloadUri(file['downloadUrl'].toString()),
      builder: (context, snapshot) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            width: 48,
            height: 48,
            child: snapshot.hasData
                ? Image.network(
                    snapshot.data.toString(),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.broken_image_outlined),
                  )
                : const Icon(Icons.image_outlined),
          ),
        );
      },
    );
  }
}
