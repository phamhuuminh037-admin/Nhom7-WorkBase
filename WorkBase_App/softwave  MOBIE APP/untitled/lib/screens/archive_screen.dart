import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/file_download_stub.dart'
    if (dart.library.html) '../services/file_download_web.dart';
import '../services/attachment_picker_stub.dart'
    if (dart.library.html) '../services/attachment_picker_web.dart';

class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key});

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  final _search = TextEditingController();
  Timer? _searchTimer;
  List<Map<String, dynamic>> _allFiles = [];
  List<Map<String, dynamic>> _files = [];
  List<String> _suggestions = [];
  bool _loading = true;
  final Set<int> _selectedIds = {};
  bool _gridView = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final files = await ApiService.getStoredFiles(query: _search.text);
      if (!mounted) return;
      setState(() {
        _allFiles = files;
        _files = files;
        _selectedIds.retainAll(
          files.map((file) => file['storedFileId'] as int),
        );
      });
      _refreshSuggestions();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _searchChanged(String value) {
    _searchTimer?.cancel();
    final normalized = value.trim().toLowerCase();
    setState(() {
      _files = _allFiles.where((file) {
        final haystack = [
          file['originalName'],
          file['note'],
          file['entityLabel'],
          file['entityType'],
        ].join(' ').toLowerCase();
        return normalized.isEmpty || haystack.contains(normalized);
      }).toList();
    });
    _refreshSuggestions();
    _searchTimer = Timer(const Duration(milliseconds: 250), _load);
  }

  void _refreshSuggestions() {
    final query = _search.text.trim().toLowerCase();
    final values = _allFiles
        .expand<String>(
          (file) => [
            file['originalName']?.toString() ?? '',
            file['entityLabel']?.toString() ?? '',
            file['note']?.toString() ?? '',
          ],
        )
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .where((value) => query.isEmpty || value.toLowerCase().contains(query))
        .toSet()
        .take(6)
        .toList();
    setState(() => _suggestions = values);
  }

  Future<void> _downloadSelected() async {
    try {
      final bytes = await ApiService.downloadSelectedStoredFiles(
        _selectedIds.toList(),
      );
      await saveDownloadedFile(
        fileName: 'WorkBase-Luu-tru.zip',
        contentType: 'application/zip',
        bytes: bytes,
      );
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

  Future<void> _deleteSelected() async {
    final count = _selectedIds.length;
    if (count == 0) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa tệp đã chọn?'),
        content: Text(
          '$count tệp sẽ bị xóa khỏi lưu trữ. Thao tác này không thể hoàn tác.',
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
      for (final id in _selectedIds) {
        await ApiService.deleteStoredFile(id);
      }
      if (mounted) setState(_selectedIds.clear);
      await _load();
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

  Future<void> _addFile() async {
    final picked = await pickAttachment();
    if (picked == null || !mounted) return;
    final uploaded = await showDialog<bool>(
      context: context,
      builder: (context) =>
          _ArchiveUploadDialog(fileName: picked.name, fileBytes: picked.bytes),
    );
    if (uploaded == true) await _load();
  }

  Future<void> _renameFile(Map<String, dynamic> file) async {
    final current = file['originalName']?.toString() ?? '';
    final extensionStart = current.lastIndexOf('.');
    final controller = TextEditingController(
      text: extensionStart > 0 ? current.substring(0, extensionStart) : current,
    );
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đổi tên tệp'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Tên mới',
            helperText: 'Phần mở rộng file sẽ được giữ nguyên',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      await ApiService.renameStoredFile(file['storedFileId'] as int, name);
      await _load();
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
    _searchTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  String _size(int? value) {
    final bytes = value ?? 0;
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lưu trữ'),
        backgroundColor: const Color(0xFF146C54),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    autofocus: false,
                    decoration: InputDecoration(
                      hintText: 'Tìm tệp, nhiệm vụ, đối tác...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      isDense: true,
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _search.clear();
                                _searchChanged('');
                              },
                              icon: const Icon(Icons.clear),
                            ),
                    ),
                    onChanged: _searchChanged,
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Thêm tệp',
                  onPressed: _addFile,
                  icon: const Icon(Icons.add_circle_outline),
                  color: const Color(0xFF146C54),
                ),
                IconButton(
                  tooltip: 'Tải về đã chọn',
                  onPressed: _selectedIds.isEmpty ? null : _downloadSelected,
                  icon: const Icon(Icons.download_outlined),
                ),
                IconButton(
                  tooltip: 'Xóa đã chọn',
                  onPressed: _selectedIds.isEmpty ? null : _deleteSelected,
                  icon: const Icon(Icons.delete_outline),
                  color: Colors.red,
                ),
                IconButton(
                  tooltip: _gridView
                      ? 'Xem dạng danh sách'
                      : 'Xem dạng biểu tượng',
                  onPressed: () => setState(() => _gridView = !_gridView),
                  icon: Icon(
                    _gridView ? Icons.view_list_outlined : Icons.grid_view,
                  ),
                ),
              ],
            ),
          ),
          if (_selectedIds.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  'Đã chọn ${_selectedIds.length} tệp',
                  style: const TextStyle(
                    color: Color(0xFF146C54),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          if (_search.text.isNotEmpty && _suggestions.isNotEmpty)
            SizedBox(
              height: 42,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                scrollDirection: Axis.horizontal,
                itemCount: _suggestions.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, index) => ActionChip(
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220),
                    child: Text(
                      _suggestions[index],
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  onPressed: () {
                    _search.text = _suggestions[index];
                    _search.selection = TextSelection.collapsed(
                      offset: _search.text.length,
                    );
                    _searchChanged(_search.text);
                  },
                ),
              ),
            ),
          const SizedBox(height: 6),
          Expanded(
            child: _loading && _files.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _files.isEmpty
                ? const Center(child: Text('Không tìm thấy tệp phù hợp.'))
                : _gridView
                ? GridView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 210,
                          mainAxisExtent: 220,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                        ),
                    itemCount: _files.length,
                    itemBuilder: (context, index) =>
                        _buildFileCard(_files[index]),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                    itemCount: _files.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final file = _files[index];
                      final image = file['category'] == 'image';
                      return Card(
                        child: ListTile(
                          leading: image
                              ? _ArchiveThumbnail(file: file)
                              : const CircleAvatar(
                                  child: Icon(Icons.description_outlined),
                                ),
                          title: InkWell(
                            onTap: () => _renameFile(file),
                            child: Text(
                              file['originalName']?.toString() ?? 'Tệp',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          subtitle: Text(
                            '${file['entityLabel'] ?? '${file['entityType']} #${file['entityId']}'} · ${_size(file['size'] as int?)}'
                            '${file['note'] == null ? '' : '\n${file['note']}'}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Checkbox(
                            value: _selectedIds.contains(
                              file['storedFileId'] as int,
                            ),
                            onChanged: (checked) =>
                                _toggleSelected(file, checked == true),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _toggleSelected(Map<String, dynamic> file, bool selected) {
    setState(() {
      final id = file['storedFileId'] as int;
      selected ? _selectedIds.add(id) : _selectedIds.remove(id);
    });
  }

  Widget _buildFileCard(Map<String, dynamic> file) {
    final selected = _selectedIds.contains(file['storedFileId'] as int);
    final image = file['category'] == 'image';
    return Card(
      clipBehavior: Clip.antiAlias,
      color: selected ? const Color(0xFFE4F3EC) : null,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: image
                  ? _ArchiveThumbnail(file: file, large: true)
                  : Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.description_outlined,
                        size: 54,
                        color: Colors.deepOrange,
                      ),
                    ),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () => _renameFile(file),
              child: Text(
                file['originalName']?.toString() ?? 'Tệp',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              '${file['entityLabel'] ?? '${file['entityType']} #${file['entityId']}'} · ${_size(file['size'] as int?)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
            Checkbox(
              visualDensity: VisualDensity.compact,
              value: selected,
              onChanged: (checked) => _toggleSelected(file, checked == true),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArchiveThumbnail extends StatelessWidget {
  const _ArchiveThumbnail({required this.file, this.large = false});

  final Map<String, dynamic> file;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uri>(
      future: ApiService.storedFileDownloadUri(file['downloadUrl'].toString()),
      builder: (context, snapshot) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: large ? double.infinity : 58,
            height: large ? double.infinity : 58,
            child: snapshot.hasData
                ? Image.network(
                    snapshot.data.toString(),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.broken_image_outlined),
                    ),
                  )
                : Container(
                    color: Colors.grey.shade200,
                    child: const Icon(Icons.image_outlined),
                  ),
          ),
        );
      },
    );
  }
}

class _ArchiveUploadDialog extends StatefulWidget {
  const _ArchiveUploadDialog({required this.fileName, required this.fileBytes});

  final String fileName;
  final Uint8List fileBytes;

  @override
  State<_ArchiveUploadDialog> createState() => _ArchiveUploadDialogState();
}

class _ArchiveUploadDialogState extends State<_ArchiveUploadDialog> {
  String _entityType = 'task';
  int? _entityId;
  List<Map<String, dynamic>> _items = [];
  final _note = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    setState(() => _loading = true);
    try {
      final values = _entityType == 'task'
          ? await ApiService.getBacklogTasks()
          : await ApiService.getCarriers();
      if (!mounted) return;
      setState(() {
        _items = values;
        _entityId = values.isEmpty
            ? null
            : (values.first[_entityType == 'task' ? 'taskId' : 'carrierId']
                  as int);
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_entityId == null) {
      setState(() => _error = 'Vui lòng chọn nhiệm vụ hoặc đối tác.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ApiService.uploadStoredFile(
        entityType: _entityType,
        entityId: _entityId!,
        fileName: widget.fileName,
        bytes: widget.fileBytes,
        note: _note.text.trim(),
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
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Thêm tệp lưu trữ')),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.fileName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'task', label: Text('Nhiệm vụ')),
                ButtonSegment(value: 'partner', label: Text('Đối tác')),
              ],
              selected: {_entityType},
              onSelectionChanged: (value) {
                setState(() {
                  _entityType = value.first;
                  _entityId = null;
                });
                _loadItems();
              },
            ),
            const SizedBox(height: 12),
            _loading
                ? const Center(child: CircularProgressIndicator())
                : DropdownButtonFormField<int>(
                    initialValue: _entityId,
                    decoration: InputDecoration(
                      labelText: _entityType == 'task'
                          ? 'Chọn nhiệm vụ'
                          : 'Chọn đối tác',
                      border: const OutlineInputBorder(),
                    ),
                    items: _items
                        .map(
                          (item) => DropdownMenuItem<int>(
                            value:
                                item[_entityType == 'task'
                                        ? 'taskId'
                                        : 'carrierId']
                                    as int,
                            child: Text(
                              _entityType == 'task'
                                  ? item['reason']?.toString() ?? 'Nhiệm vụ'
                                  : item['carrierName']?.toString() ??
                                        'Đối tác',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setState(() => _entityId = value),
                  ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Ghi chú tìm kiếm',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Đang lưu...' : 'Lưu tệp'),
        ),
      ],
    );
  }
}
