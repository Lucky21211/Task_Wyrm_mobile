import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'store.dart';
import 'design.dart';
import 'focus.dart';
import 'chat.dart';
import 'social.dart';
import 'reminders.dart';

String readableDay(String? value) {
  if (value == null) return 'Без даты';
  final parsed = DateTime.tryParse(value);
  return parsed == null ? 'Без даты' : DateFormat('d MMM', 'ru').format(parsed);
}

Future<String?> chooseDay(BuildContext c, String? start) async {
  final initial = DateTime.tryParse(start ?? '') ?? DateTime.now();
  final value = await showDatePicker(
      context: c,
      initialDate: initial,
      firstDate: DateTime(1970),
      lastDate: DateTime(2200));
  return value == null ? null : dayKey(value);
}

class TaskEditor extends StatefulWidget {
  final CloudStore store;
  final Json? task;
  final String? questId, planOn;
  const TaskEditor(this.store,
      {super.key, this.task, this.questId, this.planOn});
  @override
  State<TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<TaskEditor> {
  late final title = TextEditingController(text: widget.task?['title'] ?? ''),
      note = TextEditingController(text: widget.task?['description'] ?? ''),
      duration = TextEditingController(
          text: (widget.task?['minutes'] ?? 15).toString());
  late String? day = widget.task?['plan_on'] ?? widget.planOn,
      deadline = (widget.task?['due_date'] as String?)?.split('T').first,
      quest = widget.task?['quest_id'] ?? widget.questId;
  late final weekdays = List<int>.from(widget.task?['weekdays'] ?? []);
  late String? reminder = widget.task?['reminder'];
  bool details = false, saving = false;
  String? error;
  @override
  void dispose() {
    title.dispose();
    note.dispose();
    duration.dispose();
    super.dispose();
  }

  bool generating = false;
  List<Json> suggestions = [];
  Future<void> suggest() async {
    final prompt = (title.text + ' ' + note.text).trim();
    if (prompt.isEmpty) {
      setState(() => error = 'Введите название задачи');
      return;
    }
    setState(() {
      generating = true;
      error = null;
    });
    try {
      final r = await widget.store.request('/ai/expand-task',
          method: 'POST',
          body: {'text': prompt.substring(0, prompt.length.clamp(0, 1000))},
          timeout: const Duration(seconds: 45));
      if (mounted)
        setState(() {
          suggestions = [
            for (final t in (r['subtasks'] as List)
                .whereType<String>()
                .where((t) => t.trim().isNotEmpty)
                .take(5))
              {
                'id': newId(),
                'title': t.substring(0, t.length.clamp(0, 255)),
                'selected': true
              }
          ];
          if (suggestions.isEmpty) error = 'Задачу можно выполнить одним шагом';
        });
    } catch (_) {
      if (mounted)
        setState(() => error =
            'Помощник недоступен. Можно сохранить задачу и вернуться позже.');
    } finally {
      if (mounted) setState(() => generating = false);
    }
  }

  Future<void> save() async {
    if (saving) return;
    if ((reminder != null || weekdays.isNotEmpty) && day == null) {
      setState(() => error = 'Укажите дату для повтора или напоминания');
      return;
    }
    final mins = int.tryParse(duration.text);
    if (title.text.trim().isEmpty || mins == null || mins < 1 || mins > 1440) {
      setState(
          () => error = 'Укажите название и длительность от 1 до 1440 минут');
      return;
    }
    setState(() => saving = true);
    try {
      final existing = widget.task;
      final full = <String, dynamic>{
        'title': title.text.trim(),
        if (suggestions.any((e) => e['selected'] == true))
          'checklist': [
            for (var i = 0; i < suggestions.length; i++)
              if (suggestions[i]['selected'] == true)
                {
                  'id': suggestions[i]['id'],
                  'title': suggestions[i]['title'],
                  'done': false,
                  'position': records(widget.task?['checklist']).length + i
                }
          ],
        'description': note.text.trim(),
        'minutes': mins,
        'quest_id': quest,
        'plan_on': day,
        'weekdays': weekdays,
        'reminder': reminder,
        'due_date': deadline == null ? null : '${deadline}T12:00:00Z'
      };
      if (existing != null) {
        full.removeWhere((key, value) => key == 'due_date'
            ? (existing[key] as String?)?.split('T').first == deadline
            : existing[key] == value);
      }
      await widget.store.editTask({
        'id': existing?['id'] ?? newId(),
        if (existing == null) 'create': true,
        if (quest != null &&
            (existing == null || existing['quest_id'] != quest))
          'position': widget.store.steps(quest!).length,
        ...full
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        setState(() {
          error = 'Не удалось сохранить на устройстве';
          saving = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            SectionTitle(
                widget.task == null ? 'Новая задача' : 'Изменить задачу'),
            const SizedBox(height: 16),
            TextField(
                controller: title,
                autofocus: true,
                maxLength: 255,
                onSubmitted: (_) => save(),
                decoration: const InputDecoration(
                    labelText: 'Название', counterText: '')),
            const SizedBox(height: 10),
            TextField(
                controller: note,
                maxLines: 2,
                maxLength: 4000,
                decoration: const InputDecoration(
                    labelText: 'Описание', counterText: '')),
            Surface(
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Image.asset('assets/cloud/dragon0.png', width: 48),
                    title: const Text('Помочь с ИИ'),
                    subtitle: Text(generating
                        ? 'Подбираю шаги…'
                        : 'Разобрать задачу на шаги'),
                    trailing: generating
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.auto_awesome, color: blue),
                    onTap: generating ? null : suggest),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 2)),
            for (final item in suggestions)
              CheckboxListTile(
                  value: item['selected'] == true,
                  title: Text(item['title']),
                  onChanged: (v) => setState(() => item['selected'] = v)),
            Wrap(spacing: 8, children: [
              InputChip(
                  avatar: const Icon(Icons.calendar_today_outlined, size: 17),
                  label: Text(day == null ? 'Запланировать' : readableDay(day)),
                  onPressed: () async {
                    final d = await chooseDay(context, day);
                    if (d != null && mounted) setState(() => day = d);
                  },
                  onDeleted:
                      day == null ? null : () => setState(() => day = null)),
              ActionChip(
                  label: const Text('Сегодня'),
                  onPressed: () => setState(() => day = widget.store.today)),
              ActionChip(
                  label: Text(details ? 'Свернуть' : 'Детали'),
                  onPressed: () => setState(() => details = !details))
            ]),
            if (details || widget.task != null) ...[
              const Text('Повтор по дням недели'),
              Wrap(spacing: 4, children: [
                for (int i = 1; i <= 7; i++)
                  FilterChip(
                      label: Text(
                          ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][i - 1]),
                      selected: weekdays.contains(i),
                      onSelected: (v) => setState(() {
                            if (v) {
                              weekdays.add(i);
                            } else {
                              weekdays.remove(i);
                            }
                          }))
              ]),
              Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                      label: Text(reminder == null
                          ? 'Напомнить'
                          : 'Напомнить в $reminder'),
                      onDeleted: reminder == null
                          ? null
                          : () => setState(() => reminder = null),
                      onPressed: () async {
                        final t = await showTimePicker(
                            context: context, initialTime: TimeOfDay.now());
                        if (t == null || !mounted) return;
                        setState(() => reminder =
                            '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                        await Reminders.permission();
                      })),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                  initialValue: quest ?? '',
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Квест'),
                  items: [
                    const DropdownMenuItem(
                        value: '', child: Text('Самостоятельная задача')),
                    ...widget.store.quests.map((q) => DropdownMenuItem(
                        value: q['id'] as String,
                        child:
                            Text(q['title'], overflow: TextOverflow.ellipsis)))
                  ],
                  onChanged: (v) => setState(() => quest = v == '' ? null : v)),
              const SizedBox(height: 10),
              const SizedBox(height: 10),
              TextField(
                  controller: duration,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Длительность, мин')),
              Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                      label: Text('Крайний срок · ${readableDay(deadline)}'),
                      onPressed: () async {
                        final d = await chooseDay(context, deadline);
                        if (d != null && mounted) setState(() => deadline = d);
                      },
                      onDeleted: deadline == null
                          ? null
                          : () => setState(() => deadline = null)))
            ],
            if (widget.task == null)
              const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('Дракон оценит сложность по названию и заметке.',
                      style: TextStyle(color: muted))),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            FilledButton(
                onPressed: saving ? null : save,
                child: Text(
                    widget.task == null ? 'Добавить задачу' : 'Сохранить')),
          ]);
}

