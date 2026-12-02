import 'dart:convert';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'security.dart';
import 'social.dart';
import '../core/api/auth_api.dart';
import 'store.dart';
import 'design.dart';
import 'dragon.dart';
import 'tasks.dart';
import 'chat.dart';

const badgeNames = {
  'first': 'Первый шаг',
  'five': 'Пять побед',
  'quest': 'Первый квест',
  'wings': 'Первые крылья'
};
List<String> earned(CloudStore s) {
  final n = s.tasks.where(isDone).length;
  return [
    if (n > 0) 'first',
    if (n >= 5) 'five',
    if (s.quests.any((q) {
      final t = s.steps(q['id']);
      return t.isNotEmpty && t.every(isDone);
    }))
      'quest',
    if (s.level >= 5) 'wings'
  ];
}

List<Color> colorsFor(String? cover) => switch (cover) {
      'dawn' => [const Color(0xffffe2c9), const Color(0xfffff1f1)],
      'aurora' => [const Color(0xffc6eee3), const Color(0xffe0e3ff)],
      _ => [const Color(0xffbfdfff), const Color(0xffe9f3ff)]
    };

class CompanionPage extends StatefulWidget {
  final CloudStore s;
  const CompanionPage(this.s, {super.key});
  @override
  State<CompanionPage> createState() => _CompanionPageState();
}

class _CompanionPageState extends State<CompanionPage> {
  bool inCave = false;
  int wave = 0;
  void feedback() {
    if (widget.s.local('pet_sound') == true)
      SystemSound.play(SystemSoundType.click);
    if (widget.s.local('pet_haptic') == true) HapticFeedback.selectionClick();
  }

  Future<void> rest() async {
    final sleeping = widget.s.local('dragon_rest') == true;
    await widget.s.setLocal('dragon_rest', !sleeping);
    if (mounted) {
      if (sleeping) {
        interact(DragonAction.wake);
      } else {
        feedback();
        setState(() => reaction = 'Дракон свернулся в гнезде.');
      }
    }
  }

  void trophies() {
    final items = records(widget.s.local('quest_trophies'));
    panel(
        context,
        Column(mainAxisSize: MainAxisSize.min, children: [
          const SectionTitle('Полка трофеев'),
          if (items.isEmpty)
            const Text('Здесь появится кристалл за первый завершённый квест.'),
          for (final t in items)
            ListTile(
                leading: const Icon(Icons.diamond, color: gold),
                title: Text(t['title']),
                subtitle: Text(readableDay(t['date'])))
        ]));
  }

