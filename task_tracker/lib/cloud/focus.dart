import 'dart:async';
import 'package:flutter/material.dart';
import 'store.dart';
import 'design.dart';
import 'tasks.dart';
import 'chat.dart';

Future<void> openFocus(BuildContext context, CloudStore s, Json task,
    {int? minutes}) async {
  final active = s.local('focus') as Map?;
  if (active != null && active['id'] != task['id']) {
    final replace = await confirm(context, 'Начать другую сессию?',
        'Текущая сессия завершится. Сохранённая заметка останется в задаче.');
    if (!replace || !context.mounted) return;
    await s.setLocal('focus', null);
  }
  if (context.mounted)
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => FocusPage(s, task, minutes: minutes)));
}

class FocusPage extends StatefulWidget {
  final CloudStore s;
  final Json task;
  final int? minutes;
  const FocusPage(this.s, this.task, {super.key, this.minutes});
  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  late final note =
      TextEditingController(text: widget.task['focus_note'] ?? '');
  late int minutes =
      widget.minutes ?? (widget.s.profile['focus_minutes'] ?? 25) as int;
  int elapsed = 0;
  DateTime? started;
  bool active = false;
  Timer? ticker;
  @override
  void initState() {
    super.initState();
    final saved = widget.s.local('focus');
    if (saved is Map && saved['id'] == widget.task['id']) {
      active = true;
      minutes = saved['minutes'];
      elapsed = saved['elapsed'];
      started = DateTime.tryParse(saved['started'] ?? '');
      note.text = saved['note'] ?? note.text;
    }
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && started != null) setState(() {});
    });
  }

  int get seconds =>
      elapsed +
      (started == null
          ? 0
          : DateTime.now().difference(started!).inSeconds.clamp(0, 31536000));
  Future<void> persist() => widget.s.setLocal('focus', {
        'id': widget.task['id'],
        'minutes': minutes,
        'elapsed': elapsed,
        'started': started?.toIso8601String(),
        'note': note.text
      });
  Future<void> play() async {
    setState(() {
      active = true;
      if (started != null) {
        elapsed = seconds;
        started = null;
      } else {
        started = DateTime.now();
      }
    });
    await persist();
  }

  Future<void> finish(bool done) async {
    await widget.s.editTask({
      'id': widget.task['id'],
      'focus_note': note.text,
      if (done) 'status': 'done'
    });
    if (done) {
      widget.s.lastReward = reward(widget.task);
      widget.s.rewardEvent++;
    }
    await widget.s.setLocal('focus', null);
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    ticker?.cancel();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = minutes == 0
        ? seconds
        : (minutes * 60 - seconds).clamp(0, minutes * 60);
    return PageFrame(
        'Фокус',
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.task['title'],
              style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 14),
          Habitat(
              height: 170,
              cave: true,
              light: widget.s.label('cave_light', 'dawn'),
              resting: started != null && (minutes == 0 || remaining > 0),
              event: active && minutes > 0 && remaining == 0 ? 1 : 0,
              level: widget.s.level),
          const SizedBox(height: 16),
          Surface(Column(children: [
            Text(
                '${(remaining ~/ 60).toString().padLeft(2, '0')}:${(remaining % 60).toString().padLeft(2, '0')}',
                style: const TextStyle(
                    fontSize: 52, fontWeight: FontWeight.w700, color: ink)),
            if (!active)
              Wrap(
                  spacing: 5,
                  children: ({0, 15, 25, 45, minutes}.toList()..sort())
                      .map((n) => ChoiceChip(
                          label: Text(n == 0 ? 'Без таймера' : '$n мин'),
                          selected: minutes == n,
                          onSelected: (_) => setState(() => minutes = n)))
                      .toList()),
            const SizedBox(height: 12),
            FilledButton.icon(
                onPressed: play,
                icon: Icon(started == null ? Icons.play_arrow : Icons.pause),
                label: Text(started != null
                    ? 'Пауза'
                    : active
                        ? 'Продолжить'
                        : 'Начать'))
          ])),
          const SizedBox(height: 16),
          TextField(
              controller: note,
              maxLength: 4000,
              maxLines: 2,
              onChanged: (_) {
                if (active) persist();
              },
              decoration: const InputDecoration(
                  labelText: 'На чём остановились?', counterText: '')),
          const SizedBox(height: 12),
          FilledButton(
              onPressed: () => finish(true), child: const Text('Готово')),
          OutlinedButton(
              onPressed: () => finish(false),
              child: const Text('Продолжу позже')),
          TextButton.icon(
              onPressed: () => openChat(context, widget.s,
                  task: {...widget.task, 'focus_note': note.text}),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Нужна помощь'))
        ]));
  }
}
