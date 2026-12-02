import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../core/api/api_config.dart';
import '../core/auth/auth_storage.dart';
import 'design.dart';
import 'store.dart';
import 'tasks.dart';

Future<void> resetAccess(BuildContext c) async {
  await panel(c, const _RecoveryForm());
}

class _RecoveryForm extends StatefulWidget {
  const _RecoveryForm();
  @override
  State<_RecoveryForm> createState() => _RecoveryFormState();
}

class _RecoveryFormState extends State<_RecoveryForm> {
  final email = TextEditingController(),
      code = TextEditingController(),
      pass = TextEditingController();
  String? message;
  bool busy = false;
  @override
  void dispose() {
    email.dispose();
    code.dispose();
    pass.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final r = await http
          .post(Uri.parse('$apiBaseUrl/workspace/account/reset'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'email': email.text.trim(),
                'code': code.text.trim(),
                'new_password': pass.text
              }))
          .timeout(const Duration(seconds: 12));
      if (!mounted) return;
      if (r.statusCode == 200) {
        toast(context, 'Пароль изменён. Войдите с новым паролем.');
        Navigator.pop(context);
      } else {
        setState(() => message =
            'Проверьте адрес, резервный код и длину нового пароля (от 8 символов).');
      }
    } catch (_) {
      if (mounted) setState(() => message = 'Сервер недоступен');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SectionTitle('Восстановить доступ'),
        const SizedBox(height: 10),
        TextField(
            controller: email,
            decoration: const InputDecoration(labelText: 'Почта')),
        const SizedBox(height: 8),
        TextField(
            controller: code,
            decoration:
                const InputDecoration(labelText: 'Резервный код из профиля')),
        const SizedBox(height: 8),
        TextField(
            controller: pass,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Новый пароль')),
        if (message != null) Text(message!),
        const SizedBox(height: 12),
        FilledButton(
            onPressed: busy ? null : submit,
            child: const Text('Изменить пароль'))
      ]);
}

class AccountTools extends StatefulWidget {
  final CloudStore s;
  final VoidCallback logout;
  const AccountTools(this.s, this.logout, {super.key});
  @override
  State<AccountTools> createState() => _AccountToolsState();
}

class _AccountToolsState extends State<AccountTools> {
  bool busy = false;
  String? error;
  Future<String?> password(String title) async {
    String v = '';
    return showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
                title: Text(title),
                content: TextField(
                    autofocus: true,
                    obscureText: true,
                    onChanged: (t) => v = t,
                    decoration:
                        const InputDecoration(labelText: 'Текущий пароль')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('Отмена')),
                  FilledButton(
                      onPressed: () => Navigator.pop(c, v),
                      child: const Text('Подтвердить'))
                ]));
  }

  Future<void> run(String action) async {
    if (busy) return;
    final s = widget.s;
    if (action == 'delete' &&
        !await confirm(context, 'Удалить аккаунт навсегда?',
            'Ваш профиль, задачи и квесты будут удалены. Перед этим можно экспортировать данные.'))
      return;
    if (!mounted) return;
    final pass = action == 'export'
        ? null
        : await password(action == 'delete'
            ? 'Удаление аккаунта'
            : 'Получить новый резервный код');
    if (!mounted || (action != 'export' && pass == null)) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (action == 'export') {
        await s.sync();
        final data = await s.request('/workspace/account/export');
        final local = <String, dynamic>{};
        for (final key in s.box.keys
            .whereType<String>()
            .where((k) => k.startsWith('chat:') || k == 'focus')) {
          local[key] = s.local(key);
        }
        await Clipboard.setData(ClipboardData(
            text: const JsonEncoder.withIndent('  ').convert({
          'workspace': data,
          'device': local,
          'pending_changes': s.pending
        })));
        if (mounted) toast(context, 'Экспорт JSON скопирован в буфер обмена');
      } else if (action == 'recovery-key') {
        final r = await s.request('/workspace/account/recovery-key',
            method: 'POST', body: {'password': pass});
        if (!mounted) return;
        await showDialog(
            context: context,
            builder: (c) => AlertDialog(
                    title: const Text('Резервный код'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text(
                          'Сохраните этот одноразовый код для восстановления пароля.'),
                      const SizedBox(height: 12),
                      SelectableText(r['code'])
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () =>
                              Clipboard.setData(ClipboardData(text: r['code'])),
                          child: const Text('Скопировать')),
                      FilledButton(
                          onPressed: () => Navigator.pop(c),
                          child: const Text('Готово'))
                    ]));
      } else {
        await s.request('/workspace/account/delete',
            method: 'POST', body: {'password': pass});
        await s.box.clear();
        await AuthStorage.clear();
        if (mounted) {
          Navigator.of(context).popUntil((r) => r.isFirst);
          widget.logout();
        }
      }
    } catch (e) {
      if (mounted)
        setState(() => error =
            e is ApiFailure ? e.message : 'Не удалось связаться с сервером');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => PageFrame(
      'Управление аккаунтом',
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.s.data['email'] ?? '',
            style: Theme.of(c).textTheme.titleLarge),
        if (busy) const LinearProgressIndicator(),
        ListTile(
            title: const Text('Резервный код'),
            subtitle: const Text('Восстановление доступа без почты'),
            onTap: () => run('recovery-key')),
        ListTile(
            title: const Text('Экспортировать данные'),
            subtitle: const Text('Скопировать JSON в буфер обмена'),
            onTap: () => run('export')),
        ListTile(
            title: const Text('Удалить аккаунт',
                style: TextStyle(color: Colors.redAccent)),
            onTap: () => run('delete')),
        if (error != null) Text(error!)
      ]));
}
