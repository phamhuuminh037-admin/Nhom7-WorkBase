import 'package:flutter/material.dart';

import '../services/api_service.dart';

class WorkspaceSetupScreen extends StatefulWidget {
  const WorkspaceSetupScreen({super.key});

  @override
  State<WorkspaceSetupScreen> createState() => _WorkspaceSetupScreenState();
}

class _WorkspaceSetupScreenState extends State<WorkspaceSetupScreen> {
  final _organizationController = TextEditingController();
  List<Map<String, dynamic>> _templates = [];
  String? _selectedTemplateId;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final templates = await ApiService.getWorkspaceTemplates();
      final configuration = await ApiService.getWorkspaceConfiguration();
      if (!mounted) return;
      setState(() {
        _templates = templates;
        _selectedTemplateId = configuration['templateId']?.toString();
        _organizationController.text =
            configuration['organizationName']?.toString() ?? '';
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$error'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final organizationName = _organizationController.text.trim();
    if (organizationName.isEmpty || _selectedTemplateId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nhập tên tổ chức và chọn một mẫu áp dụng'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ApiService.configureWorkspace(
        organizationName: organizationName,
        templateId: _selectedTemplateId!,
      );
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$error'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _organizationController.dispose();
    super.dispose();
  }

  IconData _iconFor(String? name) {
    return switch (name) {
      'hotel' => Icons.hotel_outlined,
      'store' => Icons.store_outlined,
      'factory' => Icons.factory_outlined,
      'agriculture' => Icons.agriculture_outlined,
      _ => Icons.engineering_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8F6),
      appBar: AppBar(
        title: const Text('Thiết lập WorkBase'),
        backgroundColor: const Color(0xFF10271F),
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const Text(
                    'Chọn mô hình vận hành phù hợp',
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'WorkBase sẽ áp dụng tên địa điểm, tài sản, đối tác và danh mục công việc tương ứng với loại hình tổ chức.',
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _organizationController,
                    decoration: const InputDecoration(
                      labelText: 'Tên tổ chức / chuỗi',
                      hintText: 'Ví dụ: Công ty Hưng Minh',
                      border: OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 22),
                  ..._templates.map((template) {
                    final selected = _selectedTemplateId == template['id'];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => setState(
                          () =>
                              _selectedTemplateId = template['id']?.toString(),
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFFE4F3EB)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: selected
                                  ? const Color(0xFF146C54)
                                  : const Color(0xFFDDE7E1),
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 24,
                                backgroundColor: selected
                                    ? const Color(0xFF146C54)
                                    : const Color(0xFFE8EFEB),
                                foregroundColor: selected
                                    ? Colors.white
                                    : const Color(0xFF146C54),
                                child: Icon(
                                  _iconFor(template['icon']?.toString()),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      template['name']?.toString() ?? '',
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      template['description']?.toString() ?? '',
                                      style: TextStyle(
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${template['locationLabel']} • ${template['assetLabel']} • ${template['partnerLabel']}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF146C54),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (selected)
                                const Icon(
                                  Icons.check_circle,
                                  color: Color(0xFF146C54),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: const Color(0xFF146C54),
                    ),
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_circle_outline),
                    label: const Text('Hoàn thành và áp dụng mẫu'),
                  ),
                ],
              ),
            ),
    );
  }
}
