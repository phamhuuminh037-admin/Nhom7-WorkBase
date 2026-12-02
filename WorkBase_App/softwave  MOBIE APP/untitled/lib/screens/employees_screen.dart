import 'package:flutter/material.dart';

import '../services/api_service.dart';

class EmployeesScreen extends StatefulWidget {
  const EmployeesScreen({super.key});

  @override
  State<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends State<EmployeesScreen> {
  late Future<List<Map<String, dynamic>>> _employees;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _employees = ApiService.getUsers();
  }

  Future<void> _openEditor([Map<String, dynamic>? employee]) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: _EmployeeEditor(employee: employee),
      ),
    );
    if (changed == true && mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8F5),
      appBar: AppBar(
        title: const Text('Nhân viên'),
        backgroundColor: const Color(0xFF146C54),
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF146C54),
        foregroundColor: Colors.white,
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Thêm nhân viên'),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _employees,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      snapshot.error.toString(),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => setState(_reload),
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            );
          }

          final employees = snapshot.data ?? const [];
          if (employees.isEmpty) {
            return const Center(child: Text('Chưa có nhân viên.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
            itemCount: employees.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final employee = employees[index];
              final name = employee['fullName']?.toString() ?? 'Chưa có tên';
              final avatarUrl = ApiService.getFullAvatarUrl(
                employee['avatarPath']?.toString(),
              );
              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Color(0xFFDDE7E1)),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  leading: CircleAvatar(
                    radius: 24,
                    backgroundColor: const Color(0xFFE7F3ED),
                    backgroundImage: avatarUrl == null
                        ? null
                        : NetworkImage(avatarUrl),
                    child: avatarUrl == null
                        ? Text(
                            name.isEmpty ? '?' : name.characters.first,
                            style: const TextStyle(
                              color: Color(0xFF146C54),
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : null,
                  ),
                  title: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${employee['username'] ?? ''}'
                    '${employee['email'] == null ? '' : ' · ${employee['email']}'}',
                  ),
                  trailing: IconButton(
                    tooltip: 'Sửa nhân viên',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _openEditor(employee),
                  ),
                  onTap: () => _openEditor(employee),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _EmployeeEditor extends StatefulWidget {
  const _EmployeeEditor({this.employee});

  final Map<String, dynamic>? employee;

  @override
  State<_EmployeeEditor> createState() => _EmployeeEditorState();
}

class _EmployeeEditorState extends State<_EmployeeEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _username;
  late final TextEditingController _email;
  late final TextEditingController _password;
  late final TextEditingController _passwordConfirmation;
  late final TextEditingController _phone;
  String? _gender;
  DateTime? _dob;
  bool _saving = false;

  bool get _isNew => widget.employee == null;

  @override
  void initState() {
    super.initState();
    final employee = widget.employee;
    _name = TextEditingController(
      text: employee?['fullName']?.toString() ?? '',
    );
    _username = TextEditingController(
      text: employee?['username']?.toString() ?? '',
    );
    _email = TextEditingController(text: employee?['email']?.toString() ?? '');
    _password = TextEditingController();
    _passwordConfirmation = TextEditingController();
    _phone = TextEditingController(
      text: employee?['phoneNumber']?.toString() ?? '',
    );
    _gender = employee?['gender']?.toString();
    final rawDob = employee?['dateOfBirth']?.toString();
    if (rawDob != null) _dob = DateTime.tryParse(rawDob);
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _passwordConfirmation.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final dateOfBirth = _dob == null
          ? null
          : '${_dob!.year}-${_dob!.month.toString().padLeft(2, '0')}-${_dob!.day.toString().padLeft(2, '0')}';
      if (_isNew) {
        await ApiService.createUser(
          username: _username.text.trim(),
          password: _password.text,
          fullName: _name.text.trim(),
          email: _email.text.trim(),
          gender: _gender,
          dateOfBirth: dateOfBirth,
          phoneNumber: _phone.text.trim(),
        );
      } else {
        final saved = await ApiService.updateProfile(
          userId: widget.employee!['userId'] as int,
          fullName: _name.text.trim(),
          username: _username.text.trim(),
          email: _email.text.trim(),
          gender: _gender,
          dateOfBirth: dateOfBirth,
          phoneNumber: _phone.text.trim(),
        );
        if (!saved) throw Exception('Không thể cập nhật nhân viên');
        if (_password.text.isNotEmpty) {
          await ApiService.changeUserPassword(
            userId: widget.employee!['userId'] as int,
            newPassword: _password.text,
          );
        }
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

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isNew ? 'Thêm nhân viên' : 'Sửa hồ sơ nhân viên',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Họ và tên',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nhập họ tên'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email nhận thông báo và khôi phục mật khẩu',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  return !text.contains('@') || !text.contains('.')
                      ? 'Email không hợp lệ'
                      : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _username,
                decoration: const InputDecoration(
                  labelText: 'Mã nhân viên / tài khoản',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nhập mã nhân viên'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: _isNew
                      ? 'Mật khẩu'
                      : 'Mật khẩu mới (để trống nếu không đổi)',
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if (!_isNew && (value == null || value.isEmpty)) return null;
                  return (value?.length ?? 0) < 6 ? 'Tối thiểu 6 ký tự' : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordConfirmation,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: _isNew
                      ? 'Nhập lại mật khẩu'
                      : 'Nhập lại mật khẩu mới',
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if (!_isNew && _password.text.isEmpty) return null;
                  return value != _password.text
                      ? 'Mật khẩu nhập lại không khớp'
                      : null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _gender,
                decoration: const InputDecoration(
                  labelText: 'Giới tính',
                  border: OutlineInputBorder(),
                ),
                items: const ['Nam', 'Nữ', 'Khác']
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _gender = value),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final value = await showDatePicker(
                    context: context,
                    initialDate: _dob ?? DateTime(2000),
                    firstDate: DateTime(1950),
                    lastDate: DateTime.now(),
                  );
                  if (value != null) setState(() => _dob = value);
                },
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  _dob == null
                      ? 'Chọn ngày sinh'
                      : 'Ngày sinh: ${_dob!.day}/${_dob!.month}/${_dob!.year}',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Số điện thoại',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF146C54),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _saving ? null : _save,
                child: Text(
                  _saving
                      ? 'Đang lưu...'
                      : _isNew
                      ? 'Thêm nhân viên'
                      : 'Lưu thay đổi',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