class TaskRow extends StatelessWidget {
  final CloudStore store;
  final Json task;
  final VoidCallback? onOpen;
  const TaskRow(this.store, this.task, {super.key, this.onOpen});
  @override
  Widget build(BuildContext context) {
    final done = isDone(task), q = findRecord(store.quests, task['quest_id']);
    return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        leading: Checkbox(
            value: done,
            semanticLabel: 'Выполнение: ${task['title']}',
            onChanged: (_) => store.toggle(task)),
        title: Text(task['title'],
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                color: done ? muted : ink,
                decoration: done ? TextDecoration.lineThrough : null)),
        subtitle: Text([
          if (q != null) q['title'],
          '${task['minutes']} мин',
          if (reward(task) == 0) assessmentLabel(task),
          if (task['due_date'] != null) 'до ${readableDay(task['due_date'])}'
        ].join(' · ')),
        trailing: Text(reward(task) > 0 ? '+${reward(task)} XP' : '…',
            style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
        onTap: onOpen ??
            () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => TaskPage(store, task['id']))));
  }
}

class TodayPage extends StatefulWidget {
  final CloudStore s;
  final VoidCallback companion;
  final ValueChanged<String>? onOpenTask;
  final String initialView;
  const TodayPage(this.s, this.companion,
      {super.key, this.onOpenTask, this.initialView = "today"});
  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  late int filter = widget.initialView == 'later'
      ? 1
      : widget.initialView == 'calendar'
          ? 2
          : 0;
  late String? picked = widget.s.today;
  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final today = s.today;
    final rows = s.tasks
        .where((t) => filter == 1
            ? t['plan_on'] == null
            : filter == 2
                ? t['plan_on'] == picked
                : t['plan_on'] == today ||
                    (t['plan_on'] != null &&
                        !isDone(t) &&
                        (t['plan_on'] as String).compareTo(today) < 0))
        .toList();
    final main = s.profile['main_day'] == today ? s.profile['main_task'] : null;
    rows.sort((a, b) {
      if ((a['id'] == main) != (b['id'] == main))
        return a['id'] == main ? -1 : 1;
      return (isDone(a) ? 1 : 0).compareTo(isDone(b) ? 1 : 0);
    });
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(DateFormat('EEEE, d MMMM', 'ru').format(s.now),
              style:
                  const TextStyle(color: muted, fontWeight: FontWeight.w600)),
          Text(
              filter == 1
                  ? 'На потом'
                  : filter == 2
                      ? 'Календарь'
                      : 'Сегодня',
              style: Theme.of(context).textTheme.headlineLarge)
        ])),
        IconButton.filled(
            tooltip: 'Добавить задачу',
            icon: const Icon(Icons.add),
            onPressed: () async {
              final saved = await panel<bool>(
                  context,
                  TaskEditor(s,
                      planOn: filter == 2
                          ? picked
                          : filter == 0
                              ? today
                              : null));
              if (saved == true && context.mounted)
                toast(context, 'Задача сохранена');
            }),
        const SizedBox(width: 6),
        IconButton.filledTonal(
            tooltip: 'Календарь',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () async {
              final d = await chooseDay(context, picked ?? today);
              if (d != null && mounted)
                setState(() {
                  picked = d;
                  filter = 2;
                });
            })
      ]),
      const SizedBox(height: 12),
      if (filter == 2)
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(
              tooltip: 'Предыдущая неделя',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => setState(() => picked = dayKey(
                  DateTime.parse(picked!).subtract(const Duration(days: 7))))),
          Text(DateFormat('LLLL yyyy', 'ru').format(DateTime.parse(picked!)),
              style: Theme.of(context).textTheme.titleMedium),
          IconButton(
              tooltip: 'Следующая неделя',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => setState(() => picked =
                  dayKey(DateTime.parse(picked!).add(const Duration(days: 7)))))
        ]),
      if (filter == 2)
        WeekStrip(s,
            selected: filter == 2 ? picked! : today,
            onSelect: (d) => setState(() {
                  picked = d;
                  filter = 2;
                })),
      const SizedBox(height: 12),
      SceneHeading(
          filter == 1 ? 'Без даты' : readableDay(filter == 2 ? picked : today),
          '${rows.where(isDone).length} из ${rows.length} выполнено',
          asset:
              'assets/cloud/${filter == 1 ? 'autumn' : filter == 2 ? 'bridge' : 'sunrise'}.jpg'),
      if (filter == 0 && rows.any((t) => !isDone(t))) ...[
        const SizedBox(height: 12),
        Builder(builder: (c) {
          final next = rows.firstWhere((t) => !isDone(t));
          return Surface(
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(next['id'] == main ? 'Главное дело дня' : 'Ближайший шаг',
                style: const TextStyle(color: muted)),
            const SizedBox(height: 4),
            Text(next['title'],
                style: Theme.of(c).textTheme.titleLarge,
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
                icon: const Icon(Icons.play_arrow),
                label: Text('В фокус · ${next['minutes']} мин'),
                onPressed: () =>
                    openFocus(c, s, next, minutes: next['minutes']))
          ]));
        })
      ],
      const SizedBox(height: 20),
      const SizedBox(height: 12),
      Surface(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionTitle(
            filter == 0
                ? 'План на день'
                : filter == 1
                    ? 'Входящие'
                    : readableDay(picked),
            action: Text('${rows.where(isDone).length} / ${rows.length}',
                style: const TextStyle(color: muted))),
        const SizedBox(height: 10),
        if (rows.isEmpty)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                  filter == 1
                      ? 'Здесь появятся задачи без даты.'
                      : 'На этот день пока нет задач.',
                  style: const TextStyle(color: muted))),
        for (final t in rows)
          TaskRow(s, t,
              onOpen: widget.onOpenTask == null
                  ? null
                  : () => widget.onOpenTask!(t['id'])),
        if (filter == 0 && rows.any((t) => !isDone(t)))
          TextButton(
              onPressed: () async {
                final d = await chooseDay(
                    context, dayKey(s.now.add(const Duration(days: 1))));
                if (d == null || !context.mounted) return;
                final undone = rows.where((t) => !isDone(t)).toList();
                await s.change({
                  'tasks': [
                    for (final t in undone) {'id': t['id'], 'plan_on': d}
                  ]
                });
                if (context.mounted)
                  toast(context, 'Перенесено задач: ${undone.length}',
                      action: SnackBarAction(
                          label: 'Отменить',
                          onPressed: () => s.change({
                                'tasks': [
                                  for (final t in undone)
                                    {'id': t['id'], 'plan_on': t['plan_on']}
                                ]
                              })));
              },
              child: const Text('Перенести незавершённые')),
      ]))
    ]);
  }
}

