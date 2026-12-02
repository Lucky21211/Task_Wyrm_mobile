import 'package:flutter/material.dart';
import 'store.dart';
import 'tasks.dart';
import 'profile.dart';
import 'design.dart';

class SocialPage extends StatefulWidget {
  final CloudStore s;
  final Json? quest;
  final bool embedded;
  const SocialPage(this.s, {super.key, this.quest, this.embedded = false});
  @override
  State<SocialPage> createState() => _SocialPageState();
}

class _SocialPageState extends State<SocialPage> {
  List<Json> friends = [],
      invites = [],
      members = [],
      steps = [],
      challenges = [];
  bool loading = true, writing = false;
  String? error;
  CloudStore get s => widget.s;
  String get team => '/workspace/teams/${widget.quest?['id']}';
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final responses = await Future.wait([
        s.request('/friends'),
        s.request('/workspace/invitations'),
        widget.quest != null ? s.request(team) : s.request('/challenges')
      ]);
      if (!mounted) return;
      setState(() {
        friends = records(responses[0]);
        invites = records(responses[1]);
        if (widget.quest != null) {
          members = records(responses[2]['members']);
          steps = records(responses[2]['steps']);
        } else {
          challenges = records(responses[2]);
        }
        error = null;
      });
    } catch (e) {
      if (mounted)
        setState(() => error = e is ApiFailure
            ? e.message
            : 'Для этого раздела нужно подключение к серверу');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> perform(String path, {Json? body}) async {
    if (writing) return;
    setState(() => writing = true);
    try {
      await s.request(path, method: 'POST', body: body);
      await s.sync();
      await load();
    } catch (e) {
      if (mounted)
        toast(context, e is ApiFailure ? e.message : 'Нет соединения');
    } finally {
      if (mounted) setState(() => writing = false);
    }
  }

  Future<void> add() async {
    var value = '';
    final email = await panel<String>(
        context,
        Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle('Добавить друга'),
              const SizedBox(height: 20),
              TextField(
                  autofocus: true,
                  keyboardType: TextInputType.emailAddress,
                  maxLength: 254,
                  onChanged: (v) => value = v.trim(),
                  decoration: const InputDecoration(
                      labelText: 'Email друга',
                      prefixIcon: Icon(Icons.mail_outline))),
              FilledButton(
                  onPressed: () {
                    if (value.isNotEmpty) Navigator.pop(context, value);
                  },
                  child: const Text('Добавить'))
            ]));
    if (email != null) await perform('/friends', body: {'email': email});
  }

  Future<void> invite() async {
    final options =
        friends.where((f) => findRecord(members, f['id']) == null).toList();
    if (options.isEmpty) {
      toast(context,
          'Сначала добавьте друга или дождитесь ответа на приглашение');
      return;
    }
    final id = await panel<String>(
        context,
        Column(children: [
          const SectionTitle('Пригласить в квест'),
          const SizedBox(height: 8),
          const Text(
              'После принятия приглашения друг увидит названия и исполнителей этапов.'),
          for (final f in options)
            ListTile(
                title: Text(f['name']),
                onTap: () => Navigator.pop(context, f['id']))
        ]));
    if (id != null) await perform('$team/invites/$id');
  }

  @override
  Widget build(BuildContext context) {
    final content =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (loading || writing) const LinearProgressIndicator(),
      if (error != null) ...[
        Text(error!),
        TextButton(onPressed: load, child: const Text('Повторить'))
      ],
      if (widget.quest == null) ...[
        SceneHeading('Друзья',
            'Друзья: ${friends.length} · Приглашения: ${invites.length}'),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: add,
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Добавить друга')),
        if (invites.isNotEmpty) ...[
          const SizedBox(height: 16),
          const SectionTitle('Приглашения'),
          for (final i in invites)
            Surface(
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i['title']),
              Text('Пригласил: ${i['owner']}'),
              Wrap(children: [
                TextButton(
                    onPressed: () =>
                        perform('/workspace/teams/${i['id']}/respond/accept'),
                    child: const Text('Принять')),
                TextButton(
                    onPressed: () =>
                        perform('/workspace/teams/${i['id']}/respond/decline'),
                    child: const Text('Отклонить'))
              ])
            ]))
        ],
        const SizedBox(height: 16),
        if (challenges.any((ch) => ch['kind'] == 'weekly_xp'))
          Surface(Column(children: [
            const SectionTitle('Рейтинг недели'),
            for (final r in records(challenges
                    .firstWhere((ch) => ch['kind'] == 'weekly_xp')['standings'])
                .take(3))
              ListTile(
                  title: Text(r['name']),
                  leading: const Icon(Icons.emoji_events_outlined, color: gold),
                  trailing: Text("${r['score']} XP",
                      style: const TextStyle(color: gold)))
          ])),
        const SizedBox(height: 12),
        const SectionTitle('Все друзья'),
        if (friends.isEmpty && !loading)
          const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Пока никого нет в списке.')),
        for (final f in friends)
          ListTile(
              leading: const Icon(Icons.person),
              title: Text(f['name']),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showShared(context, s, f['id'])),
        const SizedBox(height: 16),
        if (challenges.isNotEmpty)
          SceneHeading('Соревнования', 'Открыть все · ${challenges.length}',
              asset: 'assets/cloud/race.jpg',
              action: IconButton(
                  tooltip: 'Открыть все соревнования',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => ChallengeBook(challenges))))),
      ],
      if (widget.quest != null) ...[
        const SectionTitle('Участники'),
        for (final m in members)
          ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(m['name'] ?? 'Участник'),
              subtitle: Text({
                    'owner': 'Автор',
                    'invited': 'Приглашение отправлено',
                    'accepted': 'Участник'
                  }[m['status']] ??
                  '')),
        if (widget.quest?['owner_id'] == s.userId)
          OutlinedButton.icon(
              onPressed: invite,
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Пригласить друга')),
        const SizedBox(height: 16),
        SectionTitle('Общий прогресс',
            action: Text('${steps.where(isDone).length} / ${steps.length}')),
        for (final t in steps)
          ListTile(
              leading: Icon(
                  isDone(t) ? Icons.check_circle : Icons.circle_outlined,
                  color: blue),
              title: Text(t['title']),
              subtitle: Text(
                  findRecord(members, t['assignee'])?['name'] ?? 'Участник'),
              trailing: !isDone(t) &&
                      (t['assignee'] == s.userId ||
                          widget.quest?['owner_id'] == s.userId)
                  ? IconButton(
                      tooltip: 'Назначить исполнителя',
                      icon: const Icon(Icons.manage_accounts_outlined),
                      onPressed: () async {
                        final id = await panel<String>(
                            context,
                            Column(children: [
                              const SectionTitle('Исполнитель'),
                              for (final m in members
                                  .where((m) => m['status'] != 'invited'))
                                ListTile(
                                    title: Text(m['name']),
                                    onTap: () =>
                                        Navigator.pop(context, m['id']))
                            ]));
                        if (id != null)
                          await perform('$team/assign',
                              body: {'task_id': t['id'], 'member_id': id});
                      })
                  : null)
      ]
    ]);
    return widget.embedded
        ? content
        : PageFrame(widget.quest?['title'] ?? 'Друзья', content);
  }
}

