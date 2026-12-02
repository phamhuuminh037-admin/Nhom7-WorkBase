import 'package:flutter/material.dart';

import '../services/api_service.dart';

class EquipmentLibraryScreen extends StatefulWidget {
  const EquipmentLibraryScreen({super.key});

  @override
  State<EquipmentLibraryScreen> createState() => _EquipmentLibraryScreenState();
}

class _EquipmentLibraryScreenState extends State<EquipmentLibraryScreen> {
  late Future<List<Map<String, dynamic>>> _items;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() =>
      _items = ApiService.getCompanyEquipment(query: _search.text);

  Future<void> _edit([Map<String, dynamic>? item]) async {
    final name = TextEditingController(
      text: item?['equipmentName']?.toString(),
    );
    final code = TextEditingController(
      text: item?['equipmentCode']?.toString(),
    );
    final unit = TextEditingController(text: item?['unit']?.toString());
    final note = TextEditingController(text: item?['note']?.toString());
    var consumable = item?['isConsumable'] == true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Expanded(
              child: Text(
                item == null ? 'Thêm thiết bị công ty' : 'Sửa thiết bị',
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        content: StatefulBuilder(
          builder: (context, setDialogState) => SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Tên thiết bị / vật tư',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: code,
                    decoration: const InputDecoration(
                      labelText: 'Mã thiết bị',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: unit,
                    decoration: const InputDecoration(
                      labelText: 'Đơn vị',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: consumable,
                    title: const Text('Là vật tư tiêu hao'),
                    onChanged: (value) =>
                        setDialogState(() => consumable = value),
                  ),
                  TextField(
                    controller: note,
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Ghi chú / quy cách sử dụng',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () async {
              if (name.text.trim().isEmpty) return;
              await ApiService.saveCompanyEquipment(
                equipmentId: item?['equipmentId'] as int?,
                equipmentName: name.text.trim(),
                equipmentCode: code.text.trim(),
                isConsumable: consumable,
                unit: unit.text.trim(),
                note: note.text.trim(),
              );
              if (context.mounted) Navigator.pop(context, true);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (saved == true && mounted) setState(_reload);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thiết bị công ty'),
        backgroundColor: const Color(0xFF146C54),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: () => _edit(),
            icon: const Icon(Icons.add_box_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(_reload),
              decoration: const InputDecoration(
                labelText: 'Tìm tên, ghi chú hoặc mã thiết bị',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _items,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final items = snapshot.data!;
                if (items.isEmpty) {
                  return const Center(
                    child: Text('Thư viện chưa có thiết bị.'),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          item['isConsumable'] == true
                              ? Icons.inventory_2_outlined
                              : Icons.precision_manufacturing_outlined,
                          color: const Color(0xFF146C54),
                        ),
                        title: Text(
                          item['equipmentName']?.toString() ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          [
                            if ((item['equipmentCode']?.toString() ?? '')
                                .isNotEmpty)
                              'Mã: ${item['equipmentCode']}',
                            if (item['isConsumable'] == true)
                              'Vật tư tiêu hao${item['unit'] == null ? '' : ' · ${item['unit']}'}',
                            if ((item['note']?.toString() ?? '').isNotEmpty)
                              item['note'].toString(),
                          ].join(' · '),
                        ),
                        trailing: const Icon(Icons.edit_outlined),
                        onTap: () => _edit(item),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