class WeekStrip extends StatelessWidget {
  final CloudStore s;
  final String selected;
  final ValueChanged<String> onSelect;
  const WeekStrip(this.s,
      {super.key, required this.selected, required this.onSelect});
  @override
  Widget build(BuildContext context) {
    final date = DateTime.parse(selected);
    final monday =
        DateTime.utc(date.year, date.month, date.day - date.weekday + 1);
    final scheduled = {
      for (final t in s.tasks)
        if (t['plan_on'] != null) t['plan_on']
    };
    return Row(children: [
      for (var i = 0; i < 7; i++)
        Expanded(child: Builder(builder: (context) {
          final d = monday.add(Duration(days: i)),
              key = dayKey(d),
              active = key == selected;
          final fg = active ? frost : ink;
          return Semantics(
              selected: active,
              label: DateFormat('EEEE, d MMMM', 'ru').format(d),
              child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Material(
                      color: active ? blue : panelColor,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => onSelect(key),
                          child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              child: Column(children: [
                                Text(
                                    const [
                                      'Пн',
                                      'Вт',
                                      'Ср',
                                      'Чт',
                                      'Пт',
                                      'Сб',
                                      'Вс'
                                    ][i],
                                    style: TextStyle(fontSize: 11, color: fg)),
                                Text('${d.day}',
                                    style: TextStyle(
                                        color: fg,
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold)),
                                Container(
                                    height: 4,
                                    width: 4,
                                    decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: scheduled.contains(key)
                                            ? fg
                                            : Colors.transparent))
                              ]))))));
        }))
    ]);
  }
}

