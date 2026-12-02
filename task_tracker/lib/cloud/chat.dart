import 'dart:async';
import 'package:flutter/material.dart';
import 'store.dart';
import 'design.dart';
import 'tasks.dart';
import 'focus.dart';
import 'dragon.dart';

void openChat(BuildContext c, CloudStore s, {Json? quest, Json? task}) {
  final selected = quest ?? findRecord(s.quests, task?['quest_id']);
  Navigator.push(
      c,
      MaterialPageRoute(
          builder: (_) => ChatPage(s, quest: selected, task: task)));
}

class ChatPage extends StatefulWidget {
  final CloudStore s;
  final Json? quest, task;
  const ChatPage(this.s, {super.key, this.quest, this.task});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  late final String key =
      'chat:${widget.task?['id'] ?? widget.quest?['id'] ?? 'today'}';
  final input = TextEditingController(), scroll = ScrollController();
  late List<Json> messages;
  bool busy = false;
  String? error;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    messages = records(widget.s.local(key));
    input.text = widget.s.local('$key:draft') ?? '';
  }

  Future<void> save() => widget.s.setLocal(key, messages);
  void down() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && scroll.hasClients)
          scroll.animateTo(scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 230),
              curve: Curves.easeOut);
      });
  @override
  void dispose() {
    generation++;
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> send(String value) async {
    final text = value.trim();
    if (busy || text.isEmpty) return;
    final history =
        messages.map((m) => {'role': m['role'], 'text': m['text']}).toList();
    final ticket = ++generation;
    setState(() {
      busy = true;
      error = null;
      messages.add({'role': 'user', 'text': text});
      input.clear();
    });
    await save();
    await widget.s.setLocal('$key:draft', '');
    down();
    try {
      final result = await widget.s.request('/workspace/chat',
          method: 'POST',
          timeout: const Duration(seconds: 45),
          body: {
            'message': text,
            'history': history
                .skip(history.length > 12 ? history.length - 12 : 0)
                .toList(),
            'quest_id': widget.quest?['id'],
            'task_id': widget.task?['id']
          });
      if (!mounted || generation != ticket) return;
      setState(() => messages.add({
            'role': 'assistant',
            'text': result['text'],
            'steps': result['steps'],
            'moves': result['moves'] ?? []
          }));
      await save();
    } catch (e) {
      if (!mounted || generation != ticket) return;
      setState(() {
        error = e is ApiFailure
            ? e.message
            : 'Нет связи с помощником. Черновик сохранён.';
        messages.removeLast();
        input.text = text;
      });
      await save();
      await widget.s.setLocal('$key:draft', text);
    } finally {
      if (mounted && generation == ticket) {
        setState(() => busy = false);
        down();
      }
    }
  }

  Future<void> apply(Json message) async {
    final choices =
        records(message['steps']).where((t) => t['selected'] != false).toList();
    final moves =
        records(message['moves']).where((t) => t['selected'] != false).toList();
    if ((choices.isEmpty && moves.isEmpty) || message['applied'] == true)
      return;
    final existing = widget.s.tasks;
    final added = [
      for (var i = 0; i < choices.length; i++)
        {
          'create': true,
          'id': newId(),
          'title': choices[i]['title'],
          'minutes': choices[i]['minutes'] ?? 10,
          'plan_on': widget.s.today,
          'quest_id': widget.quest?['id'],
          'position': (widget.quest == null
                  ? 0
                  : widget.s.steps(widget.quest!['id']).length) +
              i
        }
    ];
    final undoMoves = [
      for (final m in moves)
        if (findRecord(existing, m['id']) != null)
          {'id': m['id'], 'plan_on': findRecord(existing, m['id'])!['plan_on']}
    ];
    setState(() => message['applied'] = true);
    await widget.s.change({
      'tasks': [
        ...added,
        ...moves.map((m) => {'id': m['id'], 'plan_on': m['plan_on']})
      ]
    });
    message['added'] = added.map((t) => t['id']).toList();
    message['undo_moves'] = undoMoves;
    await save();
  }

  Future<void> undo(Json message) async {
    await widget.s.change({
      'remove_tasks': message['added'] ?? [],
      'tasks': message['undo_moves'] ?? []
    });
    setState(() => message['applied'] = false);
    await save();
  }

  Widget response(Json m) {
    final steps = records(m['steps']), moves = records(m['moves']);
    final applied = m['applied'] == true;
    return Surface(
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(m['text'], style: const TextStyle(fontSize: 16, height: 1.45)),
      for (var i = 0; i < steps.length; i++)
        CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: steps[i]['selected'] != false,
            title: Text(steps[i]['title']),
            subtitle: Text('${steps[i]['minutes']} мин'),
            secondary: IconButton(
                tooltip: 'Изменить шаг',
                icon: const Icon(Icons.edit_outlined, size: 19),
                onPressed: applied
                    ? null
                    : () async {
                        final t = await askText(
                            context, 'Изменить шаг', 'Название',
                            initial: steps[i]['title'], limit: 180);
                        if (t != null && mounted) {
                          steps[i]['title'] = t;
                          setState(() => m['steps'] = steps);
                          await save();
                        }
                      }),
            onChanged: applied
                ? null
                : (v) {
                    steps[i]['selected'] = v;
                    setState(() => m['steps'] = steps);
                    save();
                  }),
      for (var i = 0; i < moves.length; i++)
        CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: moves[i]['selected'] != false,
            title: Text(findRecord(widget.s.tasks, moves[i]['id'])?['title'] ??
                'Задача'),
            subtitle: Text('Перенести на ${readableDay(moves[i]['plan_on'])}'),
            onChanged: applied
                ? null
                : (v) {
                    moves[i]['selected'] = v;
                    setState(() => m['moves'] = moves);
                    save();
                  }),
      if (widget.task != null && steps.isNotEmpty)
        Wrap(spacing: 8, children: [
          ActionChip(
              label: const Text('Начать фокус'),
              onPressed: () => openFocus(context, widget.s, widget.task!,
                  minutes: steps.first['minutes'] ?? 10)),
          ActionChip(
              label: Text(m['checklist_saved'] == true
                  ? 'В чек-листе'
                  : 'Добавить в чек-лист'),
              onPressed: m['checklist_saved'] == true
                  ? null
                  : () async {
                      final chosen =
                          steps.where((t) => t['selected'] != false).toList();
                      if (chosen.isEmpty) return;
                      final task =
                          findRecord(widget.s.tasks, widget.task!['id']);
                      if (task == null) return;
                      final offset = records(task['checklist']).length;
                      setState(() => m['checklist_saved'] = true);
                      try {
                        await widget.s.editTask({
                          'id': task['id'],
                          'checklist': [
                            for (var i = 0; i < chosen.length; i++)
                              {
                                'id': newId(),
                                'title': chosen[i]['title'],
                                'done': false,
                                'position': offset + i
                              }
                          ]
                        });
                        await save();
                      } catch (_) {
                        if (mounted)
                          setState(() => m['checklist_saved'] = false);
                      }
                    })
        ]),
      if (steps.isNotEmpty || moves.isNotEmpty)
        FilledButton.tonal(
            onPressed: applied ? () => undo(m) : () => apply(m),
            child: Text(applied ? 'Отменить применение' : 'Добавить в план'))
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return Scaffold(
        appBar: AppBar(title: Text(s.label('dragon_name', 'Люми')), actions: [
          IconButton(
              tooltip: 'Очистить диалог',
              icon: const Icon(Icons.delete_outline),
              onPressed: busy
                  ? null
                  : () async {
                      if (await confirm(context, 'Очистить диалог?',
                              'Добавленные задачи сохранятся.') &&
                          mounted) {
                        setState(messages.clear);
                        await save();
                      }
                    })
        ]),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: Column(children: [
                      ListTile(
                          leading: SizedBox(
                              width: 64,
                              child: Habitat(
                                  height: 60,
                                  level: s.level,
                                  resting: busy,
                                  event: messages.length,
                                  motion: DragonAction.greet)),
                          title: Text(widget.task?['title'] ??
                              widget.quest?['title'] ??
                              'Сегодня'),
                          subtitle: const Text('Контекст разговора · DeepSeek'),
                          dense: true),
                      Expanded(
                          child: ListView(
                              controller: scroll,
                              padding: const EdgeInsets.all(16),
                              children: [
                            if (messages.isEmpty) ...[
                              SceneHeading(
                                  s.label('dragon_name', 'Люми'),
                                  widget.task?['title'] ??
                                      widget.quest?['title'] ??
                                      'Чем помочь с планом на день?',
                                  asset: 'assets/cloud/cave.jpg'),
                              const SizedBox(height: 14),
                              Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    'Помоги начать',
                                    'Разбей на шаги',
                                    if (widget.task == null &&
                                        widget.quest == null)
                                      'Перепланируй день'
                                    else
                                      'У меня 15 минут'
                                  ]
                                      .map((t) => ActionChip(
                                          label: Text(t),
                                          onPressed: () => send(t)))
                                      .toList())
                            ],
                            for (final m in messages)
                              Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: m['role'] == 'assistant'
                                      ? response(m)
                                      : Align(
                                          alignment: Alignment.centerRight,
                                          child: Surface(Text(m['text']),
                                              color: const Color(0xeb205266)))),
                            if (busy) const LinearProgressIndicator(),
                            if (error != null)
                              Text(error!,
                                  style:
                                      const TextStyle(color: Color(0xffffbd9e)))
                          ])),
                      Padding(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                          child: Row(children: [
                            Expanded(
                                child: TextField(
                                    controller: input,
                                    maxLength: 1000,
                                    maxLines: 3,
                                    minLines: 1,
                                    onChanged: (v) =>
                                        s.setLocal('$key:draft', v),
                                    decoration: const InputDecoration(
                                        labelText: 'Сообщение дракону',
                                        counterText: ''))),
                            const SizedBox(width: 8),
                            IconButton.filled(
                                tooltip: 'Отправить',
                                onPressed: busy ? null : () => send(input.text),
                                icon: const Icon(Icons.arrow_upward))
                          ]))
                    ])))));
  }
}
