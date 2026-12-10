class Dhikr {
  const Dhikr({
    required this.id,
    required this.title,
    required this.text,
    required this.source,
    required this.targetCount,
    required this.estimatedMinutes,
  });

  final String id;
  final String title;
  final String text;
  final String source;
  final int targetCount;
  final int estimatedMinutes;

  bool isCompleteFor(int count) => count >= targetCount;
}
