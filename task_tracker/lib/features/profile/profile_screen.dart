import 'package:flutter/material.dart';

import '../../core/api/api_exceptions.dart';
import '../../core/api/task_api.dart';
import '../../core/api/user_api.dart';
import '../../core/auth/auth_storage.dart';
import '../../main.dart';
import '../add_task/add_task_screen.dart';
import '../auth/login_screen.dart';
import '../tasks/models/task.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  List<Task> _tasks = [];
  bool _isLoadingTasks = true;
  String _userName = 'User';

  static const double _bottomBarReserve = 112;

  late AnimationController _animationController;
  late Animation<double> _progressAnimation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _progressAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOutCubic,
    );

    _loadProfileData();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  int get completedTasksCount => _tasks.where((t) => t.isCompleted).length;

  int get activeTasksCount => _tasks.where((t) => !t.isCompleted).length;

  int get todayTasksCount => _tasks.where((t) => t.isTodayTask).length;

  int get totalXp => _tasks
      .where((t) => t.isCompleted)
      .fold(0, (sum, task) => sum + TaskApi.xpByDifficulty(task.difficulty));

  double get progress {
    return _tasks.isEmpty ? 0 : completedTasksCount / _tasks.length;
  }

  int get level => 1 + (totalXp ~/ 100);

  int get currentLevelXp => totalXp % 100;

  double get levelProgress => currentLevelXp / 100;

  int get xpToNextLevel =>
      100 - currentLevelXp == 0 ? 100 : 100 - currentLevelXp;

  double _bottomContentPadding(BuildContext context) {
    final safeBottom = MediaQuery.of(context).viewPadding.bottom;
    return safeBottom + _bottomBarReserve;
  }

  Future<void> _loadProfileData({bool showLoader = true}) async {
    if (mounted && showLoader) {
      setState(() {
        _isLoadingTasks = true;
      });
    }

    try {
      final user = await UserApi.getMe();
      final tasks = await TaskApi.getTasks();

      if (!mounted) return;

      setState(() {
        _userName = (user['name'] as String?)?.trim().isNotEmpty == true
            ? user['name'] as String
            : 'User';
        _tasks = tasks;
        _isLoadingTasks = false;
      });

      _animationController.forward(from: 0);
    } on UnauthorizedException {
      if (mounted) {
        setState(() {
          _isLoadingTasks = false;
        });
      }
      await AppSession.handleUnauthorized();
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingTasks = false;
      });

      _showError(e.message);
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isLoadingTasks = false;
      });

      _showError('Не удалось загрузить профиль');
    }
  }

  Future<void> _logout() async {
    await AuthStorage.clear();

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> _openAddTask() async {
    final created = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AddTaskScreen(),
      ),
    );

    if (created == true) {
      await _loadProfileData(showLoader: false);
    }
  }

  Future<void> _toggleTask(Task task) async {
    if (task.id.isEmpty) return;

    final wasCompleting = !task.isCompleted;
    final xp = TaskApi.xpByDifficulty(task.difficulty);

    try {
      await TaskApi.updateTaskStatus(
        taskId: task.id,
        isCompleted: !task.isCompleted,
      );

      await _loadProfileData(showLoader: false);

      if (mounted) {
        _animationController.forward(from: 0);
      }

      if (wasCompleting && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              backgroundColor: const Color(0xFF1E2B24),
              content: Text(
                'Задача выполнена! +$xp XP',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
      }
    } on UnauthorizedException {
      await AppSession.handleUnauthorized();
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Не удалось обновить задачу');
    }
  }

  Future<void> _deleteTask(String taskId) async {
    if (taskId.isEmpty) return;

    final previousTasks = List<Task>.from(_tasks);

    setState(() {
      _tasks = _tasks.where((task) => task.id != taskId).toList();
    });

    _animationController.forward(from: 0);

    try {
      await TaskApi.deleteTask(taskId);
    } on UnauthorizedException {
      if (mounted) {
        setState(() {
          _tasks = previousTasks;
        });
      }
      await AppSession.handleUnauthorized();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _tasks = previousTasks;
        });
      }
      _showError(e.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _tasks = previousTasks;
        });
      }
      _showError('Не удалось удалить задачу');
    }
  }

  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
      );
  }

  String _difficultyLabel(int difficulty) {
    switch (difficulty) {
      case 1:
        return 'Легкая';
      case 3:
        return 'Сложная';
      case 2:
      default:
        return 'Средняя';
    }
  }

  Color _difficultyColor(int difficulty) {
    switch (difficulty) {
      case 1:
        return const Color(0xFF00C896);
      case 3:
        return const Color(0xFFFF6B6B);
      case 2:
      default:
        return const Color(0xFFFFB84D);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF11121A),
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
          top: true,
          bottom: false,
          child: RefreshIndicator(
            onRefresh: () => _loadProfileData(showLoader: false),
            child: ListView(
              key: const PageStorageKey('profile_screen_list'),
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
                _buildTopBar(),
                const SizedBox(height: 18),
                _buildProfileHeroCard(),
                const SizedBox(height: 18),
                _buildStatsRow(),
                const SizedBox(height: 18),
                _buildAiCompanionCard(),
                const SizedBox(height: 18),
                _buildTasksCard(),
                const SizedBox(height: 18),
                _buildProgressCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Профиль',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1A1C28),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withOpacity(0.06),
            ),
          ),
          child: PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            color: const Color(0xFF1A1C28),
            onSelected: (value) async {
              if (value == 'logout') {
                await _logout();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem<String>(
                value: 'logout',
                child: Text(
                  'Выйти',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProfileHeroCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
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
          Row(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Center(
                  child: Text(
                    _userName.isNotEmpty ? _userName[0].toUpperCase() : 'U',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Привет, $_userName',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Следи за прогрессом, закрывай задачи и повышай свой уровень.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: Color(0xFFEDEBFF),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _buildHeroStatBox(
                  title: 'Уровень',
                  value: '$level',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildHeroStatBox(
                  title: 'Всего XP',
                  value: '$totalXp',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Прогресс уровня',
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFFEDEBFF),
            ),
          ),
          const SizedBox(height: 8),
          AnimatedBuilder(
            animation: _progressAnimation,
            builder: (context, child) {
              final animatedValue = levelProgress * _progressAnimation.value;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: animatedValue.clamp(0, 1),
                      minHeight: 10,
                      backgroundColor: Colors.white.withOpacity(0.16),
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'XP текущего уровня: $currentLevelXp/100\nДо следующего уровня: $xpToNextLevel XP',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFF4F1FF),
                      height: 1.35,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeroStatBox({
    required String title,
    required String value,
  }) {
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

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(
          child: _buildMiniStatCard(
            icon: Icons.task_alt_rounded,
            title: 'Всего',
            value: '${_tasks.length}',
            accent: const Color(0xFF6C5CE7),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildMiniStatCard(
            icon: Icons.check_circle_rounded,
            title: 'Готово',
            value: '$completedTasksCount',
            accent: const Color(0xFF00C896),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildMiniStatCard(
            icon: Icons.bolt_rounded,
            title: 'XP',
            value: '$totalXp',
            accent: const Color(0xFFFFB84D),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniStatCard({
    required IconData icon,
    required String title,
    required String value,
    required Color accent,
  }) {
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
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: accent, size: 22),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiCompanionCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C28),
        borderRadius: BorderRadius.circular(24),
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
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: const Color(0xFF5CE1E6).withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.smart_toy_outlined,
              size: 34,
              color: Color(0xFF5CE1E6),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'AI-помощник рядом',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'ИИ помогает формулировать задачи, предлагает сложность и сразу рассчитывает XP.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: Colors.grey.shade400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTasksCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C28),
        borderRadius: BorderRadius.circular(24),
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
          Row(
            children: [
              const Icon(
                Icons.view_list_rounded,
                color: Color(0xFFB7AFFF),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Мои задачи',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _openAddTask,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Добавить'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_isLoadingTasks)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: CircularProgressIndicator(),
            )
          else if (_tasks.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 28,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF11121A),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.inbox_outlined,
                    size: 46,
                    color: Colors.white54,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Задач пока нет',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Добавь первую задачу и начни прокачивать профиль.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade400,
                    ),
                  ),
                ],
              ),
            )
          else
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeOutCubic,
              child: Column(
                key: ValueKey(_tasks.length + completedTasksCount + totalXp),
                children: _tasks.map(_taskItem).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _taskItem(Task task) {
    final isDone = task.isCompleted;
    final accent = _difficultyColor(task.difficulty);
    final xp = TaskApi.xpByDifficulty(task.difficulty);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDone ? const Color(0xFF141825) : const Color(0xFF11121A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDone
              ? accent.withOpacity(0.20)
              : Colors.white.withOpacity(0.04),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _toggleTask(task),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: 5,
                height: 68,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              const SizedBox(width: 14),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withOpacity(isDone ? 0.22 : 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Icon(
                    isDone
                        ? Icons.check_circle_rounded
                        : Icons.task_alt_rounded,
                    key: ValueKey('${task.id}_$isDone'),
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: isDone ? Colors.white70 : Colors.white,
                        decoration: isDone ? TextDecoration.lineThrough : null,
                        decorationColor: Colors.white54,
                      ),
                      child: Text(task.title),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            _difficultyLabel(task.difficulty),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6C5CE7).withOpacity(
                              isDone ? 0.22 : 0.14,
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isDone ? 'Получено: +$xp XP' : 'Награда: +$xp XP',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFE7E1FF),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (task.description != null &&
                        task.description!.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        task.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.35,
                          color: Colors.grey.shade400,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: Text(
                        isDone
                            ? 'Нажми, чтобы вернуть в активные'
                            : 'Нажми, чтобы отметить выполненной',
                        key: ValueKey('task_hint_${task.id}_$isDone'),
                        style: TextStyle(
                          fontSize: 12,
                          color: isDone
                              ? const Color(0xFF00C896)
                              : Colors.white60,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  Checkbox(
                    value: isDone,
                    activeColor: const Color(0xFF6C5CE7),
                    onChanged: (_) => _toggleTask(task),
                  ),
                  IconButton(
                    onPressed: () => _deleteTask(task.id),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.redAccent,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C28),
        borderRadius: BorderRadius.circular(24),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Общий прогресс',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Ты закрыл $completedTasksCount из ${_tasks.length} задач и заработал $totalXp XP.',
            style: TextStyle(
              fontSize: 14,
              height: 1.35,
              color: Colors.grey.shade400,
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: SizedBox(
              width: 122,
              height: 122,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _progressAnimation,
                    builder: (context, child) {
                      return SizedBox(
                        width: 122,
                        height: 122,
                        child: CircularProgressIndicator(
                          value: progress * _progressAnimation.value,
                          strokeWidth: 10,
                          backgroundColor: Colors.white.withOpacity(0.08),
                          valueColor: const AlwaysStoppedAnimation(
                            Color(0xFF5CE1E6),
                          ),
                        ),
                      );
                    },
                  ),
                  Text(
                    '${(progress * 100).round()}%',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _statusItem('Активные: $activeTasksCount', Colors.white54),
          _statusItem(
            'Выполненные: $completedTasksCount',
            const Color(0xFF5CE1E6),
          ),
          _statusItem(
            'До следующего уровня: $xpToNextLevel XP',
            const Color(0xFFFFB84D),
          ),
        ],
      ),
    );
  }

  Widget _statusItem(String text, Color dotColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white70,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}