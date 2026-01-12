import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/repos_providers.dart';
import '../../widgets/primary_button.dart';

class CreateNotificationPage extends ConsumerStatefulWidget {
  const CreateNotificationPage({super.key});

  @override
  ConsumerState<CreateNotificationPage> createState() =>
      _CreateNotificationPageState();
}

class _CreateNotificationPageState
    extends ConsumerState<CreateNotificationPage> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _toRole = 'all';
  bool _loading = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final title = _title.text.trim();
    final body = _body.text.trim();

    // ✅ VALIDATION – RẤT QUAN TRỌNG
    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập đầy đủ tiêu đề và nội dung'),
        ),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      await ref.read(notificationRepoProvider).createNotification(
            title: title,
            body: body,
            toRole: _toRole,
          );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Đã gửi thông báo')),
      );

      _title.clear();
      _body.clear();
      setState(() => _toRole = 'all');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Lỗi: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tạo thông báo'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _title,
                      decoration: const InputDecoration(
                        labelText: 'Tiêu đề',
                        prefixIcon: Icon(Icons.title),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _body,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Nội dung',
                        prefixIcon: Icon(Icons.subject),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: _toRole,
                      decoration: const InputDecoration(
                        labelText: 'Gửi tới',
                        prefixIcon: Icon(Icons.group),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'all', child: Text('Tất cả')),
                        DropdownMenuItem(
                            value: 'member', child: Text('Hội viên')),
                        DropdownMenuItem(
                            value: 'admin', child: Text('Admin')),
                      ],
                      onChanged: (v) =>
                          setState(() => _toRole = v ?? 'all'),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: PrimaryButton(
                        text: 'Gửi thông báo',
                        icon: Icons.campaign_outlined,
                        loading: _loading,
                        onPressed: _send,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