  DragonAction motion = DragonAction.greet;
  String? reaction;
  void interact(DragonAction next) {
    final name = widget.s.label('dragon_name', 'Люми');
    feedback();
    if (next == DragonAction.greet && widget.s.local('dragon_rest') == true) {
      widget.s.setLocal('dragon_rest', false);
      next = DragonAction.wake;
    }
    setState(() {
      motion = next;
      wave++;
      reaction = next == DragonAction.pet
          ? '$name прикрывает глаза и тянется к ладони.'
          : next == DragonAction.wake
              ? '$name просыпается и потягивается.'
              : '$name поворачивает голову на ваш голос.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, name = s.label('dragon_name', 'Люми');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(inCave ? 'Пещера' : 'Мой дракон',
          action: IconButton(
              tooltip: 'Настройки реакций',
              icon: const Icon(Icons.tune),
              onPressed: () => panel(
                  context,
                  StatefulBuilder(
                      builder: (c, refresh) =>
                          Column(mainAxisSize: MainAxisSize.min, children: [
                            for (final opt in const {
                              'pet_sound': 'Звук касаний',
                              'pet_haptic': 'Вибрация',
                              'pet_reduced': 'Уменьшить движение'
                            }.entries)
                              SwitchListTile(
                                  title: Text(opt.value),
                                  value: s.local(opt.key) == true,
                                  onChanged: (v) async {
                                    await s.setLocal(opt.key, v);
                                    if (c.mounted) refresh(() {});
                                  })
                          ]))))),
      const SizedBox(height: 12),
      Stack(children: [
        MediaQuery(
            data: MediaQuery.of(context).copyWith(
                disableAnimations: MediaQuery.disableAnimationsOf(context) ||
                    s.local('pet_reduced') == true),
            child: Habitat(
                level: s.level,
                name: name,
                height: MediaQuery.sizeOf(context).width < 500 ? 260 : 340,
                cave: inCave,
                light: s.label('cave_light', 'dawn'),
                resting: s.local('dragon_rest') == true ||
                    (s.local('focus') as Map?)?['started'] != null,
                event: wave,
                motion: motion,
                onTap: () => interact(DragonAction.greet),
                onPet: () => interact(DragonAction.pet))),
        if (inCave)
          Positioned(
              left: 8,
              bottom: 12,
              child: IconButton.filledTonal(
                  tooltip: 'Гнездо',
                  icon: const Icon(Icons.bedtime_outlined),
                  onPressed: rest)),
        if (inCave)
          Positioned(
              right: 8,
              bottom: 12,
              child: IconButton.filledTonal(
                  tooltip: 'Полка трофеев',
                  icon: const Icon(Icons.emoji_events_outlined),
                  onPressed: trophies)),
        if (inCave)
          Positioned(
              top: 85,
              right: 8,
              child: IconButton.filledTonal(
                  tooltip: 'Освещение пещеры',
                  icon: const Icon(Icons.tungsten_outlined),
                  onPressed: () => panel(
                      context,
                      Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SectionTitle('Освещение пещеры'),
                            const SizedBox(height: 12),
                            for (final lamp in const {
                              'dawn': 'Рассвет',
                              'crystal': 'Сияние кристаллов',
                              'ember': 'Тёплые угли'
                            }.entries)
                              ListTile(
                                  title: Text(lamp.value),
                                  trailing: s.profile['cave_light'] == lamp.key
                                      ? const Icon(Icons.check)
                                      : null,
                                  onTap: () {
                                    s.editProfile({'cave_light': lamp.key});
                                    Navigator.pop(context);
                                  })
                          ]))))
      ]),
      const SizedBox(height: 10),
      FilledButton.tonalIcon(
          onPressed: () => setState(() => inCave = !inCave),
          icon: Icon(inCave ? Icons.landscape : Icons.diamond_outlined),
          label: Text(inCave ? 'Выйти из пещеры' : 'Войти в пещеру')),
      if (inCave)
        Wrap(spacing: 7, runSpacing: 5, children: [
          ActionChip(
              avatar: const Icon(Icons.front_hand_outlined, size: 17),
              label: const Text('Погладить'),
              onPressed: () => interact(DragonAction.pet)),
          ActionChip(
              avatar: const Icon(Icons.waving_hand_outlined, size: 17),
              label: const Text('Позвать'),
              onPressed: () => interact(DragonAction.greet)),
          ActionChip(
              avatar: const Icon(Icons.bedtime_outlined, size: 17),
              label: Text(s.local('dragon_rest') == true
                  ? 'Разбудить'
                  : 'Дать отдохнуть'),
              onPressed: rest)
        ]),
      if (reaction != null)
        Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
                liveRegion: true,
                child: Text(reaction!, style: const TextStyle(color: muted)))),
      const SizedBox(height: 14),
      Surface(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionTitle('Уровень ${s.level}'),
        Text('${stageNames[s.stage]} · Уровень ${s.level}',
            style: const TextStyle(color: muted)),
        const SizedBox(height: 14),
        LinearProgressIndicator(
            value: (s.xp % 100) / 100,
            color: gold,
            minHeight: 8,
            borderRadius: BorderRadius.circular(20)),
        const SizedBox(height: 7),
        Text('${s.xp % 100} / 100 XP до уровня ${s.level + 1}'),
        const SizedBox(height: 18),
        Row(children: [
          for (var i = 0; i < 4; i++)
            Expanded(
                child: Column(children: [
              Opacity(
                  opacity: i <= s.stage ? 1 : .36,
                  child: Image.asset('assets/cloud/dragon$i.png',
                      height: 56, fit: BoxFit.contain)),
              Text('Ур. ${levels[i]}',
                  style: TextStyle(
                      color: s.stage == i ? blue : muted,
                      fontWeight: FontWeight.w600))
            ]))
        ])
      ])),
      const SizedBox(height: 14),
      FilledButton.icon(
          onPressed: () => openChat(context, s),
          icon: const Icon(Icons.auto_awesome),
          label: Text('Поговорить с $name')),
      const SizedBox(height: 18),
      SectionTitle('Полка достижений'),
      const SizedBox(height: 10),
      if (earned(s).isEmpty)
        const Surface(Text(
            'Завершите первую задачу, чтобы получить первую звезду.',
            style: TextStyle(color: muted))),
      for (final badge in earned(s))
        ListTile(
            leading: const Icon(Icons.stars_rounded, color: blue),
            title: Text(badgeNames[badge]!),
            onTap: () {
              final first = s.tasks.where(isDone).toList()
                ..sort((a, b) => (a['completed_at'] ?? '')
                    .toString()
                    .compareTo((b['completed_at'] ?? '').toString()));
              final quest = s.quests
                  .where((q) =>
                      s.steps(q['id']).isNotEmpty &&
                      s.steps(q['id']).every(isDone))
                  .firstOrNull;
              if (badge == 'quest' && quest != null) {
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => QuestPage(s, quest['id'])));
              } else if (first.isNotEmpty) {
                final idx = badge == 'five' && first.length >= 5 ? 4 : 0;
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => TaskPage(s, first[idx]['id'])));
              }
            })
    ]);
  }
}