class TaskPage extends StatelessWidget {
  final CloudStore s;
  final String id;
  final VoidCallback? closePanel;
  const TaskPage(this.s, this.id, {super.key, this.closePanel});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: s,
      builder: (context, _) {
        final t = findRecord(s.tasks, id);
        if (t == null)
          return Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text('Задача удалена')));
        final body =
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t['title'], style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 14),
          if ((t['description'] ?? '').isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(t['description'])),
          Wrap(spacing: 8, children: [
            Chip(label: Text('${t['minutes']} мин')),
            Chip(
                avatar: const Icon(Icons.auto_awesome, size: 16),
                label: Text(assessmentLabel(t))),
            Chip(label: Text(readableDay(t['plan_on'])))
          ]),
          const SizedBox(height: 16),
          for (final item in records(t['checklist']))
            CheckboxListTile(
                title: Text(item['title']),
                value: item['done'] == true,
                onChanged: (v) => s.editTask({
                      'id': id,
                      'checklist': [
                        {...item, 'done': v}
                      ]
                    })),
          if ((t['reason'] ?? '').isNotEmpty) ...[
            Surface(Text(t['reason']), color: const Color(0xff183c50)),
            const SizedBox(height: 14),
          ],
          FilledButton.icon(
              icon: const Icon(Icons.play_arrow),
              label: const Text('Начать фокус'),
              onPressed: () => openFocus(context, s, t)),
          OutlinedButton.icon(
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Обсудить с драконом'),
              onPressed: () => openChat(context, s, task: t)),
          TextButton(
              onPressed: () => s.toggle(t),
              child: Text(
                  isDone(t) ? 'Вернуть в работу' : 'Отметить выполненной')),
          TextButton(
              onPressed: () => panel(context, TaskEditor(s, task: t)),
              child: const Text('Изменить задачу')),
          TextButton(
              onPressed: () async {
                await s.change({
                  'tasks': [
                    {'id': id, 'plan_on': s.today}
                  ],
                  'profile': {'main_task': id, 'main_day': s.today}
                });
                if (context.mounted) toast(context, 'Главное дело дня выбрано');
              },
              child: const Text('Сделать главным делом дня')),
          if ((t['focus_note'] ?? '').isNotEmpty)
            Surface(Text('Место остановки\n${t['focus_note']}')),
          TextButton(
              onPressed: () async {
                final yes =
                    await confirm(context, 'Удалить задачу?', t['title']);
                if (yes) {
                  await s.change({
                    'remove_tasks': [id]
                  });
                  if (context.mounted) {
                    if (closePanel != null) {
                      closePanel!();
                    } else {
                      Navigator.pop(context);
                    }
                  }
                }
              },
              child: const Text('Удалить задачу',
                  style: TextStyle(color: Colors.redAccent))),
        ]);
        if (closePanel == null) return PageFrame('Задача', body);
        return Surface(
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionTitle('Задача',
              action: IconButton(
                  tooltip: 'Закрыть подробности',
                  onPressed: closePanel,
                  icon: const Icon(Icons.close))),
          body
        ]));
      });
}