class ChallengeBook extends StatelessWidget {
  final List<Json> challenges;
  const ChallengeBook(this.challenges, {super.key});
  @override
  Widget build(BuildContext context) => PageFrame(
      'Соревнования',
      Column(children: [
        const SceneHeading(
            'Соревнования', 'Выполняйте задачи вместе и соревнуйтесь за XP'),
        for (final ch in challenges)
          Padding(
              padding: const EdgeInsets.only(top: 14),
              child: InkWell(
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => PageFrame(
                              'Участники',
                              Column(children: [
                                SceneHeading(ch['title'],
                                    '${ch['participants']} участников · ${ch['subtitle']}'),
                                const SizedBox(height: 14),
                                Surface(Column(children: [
                                  for (final r in records(ch['standings']))
                                    ListTile(
                                        leading: avatar({'avatar': 'dragon'},
                                            radius: 20),
                                        title: Text(r['name']),
                                        subtitle: LinearProgressIndicator(
                                            value: (r['score'] /
                                                    (ch['goal'] as int))
                                                .clamp(0.0, 1.0)),
                                        trailing: Text("${r['score']}",
                                            style:
                                                const TextStyle(color: gold)))
                                ]))
                              ])))),
                  child: SceneHeading(ch['title'],
                      '${ch['status']} · ${ch['participants']} участников',
                      asset: ch['kind'] == 'weekly_xp'
                          ? 'assets/cloud/race.jpg'
                          : mountain,
                      action: const Icon(Icons.chevron_right))))
      ]));
}
