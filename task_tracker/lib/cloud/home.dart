import 'dart:async';
import 'package:flutter/material.dart';
import '../core/auth/auth_storage.dart';
import 'design.dart';
import 'store.dart';
import 'profile.dart';
import 'social.dart';
import 'tasks.dart';
import 'chat.dart';
import 'focus.dart';
import 'reminders.dart';

class CloudHome extends StatefulWidget {
  final VoidCallback logout;
  const CloudHome(this.logout, {super.key});
  @override
  State<CloudHome> createState() => _CloudHomeState();
}

class _CloudHomeState extends State<CloudHome> with WidgetsBindingObserver {
  CloudStore? store;
  String? startupError, lastProblem;
  int observedReward = 0;
  int? previousLevel;
  int page = 1;
  String? section, detailId;
  bool redirecting = false;
  Reminders? reminders;
  static const labels = ['Профиль', 'Задачи', 'Друзья'];
  static const icons = [
    Icons.person_outline,
    Icons.check_circle_outline,
    Icons.people_outline
  ];
  void select(int tab, {String? view}) => setState(() {
        page = tab;
        section = view;
        detailId = null;
      });
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    open();
  }

  Future<void> open() async {
    try {
      final s = await CloudStore.open();
      if (!mounted) {
        s.dispose();
        return;
      }
      store = s;
      reminders = Reminders(s, (title) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) toast(context, 'Напоминание · $title');
        });
      });
      s.addListener(refresh);
      refresh();
    } catch (e) {
      if (mounted) setState(() => startupError = 'Не удалось открыть аккаунт');
    }
  }

  void refresh() {
    if (!mounted) return;
    final s = store!;
    final preferReduced = s.local('pet_reduced') == true;
    if (reducePetMotion.value != preferReduced)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) reducePetMotion.value = preferReduced;
      });
    final level = s.level;
    if (s.rewardEvent != observedReward && s.lastReward > 0) {
      observedReward = s.rewardEvent;
      final evolution =
          previousLevel != null && stageFor(previousLevel!) < s.stage;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
              duration: const Duration(seconds: 3),
              content: Row(children: [
                SizedBox(width: 85, child: RewardDragon(level, s.lastReward)),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(evolution
                        ? 'Новая форма · ${stageNames[s.stage]}'
                        : '+${s.lastReward} XP · Задача выполнена'))
              ])));
      });
    }
    previousLevel = level;
    if (s.expired && !redirecting) {
      redirecting = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await AuthStorage.clear();
        if (mounted) widget.logout();
      });
    }
    if (s.problem != null && s.problem != lastProblem) {
      lastProblem = s.problem;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) toast(context, lastProblem!);
      });
    }
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) store?.sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    store?.removeListener(refresh);
    reminders?.dispose();
    unawaited(Reminders.clear());
    store?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = store;
    if (s == null || !s.ready)
      return Scaffold(
          body: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Brand(),
        const SizedBox(height: 16),
        if (startupError == null && (s == null || s.syncing))
          const CircularProgressIndicator()
        else ...[
          Text(startupError ?? 'Для первого входа подключитесь к серверу.'),
          TextButton(
              onPressed: () {
                if (s != null) {
                  s.sync();
                } else {
                  setState(() => startupError = null);
                  open();
                }
              },
              child: const Text('Повторить')),
          TextButton(
              onPressed: () async {
                await AuthStorage.clear();
                widget.logout();
              },
              child: const Text('Выйти'))
        ]
      ])));
    final wide = MediaQuery.sizeOf(context).width >= 850;
    final side = wide && MediaQuery.sizeOf(context).width >= 1130 && page == 1;
    final detail = side ? findRecord(s.tasks, detailId) : null;
    final active = s.local('focus');
    final focus = active is Map ? findRecord(s.tasks, active['id']) : null;
    void planner(String view) => select(1, view: view);
    void cave() => select(0, view: 'cave');
    Widget content;
    if (page == 2) {
      content = SocialPage(s, embedded: true);
    } else if (section == 'cave') {
      content = CompanionPage(s);
    } else if (page == 0) {
      content = ProfilePage(s, widget.logout,
          onCave: cave, onDay: () => planner('today'));
    } else if (section == 'quests') {
      content = QuestsPage(s);
    } else if (section != null) {
      content = TodayPage(s, () => openChat(context, s),
          key: ValueKey(section),
          initialView: section!,
          onOpenTask: side ? (id) => setState(() => detailId = id) : null);
    } else {
      content = PlannerHub(s, planner, cave);
    }
    final rail =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Brand(),
      const SizedBox(height: 32),
      for (var i = 0; i < labels.length; i++)
        ListTile(
            leading: Icon(icons[i]),
            title: Text(labels[i]),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            selected: page == i,
            selectedTileColor: const Color(0x66438799),
            onTap: () => select(i)),
      const Spacer(),
      ListTile(
          leading: avatar(s.profile, radius: 17),
          title: Text(s.label('name', 'Профиль'),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () => select(0))
    ]);
    return PopScope(
        canPop: section == null,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && section != null) select(page);
        },
        child: Scaffold(
            body: SafeArea(
                child: Row(children: [
              if (wide)
                Padding(
                    padding: const EdgeInsets.all(14),
                    child: SizedBox(
                        width: 180,
                        child:
                            Surface(rail, padding: const EdgeInsets.all(12)))),
              Expanded(
                  child: Column(children: [
                if (s.offline || s.pending.isNotEmpty)
                  ListTile(
                      dense: true,
                      leading: const Icon(Icons.cloud_sync_outlined),
                      title: Text(s.offline
                          ? 'Офлайн · Изменения сохранены'
                          : 'Синхронизация изменений'),
                      trailing: IconButton(
                          icon: const Icon(Icons.refresh), onPressed: s.sync)),
                if (focus != null)
                  ListTile(
                      dense: true,
                      leading: const Icon(Icons.timelapse),
                      title: Text('Фокус · ${focus['title']}'),
                      onTap: () => openFocus(context, s, focus)),
                Expanded(
                    child: RefreshIndicator(
                        onRefresh: s.sync,
                        child: SingleChildScrollView(
                            key: PageStorageKey('night-$page-$section'),
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(wide ? 26 : 16,
                                wide ? 34 : 20, wide ? 26 : 16, 22),
                            child: Center(
                                child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                        maxWidth: side ? 1260 : 760),
                                    child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                              flex: 2,
                                              child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .stretch,
                                                  children: [
                                                    if (section != null)
                                                      Align(
                                                          alignment: Alignment
                                                              .centerLeft,
                                                          child: IconButton.filledTonal(
                                                              tooltip: 'Назад',
                                                              icon: const Icon(
                                                                  Icons
                                                                      .arrow_back_ios_new,
                                                                  size: 19),
                                                              onPressed: () =>
                                                                  select(
                                                                      page))),
                                                    content,
                                                  ])),
                                          if (side) ...[
                                            const SizedBox(width: 24),
                                            Expanded(
                                                child: detail != null
                                                    ? TaskPage(s, detail['id'],
                                                        closePanel: () =>
                                                            setState(() =>
                                                                detailId =
                                                                    null))
                                                    : Surface(Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .stretch,
                                                        children: [
                                                            Habitat(
                                                                level: s.level,
                                                                height: 150,
                                                                cave: true,
                                                                onTap: cave),
                                                            const SizedBox(
                                                                height: 14),
                                                            SectionTitle(s.label(
                                                                'dragon_name',
                                                                'Люми')),
                                                            Text(
                                                                'Уровень ${s.level} · ${s.xp} XP',
                                                                style: const TextStyle(
                                                                    color:
                                                                        gold)),
                                                            const SizedBox(
                                                                height: 14),
                                                            FilledButton.tonalIcon(
                                                                onPressed: () =>
                                                                    openChat(
                                                                        context,
                                                                        s),
                                                                icon: const Icon(
                                                                    Icons
                                                                        .auto_awesome),
                                                                label: const Text(
                                                                    'Спросить дракона')),
                                                            TextButton(
                                                                onPressed: cave,
                                                                child: const Text(
                                                                    'Открыть пещеру'))
                                                          ])))
                                          ]
                                        ])))))),
              ]))
            ])),
            bottomNavigationBar: wide
                ? null
                : SafeArea(
                    top: false,
                    child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                        child: Surface(
                            Row(children: [
                              for (var i = 0; i < labels.length; i++)
                                Expanded(
                                    child: Semantics(
                                        selected: page == i,
                                        child: TextButton(
                                            onPressed: () => select(i),
                                            style: TextButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        vertical: 8),
                                                foregroundColor:
                                                    page == i ? blue : ink,
                                                backgroundColor: page == i
                                                    ? const Color(0x85437a94)
                                                    : Colors.transparent),
                                            child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(icons[i], size: 22),
                                                  Text(labels[i],
                                                      style: const TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w600))
                                                ]))))
                            ]),
                            padding: const EdgeInsets.all(4),
                            radius: 32,
                            blur: true)))));
  }
}