Future<bool> confirm(BuildContext c, String title, String body) async =>
    await showDialog<bool>(
        context: c,
        builder: (c) =>
            AlertDialog(title: Text(title), content: Text(body), actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Отмена')),
              FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Подтвердить'))
            ])) ??
    false;

class PageFrame extends StatelessWidget {
  final String title;
  final Widget content;
  const PageFrame(this.title, this.content, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
          child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
              child: Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: content)))));
}

class QuestsPage extends StatelessWidget {
  final CloudStore s;
  const QuestsPage(this.s, {super.key});
  Future<void> create(BuildContext context) async {
    final title =
        await askText(context, 'Создать квест', 'Моя цель', limit: 180);
    if (title == null || !context.mounted) return;
    final id = newId();
    await s.change({
      'quests': [
        {'id': id, 'title': title}
      ]
    });
    if (context.mounted)
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => QuestPage(s, id)));
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SceneHeading(
            'Мои квесты',
            s.quests.isEmpty
                ? 'Первый маршрут начинается с цели'
                : 'Маршрутов: ${s.quests.length}',
            action: IconButton.filled(
                tooltip: 'Создать квест',
                onPressed: () => create(context),
                icon: const Icon(Icons.add))),
        const SizedBox(height: 18),
        if (s.quests.isEmpty)
          Surface(
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.flag_outlined, size: 34, color: blue),
            const SizedBox(height: 12),
            const Text('Какую цель хотите достичь?',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            FilledButton.icon(
                onPressed: () => create(context),
                icon: const Icon(Icons.add),
                label: const Text('Создать первый квест'))
          ])),
        for (final q in s.quests)
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: QuestCard(s, q))
      ]);
}

