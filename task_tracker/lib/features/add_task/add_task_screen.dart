import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:task_tracker/core/api/ai_api.dart';
import 'package:task_tracker/core/api/api_exceptions.dart';
import 'package:task_tracker/core/api/task_api.dart';
import 'package:task_tracker/main.dart';

class AddTaskScreen extends StatefulWidget {
  final VoidCallback? onTaskAdded;

  const AddTaskScreen({super.key, this.onTaskAdded});

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  int _selectedDifficulty = 2;
  DateTime? _selectedDeadline;
  bool _isLoading = false;
  bool _isImprovingWithAi = false;
  bool _showDeadlineError = false;

  int? _aiSuggestedDifficulty;
  int? _aiSuggestedXp;
  String? _aiReason;

  static const Duration _animDuration = Duration(milliseconds: 220);

  final List<String> _difficultyLabels = ['Легко', 'Средне', 'Сложно'];
  final List<Color> _difficultyColors = [
    const Color(0xFF00C896),
    const Color(0xFFFFB84D),
    const Color(0xFFFF6B6B),
  ];

  int get _currentXp => TaskApi.xpByDifficulty(_selectedDifficulty);

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  int _normalizeDifficulty(int difficulty) {
    if (difficulty < 1 || difficulty > 3) {
      return _selectedDifficulty;
    }
    return difficulty;
  }

  int _resolveXp({
    required int difficulty,
    required int xpFromAi,
  }) {
    if (xpFromAi > 0) return xpFromAi;
    return TaskApi.xpByDifficulty(difficulty);
  }

  Future<void> _saveTask() async {
    if (_isLoading || _isImprovingWithAi) return;

    final isFormValid = _formKey.currentState!.validate();

    if (_selectedDeadline == null) {
      setState(() => _showDeadlineError = true);
      _showError('Выбери дедлайн. Без даты задача не создастся.');
    }

    if (!isFormValid || _selectedDeadline == null) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);