class ProfilePage extends StatelessWidget {
  final CloudStore s;
  final VoidCallback onLogout;
  final VoidCallback? onCave, onDay;
  const ProfilePage(this.s, this.onLogout,
      {super.key, this.onCave, this.onDay});
  @override
  Widget build(BuildContext context) {
    final p = s.profile,
        pinned = findRecord(s.quests, p['pinned_quest']),
        completed = s.tasks.where(isDone).toList()
          ..sort((a, b) => (b['completed_at'] ?? '')
              .toString()
              .compareTo((a['completed_at'] ?? '').toString()));
    final featured = (p['badges'] as List? ?? []).where(earned(s).contains);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle('Мой профиль',
          action: IconButton.filledTonal(
              tooltip: 'Редактировать профиль',
              icon: const Icon(Icons.tune),
              onPressed: () => panel(context, ProfileEditor(s)))),
      const SizedBox(height: 16),
      ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(children: [
            Positioned.fill(
                child: Image.asset(
                    switch (p['cover']) {
                      'dawn' => 'assets/cloud/route.jpg',
                      'aurora' => 'assets/cloud/cave.jpg',
                      _ => mountain
                    },
                    fit: BoxFit.cover)),
            const Positioned.fill(
                child: DecoratedBox(
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.bottomLeft,
                            end: Alignment.topRight,
                            colors: [
                  Color(0xeb182e4b),
                  Color(0x5c253a53),
                  Color(0x05253a53)
                ])))),
            Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            avatar(p, radius: 28),
                            Image.asset('assets/cloud/dragon${s.stage}.png',
                                height: 86, width: 98)
                          ]),
                      Text(p['name'] ?? '',
                          style: Theme.of(context)
                              .textTheme
                              .headlineLarge
                              ?.copyWith(color: Colors.white)),
                      if ((p['bio'] ?? '').isNotEmpty)
                        Text(p['bio'],
                            style: const TextStyle(color: Colors.white)),
                      const SizedBox(height: 5),
                      Text(
                          '${s.label('dragon_name', 'Люми')} · Ур. ${s.level} · ${s.xp} XP',
                          style: const TextStyle(color: Colors.white)),
                      if (featured.isNotEmpty)
                        Wrap(
                            spacing: 5,
                            children: featured
                                .map((v) => Chip(label: Text(badgeNames[v]!)))
                                .toList())
                    ]))
          ])),
      const SizedBox(height: 17),
      Surface(Column(children: [
        ListTile(
            leading: const Icon(Icons.check_circle_outline, color: blue),
            title: const Text('Мои задачи'),
            subtitle: Text(
                'Сегодня выполнено: ${s.tasks.where((t) => t['plan_on'] == s.today && isDone(t)).length}'),
            onTap: onDay),
        ListTile(
            leading: const Icon(Icons.diamond_outlined, color: gold),
            title: const Text('Мой дракон'),
            subtitle: const Text('Пещера и развитие'),
            onTap: onCave),
        ListTile(
            leading: const Icon(Icons.auto_awesome, color: blue),
            title: const Text('Поговорить с драконом'),
            onTap: () => openChat(context, s))
      ])),
      const SizedBox(height: 16),
      SectionTitle('Мои задачи',
          action: IconButton.filledTonal(
              icon: const Icon(Icons.add),
              tooltip: 'Добавить задачу',
              onPressed: () => panel(context, TaskEditor(s, planOn: s.today)))),
      if (!s.tasks.any((t) => t['plan_on'] == s.today))
        const Text('На сегодня пока нет задач'),
      for (final t in s.tasks.where((t) => t['plan_on'] == s.today).take(4))
        TaskRow(s, t),
      const SizedBox(height: 16),
      const SectionTitle('Моя цель сейчас'),
      const SizedBox(height: 10),
      if (pinned != null)
        QuestCard(s, pinned)
      else
        Surface(ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.push_pin_outlined, color: blue),
            title: const Text('Закрепить личный квест'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => panel(context, ProfileEditor(s)))),
      const SizedBox(height: 18),
      const SectionTitle('За последние 7 дней'),
      const SizedBox(height: 10),
      ActivityWeek(s),
      const SizedBox(height: 18),
      const SectionTitle('История прогресса'),
      const SizedBox(height: 8),
      if (completed.isEmpty)
        const Surface(Text('Первая выполненная задача откроет историю.',
            style: TextStyle(color: muted))),
      for (final t in completed.take(6))
        ListTile(
            leading: const Icon(Icons.check_circle_outline, color: blue),
            title: Text(t['title']),
            subtitle: Text(readableDay(t['completed_at'])),
            trailing: Text(reward(t) > 0 ? '+${reward(t)} XP' : 'Оценка…'),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => TaskPage(s, t['id'])))),
      const Divider(),
      ListTile(
          leading: const Icon(Icons.visibility_outlined),
          title: const Text('Как видят друзья'),
          onTap: () => showShared(context, s, s.userId)),
      ListTile(
          leading: const Icon(Icons.people_outline),
          title: const Text('Друзья и челленджи'),
          onTap: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => SocialPage(s)))),
      ListTile(
          leading: const Icon(Icons.badge_outlined),
          title: const Text('Управление аккаунтом'),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => AccountTools(s, onLogout)))),
      ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Выйти'),
          onTap: () async {
            await AuthApi.logout();
            onLogout();
          })
    ]);
  }
}