class QuestCard extends StatelessWidget {
  final CloudStore s;
  final Json q;
  const QuestCard(this.s, this.q, {super.key});
  @override
  Widget build(BuildContext context) {
    final steps = s.steps(q['id']), done = steps.where(isDone).length;
    final todo = steps.where((t) => !isDone(t)).firstOrNull;
    return InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => QuestPage(s, q['id']))),
        child: Surface(
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(
                steps.isNotEmpty && done == steps.length
                    ? Icons.task_alt
                    : Icons.flag_rounded,
                color: steps.isNotEmpty && done == steps.length
                    ? const Color(0xff25806a)
                    : blue),
            const SizedBox(width: 8),
            Expanded(
                child: Text(q['title'],
                    style: const TextStyle(
                        fontSize: 19, fontWeight: FontWeight.bold))),
            const Icon(Icons.chevron_right)
          ]),
          const SizedBox(height: 14),
          LinearProgressIndicator(
              value: steps.isEmpty ? 0 : done / steps.length,
              color: steps.isNotEmpty && done == steps.length
                  ? const Color(0xff25806a)
                  : blue,
              minHeight: 7,
              borderRadius: BorderRadius.circular(8)),
          const SizedBox(height: 9),
          Text(
              steps.isNotEmpty && done == steps.length
                  ? 'Квест пройден · $done из ${steps.length}'
                  : 'Этапы · $done из ${steps.length}',
              style: const TextStyle(color: muted)),
          if (todo != null) ...[
            const Divider(height: 20),
            Text('Следующий шаг · ${todo['minutes']} мин',
                style: const TextStyle(color: muted, fontSize: 12)),
            Text(todo['title'], maxLines: 2, overflow: TextOverflow.ellipsis)
          ]
        ])));
  }
}

