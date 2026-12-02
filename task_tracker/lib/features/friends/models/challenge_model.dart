class ChallengeModel {
  final String id;
  final String kind;
  final String title;
  final String subtitle;
  final String status;
  final double progress;
  final int participants;

  const ChallengeModel({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.progress,
    required this.participants,
  });

  factory ChallengeModel.fromJson(Map<String, dynamic> json) {
    return ChallengeModel(
      id: (json['id'] ?? '').toString(),
      kind: (json['kind'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      progress: ((json['progress'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0),
      participants: (json['participants'] as num?)?.toInt() ?? 0,
    );
  }
}