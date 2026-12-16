class Dhikr {
  const Dhikr({
    required this.id,
    required this.title,
    required this.text,
    required this.source,
    this.virtue,
    required this.targetCount,
    required this.estimatedMinutes,
  });

  final String id;
  final String title;
  final String text;
  final String source;

  /// Optional virtue reported by the source; `null` when not provided.
  final String? virtue;
  final int targetCount;
  final int estimatedMinutes;

  bool isCompleteFor(int count) => count >= targetCount;
}