class ActivityWeek extends StatelessWidget {
  final CloudStore s;
  const ActivityWeek(this.s, {super.key});
  @override
  Widget build(BuildContext context) {
    final now = s.now;
    final today = DateTime.utc(now.year, now.month, now.day);
    final counts = <String, int>{};
    for (final task in s.tasks.where(isDone)) {
      final stamp = DateTime.tryParse(task['completed_at'] ?? '');
      if (stamp == null) continue;
      final day = dayKey(s.inProfileZone(stamp));
      counts[day] = (counts[day] ?? 0) + 1;
    }
    final days = [
      for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))
    ];
    final peak = days.fold<int>(
        1, (n, d) => (counts[dayKey(d)] ?? 0) > n ? counts[dayKey(d)]! : n);
    return Surface(Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final day in days)
        Expanded(
            child: Column(children: [
          Text('${counts[dayKey(day)] ?? 0}',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Container(
              width: 17,
              height: 4 + 30 * (counts[dayKey(day)] ?? 0) / peak,
              decoration: BoxDecoration(
                  color: day == today ? blue : const Color(0xff84b6cc),
                  borderRadius: BorderRadius.circular(5))),
          const SizedBox(height: 5),
          Text(
              const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][day.weekday - 1],
              style: const TextStyle(color: muted))
        ]))
    ]));
  }
}

Future<void> showShared(BuildContext c, CloudStore s, String id) async {
  try {
    final p =
        Map<String, dynamic>.from(await s.request('/workspace/profiles/$id'));
    if (!c.mounted) return;
    final xp = p['xp'] as int?;
    await Navigator.push(
        c,
        MaterialPageRoute(
            builder: (_) => PageFrame(
                id == s.userId ? 'Мой публичный профиль' : 'Профиль друга',
                Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Habitat(
                          name: p['dragon_name'],
                          level: xp == null ? 1 : 1 + xp ~/ 100,
                          height: 240),
                      const SizedBox(height: 12),
                      Surface(ListTile(
                          leading: avatar(p, radius: 28),
                          title: Text(p['name']),
                          subtitle: xp == null
                              ? null
                              : Text('Уровень ${1 + xp ~/ 100} · $xp XP',
                                  style: const TextStyle(color: gold)))),
                      if ((p['bio'] ?? '').isNotEmpty)
                        Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(p['bio'])),
                      if (xp != null)
                        ListTile(
                            leading: const Icon(Icons.task_alt, color: blue),
                            title: const Text('Выполнено задач'),
                            trailing: Text("${p['completed']}")),
                      if (p['goal'] != null) Surface(Text(p['goal'])),
                      Wrap(spacing: 6, children: [
                        for (final b in p['badges'] ?? [])
                          Chip(label: Text(badgeNames[b] ?? b))
                      ])
                    ]))));
  } catch (e) {
    if (c.mounted)
      toast(
          c,
          e is ApiFailure
              ? e.message
              : 'Профиль доступен при подключении к серверу');
  }
}