class PlannerHub extends StatelessWidget {
  final CloudStore s;
  final ValueChanged<String> open;
  final VoidCallback cave;
  const PlannerHub(this.s, this.open, this.cave, {super.key});
  @override
  Widget build(BuildContext context) {
    final day = s.tasks.where((t) => t['plan_on'] == s.today);
    final cards = [
      (
        'today',
        'Сегодня',
        '${day.where(isDone).length} из ${day.length} выполнено',
        'sunrise'
      ),
      ('calendar', 'Календарь', 'План на неделю', 'bridge'),
      (
        'later',
        'На потом',
        'Без даты: ${s.tasks.where((t) => t['plan_on'] == null && !isDone(t)).length}',
        'autumn'
      ),
      ('quests', 'Квесты', 'Мои маршруты · ${s.quests.length}', 'race')
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Stack(children: [
        Habitat(level: s.level, side: true, height: 205, onTap: cave),
        const Positioned(
            left: 18,
            top: 26,
            child: IgnorePointer(
                child: Text('Задачи',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 36,
                        shadows: [
                          Shadow(color: Colors.black, blurRadius: 9)
                        ])))),
      ]),
      const SizedBox(height: 12),
      for (final card in cards)
        Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
                button: true,
                child: InkWell(
                    onTap: () => open(card.$1),
                    borderRadius: BorderRadius.circular(20),
                    child: SceneHeading(card.$2, card.$3,
                        asset: 'assets/cloud/${card.$4}.jpg',
                        action: const Icon(Icons.chevron_right,
                            color: Colors.white))))),
      Align(
          alignment: Alignment.centerRight,
          child: FloatingActionButton(
              tooltip: 'Добавить задачу',
              onPressed: () => panel(context, TaskEditor(s, planOn: s.today)),
              child: const Icon(Icons.add))),
    ]);
  }
}

class RewardDragon extends StatefulWidget {
  final int level, xp;
  const RewardDragon(this.level, this.xp, {super.key});
  @override
  State<RewardDragon> createState() => _RewardDragonState();
}

class _RewardDragonState extends State<RewardDragon> {
  int event = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => event++);
    });
  }

  @override
  Widget build(BuildContext context) =>
      Habitat(height: 70, level: widget.level, event: event, bonus: widget.xp);
}