    try {
      await TaskApi.createTask(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        difficulty: _selectedDifficulty,
        dueDate: _selectedDeadline,
      );

      if (!mounted) return;

      widget.onTaskAdded?.call();
      Navigator.pop(context, true);
    } on UnauthorizedException {
      if (mounted) {
        Navigator.pop(context);
      }
      await AppSession.handleUnauthorized();
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError(_extractErrorMessage(e));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _improveWithAi() async {
    if (_isLoading || _isImprovingWithAi) return;

    final originalTitle = _titleController.text.trim();
    final originalDescription = _descriptionController.text.trim();

    if (originalTitle.isEmpty && originalDescription.isEmpty) {
      _showError('Сначала введи хотя бы название или описание задачи.');
      return;
    }

    final requestText = [
      if (originalTitle.isNotEmpty) originalTitle,
      if (originalDescription.isNotEmpty) originalDescription,
    ].join('\n\n');

    FocusScope.of(context).unfocus();
    setState(() => _isImprovingWithAi = true);

    try {
      final result = await AiApi.expandTask(text: requestText);

      if (!mounted) return;

      final newTitle = result.title.trim();
      final newDescription = result.description.trim();
      final newSubtasks = result.subtasks
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList();

      final subtasksBlock = newSubtasks.map((item) => '• $item').join('\n');

      final mergedDescriptionParts = [
        if (newDescription.isNotEmpty) newDescription,
        if (subtasksBlock.isNotEmpty) subtasksBlock,
      ];

      final mergedDescription = mergedDescriptionParts.join('\n\n').trim();

      final normalizedDifficulty = _normalizeDifficulty(result.difficulty);
      final resolvedXp = _resolveXp(
        difficulty: normalizedDifficulty,
        xpFromAi: result.xp,
      );

      final hasAnyAiContent = newTitle.isNotEmpty ||
          mergedDescription.isNotEmpty ||
          (result.reason.trim().isNotEmpty) ||
          resolvedXp > 0;

      if (!hasAnyAiContent) {
        _showError('ИИ вернул пустой ответ. Попробуй ещё раз.');
        return;
      }

      if (newTitle.isNotEmpty) {
        _titleController.value = _titleController.value.copyWith(
          text: newTitle,
          selection: TextSelection.collapsed(offset: newTitle.length),
          composing: TextRange.empty,
        );
      }

      if (mergedDescription.isNotEmpty) {
        _descriptionController.value = _descriptionController.value.copyWith(
          text: mergedDescription,
          selection: TextSelection.collapsed(offset: mergedDescription.length),
          composing: TextRange.empty,
        );
      }

      setState(() {
        _selectedDifficulty = normalizedDifficulty;
        _aiSuggestedDifficulty = normalizedDifficulty;
        _aiSuggestedXp = resolvedXp;
        _aiReason = result.reason.trim().isEmpty ? null : result.reason.trim();
      });

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              'ИИ предлагает: ${_getDifficultyLabel(normalizedDifficulty)} · +$resolvedXp XP',
            ),
          ),
        );
    } on UnauthorizedException {
      await AppSession.handleUnauthorized();
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError(_extractErrorMessage(e));
    } finally {
      if (mounted) {
        setState(() => _isImprovingWithAi = false);
      }
    }
  }

  Future<void> _pickDeadline() async {
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _selectedDeadline ?? DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: const Color(0xFF6C5CE7),
                ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDeadline = picked;
        _showDeadlineError = false;
      });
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
        return 'Легко';
      case 2:
        return 'Средне';
      default:
        return 'Сложно';
    }
  }

  Widget _buildAiSuggestionCard() {
    if (_aiSuggestedDifficulty == null || _aiSuggestedXp == null) {
      return const SizedBox.shrink();
    }

    final color = _getDifficultyColor(_aiSuggestedDifficulty!);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF26283A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF6C5CE7).withOpacity(0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6C5CE7).withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome,
                color: Color(0xFFB7AFFF),
                size: 18,
              ),
              const SizedBox(width: 8),
              const Text(
                'ИИ рекомендует',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _getDifficultyLabel(_aiSuggestedDifficulty!),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF6C5CE7).withOpacity(0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '+$_aiSuggestedXp XP',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFE7E1FF),
                  ),
                ),
              ),
            ],
          ),
          if (_aiReason != null && _aiReason!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              _aiReason!,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: Colors.grey[300],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = _isLoading || _isImprovingWithAi;
    final currentDifficultyColor = _getDifficultyColor(_selectedDifficulty);

    return Material(
      color: Colors.transparent,
      child: AnimatedContainer(
        duration: _animDuration,
        curve: Curves.easeOutCubic,
        height: MediaQuery.of(context).size.height * 0.92,
        decoration: const BoxDecoration(
          color: Color(0xFF1F1F2E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              24,
              24,
              24,
              24 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Новая задача',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 32),
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Название задачи *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Введите название'
                      : null,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  autocorrect: true,
                  enableSuggestions: true,
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'Описание',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  minLines: 3,
                  maxLines: 6,
                  autocorrect: true,
                  enableSuggestions: true,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: isBusy ? null : _improveWithAi,
                    icon: _isImprovingWithAi
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome),
                    label: Text(
                      _isImprovingWithAi
                          ? 'ИИ анализирует задачу...'
                          : 'Помочь с ИИ',
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF6C5CE7)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    'ИИ улучшит формулировку, предложит сложность и сразу рассчитает XP.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[500],
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: _animDuration,
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeOutCubic,
                  child: _aiSuggestedDifficulty != null
                      ? _buildAiSuggestionCard()
                      : const SizedBox.shrink(),
                ),
                const SizedBox(height: 24),
                const Text('Сложность *', style: TextStyle(fontSize: 16)),
                const SizedBox(height: 12),
                Row(
                  children: List.generate(3, (index) {
                    final level = index + 1;
                    final isSelected = _selectedDifficulty == level;

                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Text(_difficultyLabels[index]),
                          selected: isSelected,
                          onSelected: isBusy
                              ? null
                              : (_) => setState(() => _selectedDifficulty = level),
                          backgroundColor: Colors.grey[800],
                          selectedColor:
                              _difficultyColors[index].withOpacity(0.28),
                          labelStyle: TextStyle(
                            color: isSelected
                                ? _difficultyColors[index]
                                : Colors.white,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 14),
                AnimatedContainer(
                  duration: _animDuration,
                  curve: Curves.easeOutCubic,
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: currentDifficultyColor.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: currentDifficultyColor.withOpacity(0.28),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.bolt_rounded,
                        color: currentDifficultyColor,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Награда за выполнение: +$_currentXp XP',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: currentDifficultyColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Дедлайн *', style: TextStyle(fontSize: 16)),
                const SizedBox(height: 8),
                InkWell(
                  onTap: isBusy ? null : _pickDeadline,
                  borderRadius: BorderRadius.circular(12),
                  child: AnimatedContainer(
                    duration: _animDuration,
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _showDeadlineError
                          ? const Color(0xFFFF6B6B).withOpacity(0.08)
                          : Colors.transparent,
                      border: Border.all(
                        color: _showDeadlineError
                            ? const Color(0xFFFF6B6B)
                            : Colors.grey,
                        width: _showDeadlineError ? 1.4 : 1,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          color: _showDeadlineError
                              ? const Color(0xFFFF6B6B)
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          _selectedDeadline == null
                              ? 'Выбрать дату'
                              : DateFormat('dd MMMM yyyy', 'ru')
                                  .format(_selectedDeadline!),
                          style: TextStyle(
                            fontSize: 16,
                            color: _selectedDeadline == null &&
                                    _showDeadlineError
                                ? const Color(0xFFFF8A8A)
                                : Colors.white,
                          ),
                        ),
                        const Spacer(),
                        if (_selectedDeadline != null)
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: isBusy
                                ? null
                                : () => setState(() {
                                      _selectedDeadline = null;
                                      _showDeadlineError = true;
                                    }),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    _showDeadlineError
                        ? 'Нужно выбрать дату дедлайна.'
                        : 'Дедлайн обязателен для создания задачи.',
                    style: TextStyle(
                      fontSize: 13,
                      color: _showDeadlineError
                          ? const Color(0xFFFF8A8A)
                          : Colors.grey[500],
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: isBusy ? null : _saveTask,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6C5CE7),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Создать задачу · +$_currentXp XP',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}