class FriendProfiles extends StatefulWidget {
  final CloudStore s;
  const FriendProfiles(this.s, {super.key});
  @override
  State<FriendProfiles> createState() => _FriendProfilesState();
}

class _FriendProfilesState extends State<FriendProfiles> {
  late final future = widget.s.request('/friends');
  @override
  Widget build(BuildContext context) => PageFrame(
      'Профили друзей',
      FutureBuilder(
          future: future,
          builder: (c, snap) {
            if (snap.hasError) return const Text('Не удалось загрузить друзей');
            if (!snap.hasData) return const LinearProgressIndicator();
            final friends = records(snap.data);
            if (friends.isEmpty)
              return const Text(
                  'Добавьте друга в разделе «Друзья и челленджи».');
            return Column(children: [
              for (final f in friends)
                ListTile(
                    title: Text(f['name']),
                    leading: const Icon(Icons.person_outline),
                    onTap: () => showShared(context, widget.s, f['id']))
            ]);
          }));
}

class ProfileEditor extends StatefulWidget {
  final CloudStore s;
  const ProfileEditor(this.s, {super.key});
  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  late final Json original = widget.s.profile,
      draft = jsonDecode(jsonEncode(original));
  bool busy = false;
  String? error;
  Future<void> photo() async {
    const images = XTypeGroup(
        label: 'Изображения',
        extensions: ['png', 'jpg', 'jpeg'],
        mimeTypes: ['image/png', 'image/jpeg'],
        uniformTypeIdentifiers: ['public.png', 'public.jpeg']);
    try {
      final f = await openFile(acceptedTypeGroups: [images]);
      if (f == null) return;
      if (await f.length() > 12 * 1024 * 1024)
        throw Exception('Выберите изображение меньше 12 МБ');
      final codec = await ui.instantiateImageCodec(await f.readAsBytes(),
          targetWidth: 176, allowUpscaling: false);
      final frame = await codec.getNextFrame();
      final bytes =
          await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      codec.dispose();
      if (bytes == null || bytes.lengthInBytes > 262144)
        throw Exception('Выберите квадратное фото меньшего размера');
      if (mounted)
        setState(() => draft['avatar'] =
            'data:image/png;base64,${base64Encode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes))}');
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Widget field(String key, String label, int limit) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
          initialValue: draft[key]?.toString(),
          maxLength: limit,
          onChanged: (v) => draft[key] = v.trim(),
          decoration: InputDecoration(labelText: label, counterText: '')));
  Widget select(String key, String label, List<String> values) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DropdownButtonFormField<String>(
          initialValue: draft[key],
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: values
              .map((v) => DropdownMenuItem(value: v, child: Text(v)))
              .toList(),
          onChanged: (v) => setState(() => draft[key] = v)));
  Future<void> save() async {
    if (busy) return;
    if ((draft['name'] ?? '').isEmpty || (draft['dragon_name'] ?? '').isEmpty) {
      setState(() => error = 'Укажите имя пользователя и дракона');
      return;
    }
    setState(() => busy = true);
    final diff = Map<String, dynamic>.from(draft)
      ..removeWhere((k, v) => jsonEncode(original[k]) == jsonEncode(v));
    if (diff.isNotEmpty) await widget.s.editProfile(diff);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final badges = List<String>.from(draft['badges'] ?? []),
        memories = List<String>.from(draft['memories'] ?? []);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionTitle('Личный профиль'),
      const SizedBox(height: 16),
      Row(children: [
        avatar(draft),
        const SizedBox(width: 8),
        Expanded(
            child: Wrap(spacing: 4, children: [
          for (final a in ['cloud', 'moon', 'star', 'dragon'])
            IconButton(
                tooltip: 'Аватар $a',
                onPressed: () => setState(() => draft['avatar'] = a),
                icon: avatar({'avatar': a}, radius: 13))
        ])),
        IconButton(
            tooltip: 'Фото из галереи',
            onPressed: photo,
            icon: const Icon(Icons.add_photo_alternate_outlined))
      ]),
      const SizedBox(height: 12),
      field('name', 'Имя', 80),
      field('bio', 'О себе', 150),
      field('dragon_name', 'Имя дракона', 35),
      Wrap(spacing: 6, children: [
        for (final e
            in {'sky': 'Небо', 'dawn': 'Рассвет', 'aurora': 'Сияние'}.entries)
          ChoiceChip(
              label: Text(e.value),
              selected: draft['cover'] == e.key,
              onSelected: (_) => setState(() => draft['cover'] = e.key))
      ]),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue:
              findRecord(widget.s.quests, draft['pinned_quest'])?['id'] ?? '',
          decoration: const InputDecoration(labelText: 'Моя цель сейчас'),
          items: [
            const DropdownMenuItem(
                value: '', child: Text('Без закреплённой цели')),
            ...widget.s.quests.map((q) => DropdownMenuItem(
                value: q['id'] as String,
                child: Text(q['title'], overflow: TextOverflow.ellipsis)))
          ],
          onChanged: (v) =>
              setState(() => draft['pinned_quest'] = v == '' ? null : v)),
      const SizedBox(height: 14),
      const Text('Витрина достижений'),
      Wrap(spacing: 6, children: [
        for (final b in badgeNames.entries)
          FilterChip(
              label: Text(b.value),
              selected: badges.contains(b.key),
              onSelected: earned(widget.s).contains(b.key)
                  ? (v) {
                      if (v && badges.length < 3) badges.add(b.key);
                      if (!v) badges.remove(b.key);
                      setState(() => draft['badges'] = badges);
                    }
                  : null)
      ]),
      const Divider(),
      select(
          'tone', 'Стиль общения', ['Спокойный', 'Краткий', 'Подбадривающий']),
      select('planning_time', 'Время для дел',
          ['Любое время', 'Утро', 'День', 'Вечер']),
      select(
          'timezone',
          'Часовой пояс',
          {
            draft['timezone'] as String? ?? 'Europe/Moscow',
            'Europe/Moscow',
            'Europe/Kaliningrad',
            'Asia/Yekaterinburg',
            'Asia/Novosibirsk',
            'Asia/Vladivostok',
            'Europe/London',
            'Europe/Berlin',
            'America/New_York',
            'UTC'
          }.toList()),
      DropdownButtonFormField<int>(
          initialValue: draft['focus_minutes'] ?? 25,
          decoration: const InputDecoration(labelText: 'Фокус-сессия'),
          items: ({10, 15, 25, 45, 60, (draft['focus_minutes'] ?? 25) as int}
                  .toList()
                ..sort())
              .map((n) => DropdownMenuItem(value: n, child: Text('$n мин')))
              .toList(),
          onChanged: (v) => setState(() => draft['focus_minutes'] = v)),
      const SizedBox(height: 12),
      SectionTitle('Память дракона',
          action: IconButton(
              tooltip: 'Добавить предпочтение',
              icon: const Icon(Icons.add),
              onPressed: memories.length >= 20
                  ? null
                  : () async {
                      final v = await askText(context, 'Запомнить предпочтение',
                          'Что учитывать в разговоре?');
                      if (v != null && mounted)
                        setState(() => draft['memories'] = [...memories, v]);
                    })),
      for (var i = 0; i < memories.length; i++)
        ListTile(
            title: Text(memories[i]),
            onTap: () async {
              final v = await askText(
                  context, 'Изменить предпочтение', 'Предпочтение',
                  initial: memories[i]);
              if (v != null && mounted) {
                memories[i] = v;
                setState(() => draft['memories'] = memories);
              }
            },
            trailing: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () {
                  memories.removeAt(i);
                  setState(() => draft['memories'] = memories);
                })),
      const Divider(),
      const SectionTitle('Видимость для друзей'),
      for (final e in {
        'quiet_from': 'Тихие часы с',
        'quiet_until': 'Тихие часы до'
      }.entries)
        DropdownButtonFormField<int>(
            initialValue: draft[e.key] ?? (e.key == 'quiet_from' ? 22 : 8),
            decoration: InputDecoration(labelText: e.value),
            items: [
              for (int h = 0; h < 24; h++)
                DropdownMenuItem(
                    value: h, child: Text('${h.toString().padLeft(2, '0')}:00'))
            ],
            onChanged: (v) => setState(() => draft[e.key] = v)),
      for (final e in {
        'share_goal': 'Закреплённая цель',
        'share_stats': 'Статистика',
        'share_badges': 'Витрина достижений'
      }.entries)
        SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(e.value),
            value: draft[e.key] == true,
            onChanged: (v) => setState(() => draft[e.key] = v)),
      if (error != null)
        Text(error!, style: const TextStyle(color: Colors.red)),
      FilledButton(
          onPressed: busy ? null : save, child: const Text('Сохранить профиль'))
    ]);
  }
}
