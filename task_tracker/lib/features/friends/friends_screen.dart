import 'package:flutter/material.dart';
import 'package:task_tracker/core/api/api_exceptions.dart';
import 'package:task_tracker/core/api/challenges_api.dart';
import 'package:task_tracker/core/api/friends_api.dart';
import 'package:task_tracker/features/friends/models/challenge_model.dart';
import 'package:task_tracker/features/friends/models/friend_model.dart';
import 'package:task_tracker/main.dart';
import 'dart:ui' as ui;

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  List<FriendModel> _friends = [];
  List<ChallengeModel> _challenges = [];
  bool _isLoading = true;

  static const Duration _animDuration = Duration(milliseconds: 220);
  static const double _bottomBarReserve = 112;
  static const double _fabLift = 104;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  List<FriendModel> get _sortedFriends {
    final sorted = [..._friends];
    sorted.sort((a, b) => b.points.compareTo(a.points));
    return sorted;
  }

  double _bottomContentPadding(BuildContext context) {
    final safeBottom = MediaQuery.of(context).viewPadding.bottom;
    return safeBottom + _bottomBarReserve;
  }

  double _fabBottomPadding(BuildContext context) {
    final safeBottom = MediaQuery.of(context).viewPadding.bottom;
    return safeBottom + _fabLift;
  }

  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final results = await Future.wait<dynamic>([
        FriendsApi.getFriends(),
        ChallengesApi.getChallenges(),
      ]);

      if (!mounted) return;

      setState(() {
        _friends = results[0] as List<FriendModel>;
        _challenges = results[1] as List<ChallengeModel>;
        _isLoading = false;
      });
    } on UnauthorizedException {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      await AppSession.handleUnauthorized();
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showError(e.message);
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showError('Не удалось загрузить друзей и соревнования');
    }
  }

  Future<void> _openAddFriendSheet() async {
    final emailController = TextEditingController();

    final createdFriend = await showModalBottomSheet<FriendModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        bool isSaving = false;

        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> submit() async {
              final email = emailController.text.trim();

              if (email.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Введите email друга'),
                  ),
                );
                return;
              }

              setModalState(() {
                isSaving = true;
              });

              try {
                final friend = await FriendsApi.addFriend(email: email);

                if (!mounted) return;
                Navigator.of(context).pop(friend);
              } on UnauthorizedException {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
                await AppSession.handleUnauthorized();
              } on ApiException catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(e.message)),
                );
              } catch (_) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Не удалось добавить друга'),
                  ),
                );
              } finally {
                if (context.mounted) {
                  setModalState(() {
                    isSaving = false;
                  });
                }
              }
            }

            return AnimatedPadding(
              duration: _animDuration,
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1C28),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.06),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Добавить друга',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Добавление идет через backend по email пользователя.',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade400,
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Email друга',
                        labelStyle: TextStyle(color: Colors.grey.shade400),
                        filled: true,
                        fillColor: const Color(0xFF11121A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: (_) {
                        if (!isSaving) submit();
                      },
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: isSaving ? null : submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF6C5CE7),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: isSaving
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Добавить'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (createdFriend != null) {
      await _loadData();

      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('${createdFriend.name} добавлен в друзья'),
          ),
        );
    }
  }

  void _openFriendProfile(FriendModel friend, int place) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _FriendProfileScreen(
          friend: friend,
          place: place,
        ),
      ),
    );
  }

  void _openChallenges() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ChallengesScreen(
          challenges: _challenges,
          friends: _sortedFriends,
        ),
      ),
    );
  }

  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
      );
  }

  Color _getChallengeAccent(String kind) {
    switch (kind) {
      case 'streak':
        return const Color(0xFFFFA94D);
      case 'weekly_tasks':
      default:
        return const Color(0xFF6C5CE7);
    }
  }

  IconData _getChallengeIcon(String kind) {
    switch (kind) {
      case 'streak':
        return Icons.local_fire_department_rounded;
      case 'weekly_tasks':
      default:
        return Icons.emoji_events_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sortedFriends = _sortedFriends;
    final leaders = sortedFriends.take(3).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF11121A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF11121A),
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Друзья',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 22,
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: _fabBottomPadding(context)),
        child: _GlassAddFriendButton(
          onTap: _openAddFriendSheet,
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF11121A),
              Color(0xFF171925),
              Color(0xFF11121A),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          top: false,
          bottom: false,
          child: AnimatedSwitcher(
            duration: _animDuration,
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeOutCubic,
            child: _isLoading
                ? const Center(
                    key: ValueKey('loading'),
                    child: CircularProgressIndicator(),
                  )
                : RefreshIndicator(
                    key: const ValueKey('content'),
                    onRefresh: _loadData,
                    child: ListView(
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        _bottomContentPadding(context),
                      ),
                      children: [
                        _buildHeaderCard(
                          friendsCount: sortedFriends.length,
                          challengesCount: _challenges.length,
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Лидерборд недели',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (leaders.isEmpty)
                          _buildEmptyFriendsCard()
                        else
                          Row(
                            children: List.generate(leaders.length, (index) {
                              final friend = leaders[index];
                              final place = index + 1;

                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: index == leaders.length - 1 ? 0 : 10,
                                  ),
                                  child: GestureDetector(
                                    onTap: () => _openFriendProfile(friend, place),
                                    child: _buildTopLeaderCard(friend, place),
                                  ),
                                ),
                              );
                            }),
                          ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Соревнования',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _openChallenges,
                              child: const Text('Открыть все'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (_challenges.isEmpty)
                          _buildEmptyChallengesCard()
                        else
                          ..._challenges.map(
                            (challenge) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: GestureDetector(
                                onTap: _openChallenges,
                                child: _buildChallengeCard(challenge),
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        const Text(
                          'Все друзья',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (sortedFriends.isEmpty)
                          _buildEmptyFriendsCard()
                        else
                          ...List.generate(sortedFriends.length, (index) {
                            final friend = sortedFriends[index];
                            final place = index + 1;

                            return GestureDetector(
                              onTap: () => _openFriendProfile(friend, place),
                              child: _buildFriendCard(friend, place),
                            );
                          }),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyFriendsCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C28),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withOpacity(0.06),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: const Color(0xFF6C5CE7).withOpacity(0.14),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(
              Icons.group_outlined,
              size: 38,
              color: Color(0xFFB7AFFF),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Друзей пока нет',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Добавь друга по email, и здесь появится рейтинг.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: Colors.grey.shade400,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _openAddFriendSheet,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Добавить друга'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF6C5CE7),
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 14,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyChallengesCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C28),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withOpacity(0.06),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: const Color(0xFFFFA94D).withOpacity(0.14),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(
              Icons.emoji_events_outlined,
              size: 38,
              color: Color(0xFFFFA94D),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Соревнований пока нет',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Сначала добавь друзей — тогда соревнования появятся автоматически.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: Colors.grey.shade400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCard({
    required int friendsCount,
    required int challengesCount,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          colors: [
            Color(0xFF6C5CE7),
            Color(0xFF8E7CFF),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x336C5CE7),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.groups_rounded,
                color: Colors.white,
                size: 26,
              ),
              SizedBox(width: 10),
              Text(
                'Социальный рейтинг',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Друзья и соревнования уже грузятся с backend.',
            style: TextStyle(
              fontSize: 14,
              height: 1.35,
              color: Color(0xFFEDEBFF),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _HeaderStatBox(
                  title: 'Друзей',
                  value: '$friendsCount',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _HeaderStatBox(
                  title: 'Челленджей',
                  value: '$challengesCount',
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: _HeaderStatBox(
                  title: 'Топ',
                  value: '3',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTopLeaderCard(FriendModel friend, int place) {
    final accent = _getPlaceColor(place);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C28),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withOpacity(0.06),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                '$place',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            friend.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${friend.points} XP',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade400,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: accent.withOpacity(0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '${friend.completedTasks} задач',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChallengeCard(ChallengeModel challenge) {
    final accent = _getChallengeAccent(challenge.kind);
    final icon = _getChallengeIcon(challenge.kind);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C28),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withOpacity(0.06),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.14),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              icon,
              color: accent,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  challenge.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  challenge.subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade400,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: challenge.progress),
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, child) {
                      return LinearProgressIndicator(
                        value: value,
                        minHeight: 7,
                        backgroundColor: Colors.white.withOpacity(0.08),
                        valueColor: AlwaysStoppedAnimation(accent),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              challenge.status,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFriendCard(FriendModel friend, int place) {
    final accent = _getPlaceColor(place);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C28),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withOpacity(0.06),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 5,
              height: 66,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            const SizedBox(width: 14),
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: accent.withOpacity(0.14),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Center(
                child: Text(
                  friend.name.isNotEmpty ? friend.name[0].toUpperCase() : '?',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          friend.name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '#$place',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${friend.points} XP • ${friend.completedTasks} задач • Уровень ${friend.level}',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white70,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getPlaceColor(int place) {
    switch (place) {
      case 1:
        return const Color(0xFFFFC94D);
      case 2:
        return const Color(0xFF8E9AAF);
      case 3:
        return const Color(0xFFFF9F6E);
      default:
        return const Color(0xFF6C5CE7);
    }
  }
}

class _FriendProfileScreen extends StatelessWidget {
  final FriendModel friend;
  final int place;

  const _FriendProfileScreen({
    required this.friend,
    required this.place,
  });

  @override
  Widget build(BuildContext context) {
    final accent = _getPlaceColor(place);

    return Scaffold(
      backgroundColor: const Color(0xFF11121A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF11121A),
        elevation: 0,
        title: Text(friend.name),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF11121A),
              Color(0xFF171925),
              Color(0xFF11121A),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: LinearGradient(
                  colors: [
                    accent,
                    accent.withOpacity(0.75),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                children: [
                  Container(
                    width: 82,
                    height: 82,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Center(
                      child: Text(
                        friend.name.isNotEmpty
                            ? friend.name[0].toUpperCase()
                            : '?',
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    friend.name,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Место в рейтинге: #$place',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFFF6F6F6),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _ProfileStatBox(
                          title: 'XP',
                          value: '${friend.points}',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ProfileStatBox(
                          title: 'Задач',
                          value: '${friend.completedTasks}',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ProfileStatBox(
                          title: 'Уровень',
                          value: '${friend.level}',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _buildInfoCard(
              title: 'Текущий прогресс',
              child: Column(
                children: [
                  if (friend.email != null && friend.email!.trim().isNotEmpty) ...[
                    _buildInfoRow('Email', friend.email!),
                    const SizedBox(height: 12),
                  ],
                  _buildInfoRow('Серия активности', '${friend.streakDays} дней'),
                  const SizedBox(height: 12),
                  _buildInfoRow(
                    'Средняя продуктивность',
                    '${(friend.completedTasks * 6).clamp(10, 99)}%',
                  ),
                  const SizedBox(height: 12),
                  _buildInfoRow(
                    'Статус',
                    friend.streakDays > 0
                        ? 'Активен и держит темп'
                        : 'Пока без серии',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildInfoCard(
              title: 'Сводка',
              child: Column(
                children: [
                  _buildInfoRow('Выполнено задач', '${friend.completedTasks}'),
                  const SizedBox(height: 12),
                  _buildInfoRow('Очки опыта', '${friend.points} XP'),
                  const SizedBox(height: 12),
                  _buildInfoRow('Позиция в рейтинге', '#$place'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C28),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withOpacity(0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade400,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  Color _getPlaceColor(int place) {
    switch (place) {
      case 1:
        return const Color(0xFFFFC94D);
      case 2:
        return const Color(0xFF8E9AAF);
      case 3:
        return const Color(0xFFFF9F6E);
      default:
        return const Color(0xFF6C5CE7);
    }
  }
}

class _ChallengesScreen extends StatelessWidget {
  final List<ChallengeModel> challenges;
  final List<FriendModel> friends;

  const _ChallengesScreen({
    required this.challenges,
    required this.friends,
  });

  Color _getChallengeAccent(String kind) {
    switch (kind) {
      case 'streak':
        return const Color(0xFFFFA94D);
      case 'weekly_tasks':
      default:
        return const Color(0xFF6C5CE7);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF11121A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF11121A),
        elevation: 0,
        title: const Text('Соревнования'),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF11121A),
              Color(0xFF171925),
              Color(0xFF11121A),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF6C5CE7),
                    Color(0xFF8E7CFF),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Активные челленджи',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Этот блок уже грузится с backend и считается автоматически.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: Color(0xFFEDEBFF),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (challenges.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1C28),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.06),
                  ),
                ),
                child: Text(
                  'Соревнований пока нет.',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade400,
                  ),
                ),
              )
            else
              ...challenges.map(
                (challenge) => Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1C28),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.06),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        challenge.title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        challenge.subtitle,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade400,
                        ),
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: challenge.progress,
                          minHeight: 8,
                          backgroundColor: Colors.white.withOpacity(0.08),
                          valueColor: AlwaysStoppedAnimation(
                            _getChallengeAccent(challenge.kind),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${challenge.status} • Участников: ${challenge.participants}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            const Text(
              'Участники',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 14),
            if (friends.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1C28),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.06),
                  ),
                ),
                child: Text(
                  'Пока нет участников. Сначала добавь друзей.',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade400,
                  ),
                ),
              )
            else
              ...List.generate(friends.length, (index) {
                final friend = friends[index];
                final place = index + 1;
                final accent = _getPlaceColor(place);

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1C28),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.06),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: accent.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Center(
                          child: Text(
                            '$place',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          friend.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Text(
                        '${friend.points} XP',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade400,
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Color _getPlaceColor(int place) {
    switch (place) {
      case 1:
        return const Color(0xFFFFC94D);
      case 2:
        return const Color(0xFF8E9AAF);
      case 3:
        return const Color(0xFFFF9F6E);
      default:
        return const Color(0xFF6C5CE7);
    }
  }
}

class _HeaderStatBox extends StatelessWidget {
  final String title;
  final String value;

  const _HeaderStatBox({
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.14),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFFEDEBFF),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileStatBox extends StatelessWidget {
  final String title;
  final String value;

  const _ProfileStatBox({
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.14),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFFEDEBFF),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassAddFriendButton extends StatelessWidget {
  final VoidCallback onTap;

  const _GlassAddFriendButton({
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Ink(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.white.withOpacity(0.16),
                  width: 1,
                ),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withOpacity(0.16),
                    Colors.white.withOpacity(0.08),
                    const Color(0xFF6C5CE7).withOpacity(0.10),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.16),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(
                    Icons.person_add_alt_1_rounded,
                    color: Colors.white,
                    size: 19,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Добавить',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}