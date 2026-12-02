class FriendModel {
  final String id;
  final String name;
  final String? email;
  final int points;
  final int completedTasks;
  final int level;
  final int streakDays;

  const FriendModel({
    required this.id,
    required this.name,
    required this.email,
    required this.points,
    required this.completedTasks,
    required this.level,
    required this.streakDays,
  });

  factory FriendModel.fromJson(Map<String, dynamic> json) {
    return FriendModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      email: json['email']?.toString(),
      points: (json['points'] as num?)?.toInt() ?? 0,
      completedTasks: (json['completed_tasks'] as num?)?.toInt() ?? 0,
      level: (json['level'] as num?)?.toInt() ?? 1,
      streakDays: (json['streak_days'] as num?)?.toInt() ?? 0,
    );
  }
}