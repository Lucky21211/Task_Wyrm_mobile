import 'package:flutter/material.dart';

import '../../core/api/api_exceptions.dart';
import '../../core/api/task_api.dart';
import '../../main.dart';
import 'models/task.dart';

class DumpTab extends StatefulWidget {
  const DumpTab({super.key});

  @override
  State<DumpTab> createState() => _DumpTabState();
}

class _DumpTabState extends State<DumpTab> {
  bool _isLoading = true;
  List<Task> _dumpTasks = [];

  @override
  void initState() {
    super.initState();
    _loadDumpTasks();
  }

  Future<void> _loadDumpTasks() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final tasks = await TaskApi.getTasks();

      final dumpTasks = tasks.where((task) => task.deadline == null).toList();

      dumpTasks.sort((a, b) {
        if (a.isCompleted == b.isCompleted) {
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        }
        return a.isCompleted ? 1 : -1;
      });

      if (!mounted) return;

      setState(() {
        _dumpTasks = dumpTasks;
        _isLoading = false;
      });
    } on UnauthorizedException {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      await AppSession.handleUnauthorized();
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showError(e.message);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showError(_extractErrorMessage(e));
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

  String _extractErrorMessage(Object error) {
    final text = error.toString();

    if (text.startsWith('Exception: ')) {
      return text.replaceFirst('Exception: ', '');
    }

    return text;
  }

  Color _getDifficultyColor(int difficulty) {
    switch (difficulty) {
      case 1:
        return const Color(0xFF00C896);
      case 2:
        return const Color(0xFFFFB84D);
      default:
        return const Color(0xFFFF6B6B);
    }
  }

  String _getDifficultyLabel(int difficulty) {
    switch (difficulty) {
      case 1:
        return 'Легкая';
      case 2:
        return 'Средняя';
      default:
        return 'Сложная';
    }
  }

  Future<void> _toggleTask(Task task, bool value) async {
    if (task.id == null) {
      _showError('Не найден id задачи');
      return;
    }

    try {
      await TaskApi.updateTaskStatus(
        taskId: task.id!,
        isCompleted: value,
      );
      await _loadDumpTasks();
    } on UnauthorizedException {
      await AppSession.handleUnauthorized();
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError(_extractErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final completedCount = _dumpTasks.where((task) => task.isCompleted).length;
    final activeCount = _dumpTasks.length - completedCount;

    return Scaffold(
      backgroundColor: const Color(0xFF11121A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF11121A),
        elevation: 0,
        title: const Text(
          'Task Dump',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 22,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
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
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : RefreshIndicator(
                onRefresh: _loadDumpTasks,
                child: _dumpTasks.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        children: [
                          _buildHeaderCard(
                            total: 0,
                            active: 0,
                            completed: 0,
                          ),
                          const SizedBox(height: 20),
                          _buildEmptyState(),
                        ],
                      )
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        itemCount: _dumpTasks.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 20),
                              child: _buildHeaderCard(
                                total: _dumpTasks.length,
                                active: activeCount,
                                completed: completedCount,
                              ),
                            );
                          }

                          final task = _dumpTasks[index - 1];
                          return _buildTaskCard(task);
                        },
                      ),
              ),
      ),
    );
  }

  Widget _buildHeaderCard({
    required int total,
    required int active,
    required int completed,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          colors: [
            Color(0xFFFFA94D),
            Color(0xFFFFC470),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33FFA94D),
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
                Icons.archive_outlined,
                color: Colors.white,
                size: 26,
              ),
              SizedBox(width: 10),
              Text(
                'Отложенные задачи',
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
            'Здесь лежат задачи без дедлайна — то, к чему можно вернуться позже.',
            style: TextStyle(
              fontSize: 14,
              height: 1.35,
              color: Color(0xFFFFF4E8),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _buildStatBox(
                  title: 'Всего',
                  value: total.toString(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatBox(
                  title: 'Активные',
                  value: active.toString(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatBox(
                  title: 'Готово',
                  value: completed.toString(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox({
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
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
              fontSize: 12,
              color: Color(0xFFFFF4E8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 36,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1C28),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: Colors.white.withOpacity(0.06),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: const Color(0xFFFFA94D).withOpacity(0.14),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.archive_outlined,
              size: 42,
              color: Color(0xFFFFC470),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Task Dump пуст',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Здесь будут задачи без дедлайна — идеи, планы и дела на потом.',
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

  Widget _buildTaskCard(Task task) {
    final color = _getDifficultyColor(task.difficulty);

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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 5,
              height: 72,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            const SizedBox(width: 14),
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: color.withOpacity(0.14),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                task.isCompleted
                    ? Icons.check_circle_rounded
                    : Icons.archive_outlined,
                color: color,
                size: 24,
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
                          task.title,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            decoration: task.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                            decorationColor: Colors.white54,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: color.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _getDifficultyLabel(task.difficulty),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    (task.description != null &&
                            task.description!.trim().isNotEmpty)
                        ? task.description!
                        : 'Без описания',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: Colors.grey.shade400,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    task.isCompleted ? 'Выполнено' : 'Отложено на потом',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: task.isCompleted
                          ? const Color(0xFF00C896)
                          : Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Transform.scale(
              scale: 1.05,
              child: Checkbox(
                value: task.isCompleted,
                activeColor: const Color(0xFF6C5CE7),
                onChanged: (value) async {
                  await _toggleTask(task, value ?? false);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}