class QuestPage extends StatelessWidget {
  final CloudStore s;
  final String id;
  const QuestPage(this.s, this.id, {super.key});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: s,
      builder: (context, _) {
        final quest = findRecord(s.quests, id), steps = s.steps(id);
        if (quest == null)
          return const PageFrame('Квест', Text('Квест недоступен'));
        return PageFrame(
            'Квест',
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SceneHeading(quest['title'],
                  'Пройдено этапов: ${steps.where(isDone).length} из ${steps.length}'),
              const SizedBox(height: 16),
              Wrap(spacing: 8, children: [
                ActionChip(
                    avatar: const Icon(Icons.push_pin_outlined, size: 18),
                    label: Text(s.profile['pinned_quest'] == id
                        ? 'Закреплён в профиле'
                        : 'Закрепить в профиле'),
                    onPressed: () => s.editProfile({
                          'pinned_quest':
                              s.profile['pinned_quest'] == id ? null : id
                        })),
                ActionChip(
                    label: const Text('Спросить дракона'),
                    onPressed: () => openChat(context, s, quest: quest)),
                ActionChip(
                    label: const Text('Участники и прогресс'),
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => SocialPage(s, quest: quest))))
              ]),
              const SizedBox(height: 18),
              if (steps.any((t) => !isDone(t))) ...[
                Builder(builder: (c) {
                  final next = steps.firstWhere((t) => !isDone(t));
                  return Surface(ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.near_me_outlined, color: blue),
                      title: Text(next['title']),
                      subtitle: Text('Следующий шаг · ${next['minutes']} мин'),
                      trailing: const Icon(Icons.play_arrow),
                      onTap: () =>
                          openFocus(c, s, next, minutes: next['minutes'])));
                }),
                const SizedBox(height: 12)
              ],
              Surface(Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionTitle('Этапы',
                        action: Text(
                            '${steps.where(isDone).length} / ${steps.length}')),
                    const SizedBox(height: 8),
                    if (steps.isEmpty)
                      const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text('Добавьте первый шаг к цели.',
                              style: TextStyle(color: muted))),
                    ReorderableListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        buildDefaultDragHandles: false,
                        itemCount: steps.length,
                        onReorder: (a, b) {
                          final reordered = List<Json>.from(steps);
                          if (b > a) b--;
                          reordered.insert(b, reordered.removeAt(a));
                          s.change({
                            'tasks': [
                              for (var i = 0; i < reordered.length; i++)
                                {'id': reordered[i]['id'], 'position': i}
                            ]
                          });
                        },
                        itemBuilder: (c, i) =>
                            Row(key: ValueKey(steps[i]['id']), children: [
                              Expanded(child: TaskRow(s, steps[i])),
                              ReorderableDragStartListener(
                                  index: i,
                                  child: const Padding(
                                      padding: EdgeInsets.all(8),
                                      child: Icon(Icons.drag_handle,
                                          color: muted)))
                            ])),
                    FilledButton.icon(
                        onPressed: () =>
                            panel(context, TaskEditor(s, questId: id)),
                        icon: const Icon(Icons.add),
                        label: const Text('Добавить этап'))
                  ]))
            ]));
      });
}

Future<String?> askText(BuildContext c, String title, String label,
    {String initial = '', int limit = 150}) async {
  var value = initial;
  return showDialog<String>(
      context: c,
      builder: (c) => AlertDialog(
              title: Text(title),
              content: TextFormField(
                  initialValue: initial,
                  autofocus: true,
                  maxLength: limit,
                  onChanged: (v) => value = v,
                  decoration: InputDecoration(labelText: label),
                  onFieldSubmitted: (v) {
                    if (v.trim().isNotEmpty) Navigator.pop(c, v.trim());
                  }),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Отмена')),
                FilledButton(
                    onPressed: () {
                      if (value.trim().isNotEmpty)
                        Navigator.pop(c, value.trim());
                    },
                    child: const Text('Сохранить'))
              ]));
}
