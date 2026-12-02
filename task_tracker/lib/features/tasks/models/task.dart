import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

part 'task.g.dart';

@HiveType(typeId: 0)
class Task extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String title;

  @HiveField(2)
  final String? description;

  /// 1 = easy, 2 = medium, 3 = hard
  @HiveField(3)
  final int difficulty;

  @HiveField(4)
  final DateTime? deadline;

  @HiveField(5)
  bool isCompleted;

  @HiveField(6)
  final DateTime createdAt;

  @HiveField(7)
  final int xp;

  Task({
    String? id,
    required this.title,
    this.description,
    required this.difficulty,
    this.deadline,
    this.isCompleted = false,
    DateTime? createdAt,
    int? xp,
  })  : id = id ?? const Uuid().v4(),
        createdAt = createdAt ?? DateTime.now(),
        xp = xp ?? xpByDifficulty(difficulty);

  Task copyWith({
    String? title,
    String? description,
    int? difficulty,
    DateTime? deadline,
    bool? isCompleted,
    DateTime? createdAt,
    int? xp,
  }) {
    final nextDifficulty = difficulty ?? this.difficulty;

    return Task(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      difficulty: nextDifficulty,
      deadline: deadline ?? this.deadline,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt ?? this.createdAt,
      xp: xp ?? this.xp,
    );
  }

  bool get isTodayTask {
    if (deadline == null) return true;

    final taskDate = _dateOnly(deadline!);
    final today = _dateOnly(DateTime.now());

    return taskDate.year == today.year &&
        taskDate.month == today.month &&
        taskDate.day == today.day;
  }

  String get difficultyLabel {
    switch (difficulty) {
      case 1:
        return 'Легко';
      case 3:
        return 'Сложно';
      case 2:
      default:
        return 'Средне';
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'difficulty': difficulty,
      'xp': xp,
      'due_date': deadline?.toIso8601String(),
      'is_completed': isCompleted,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory Task.fromJson(Map<String, dynamic> json) {
    final parsedDeadline = _parseDateTime(
      json['due_date'] ?? json['deadline'],
    );

    final parsedCreatedAt = _parseDateTime(
          json['created_at'] ?? json['createdAt'],
        ) ??
        DateTime.now();

    final parsedDifficulty = _parseDifficulty(json['difficulty']);
    final parsedXp = _parseXp(json['xp'], parsedDifficulty);

    return Task(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: json['description']?.toString(),
      difficulty: parsedDifficulty,
      xp: parsedXp,
      deadline: parsedDeadline,
      isCompleted: _parseBool(json['is_completed'] ?? json['isCompleted']),
      createdAt: parsedCreatedAt,
    );
  }

  static int xpByDifficulty(int difficulty) {
    switch (difficulty) {
      case 1:
        return 20;
      case 3:
        return 70;
      case 2:
      default:
        return 40;
    }
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;

    final raw = value.toString().trim();
    if (raw.isEmpty) return null;

    try {
      final parsed = DateTime.parse(raw);
      return parsed.isUtc ? parsed.toLocal() : parsed;
    } catch (_) {
      return null;
    }
  }

  static int _parseDifficulty(dynamic value) {
    if (value is int) {
      if (value <= 1) return 1;
      if (value == 2) return 2;
      return 3;
    }

    final raw = value?.toString().trim().toLowerCase() ?? '';

    if (raw.isEmpty) return 2;

    if (raw == '1' ||
        raw == 'easy' ||
        raw == 'легко' ||
        raw.contains('easy') ||
        raw.contains('легк')) {
      return 1;
    }

    if (raw == '2' ||
        raw == 'medium' ||
        raw == 'normal' ||
        raw == 'средне' ||
        raw.contains('medium') ||
        raw.contains('normal') ||
        raw.contains('сред')) {
      return 2;
    }

    if (raw == '3' ||
        raw == 'hard' ||
        raw == 'сложно' ||
        raw.contains('hard') ||
        raw.contains('слож')) {
      return 3;
    }

    final parsed = int.tryParse(raw);
    if (parsed != null) {
      if (parsed <= 1) return 1;
      if (parsed == 2) return 2;
      return 3;
    }

    return 2;
  }

  static int _parseXp(dynamic value, int difficulty) {
    if (value is int && value > 0) {
      return value;
    }

    final parsed = int.tryParse(value?.toString() ?? '');
    if (parsed != null && parsed > 0) {
      return parsed;
    }

    return xpByDifficulty(difficulty);
  }

  static bool _parseBool(dynamic value) {
    if (value is bool) return value;

    final raw = value?.toString().trim().toLowerCase() ?? '';
    return raw == 'true' || raw == '1';
  }

  static DateTime _dateOnly(DateTime date) {
    final local = date.isUtc ? date.toLocal() : date;
    return DateTime(local.year, local.month, local.day);
  }
}