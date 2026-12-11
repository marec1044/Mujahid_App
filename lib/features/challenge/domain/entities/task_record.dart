/// The five challenge tasks, in display order.
enum ChallengeTask { prayer, quran, azkar, goodDeed, personalJihad }

/// Where an explicit task change came from.
///
/// Manual toggles are recorded by [ChallengeRepository.setTask]. Prayer-log
/// records can be written by a future prayer integration.
enum ChallengeTaskSource { manual, prayerLog }

/// One explicit task change for a challenge day.
///
/// Only explicit changes are stored. A record with [done] `false` is still
/// meaningful: it records that the user unchecked the task.
class TaskRecord {
  const TaskRecord({
    required this.dayIndex,
    required this.task,
    required this.done,
    this.source = ChallengeTaskSource.manual,
  });

  /// 1-based challenge day, from 1 to 30.
  final int dayIndex;
  final ChallengeTask task;
  final bool done;
  final ChallengeTaskSource source;

  TaskRecord copyWith({
    int? dayIndex,
    ChallengeTask? task,
    bool? done,
    ChallengeTaskSource? source,
  }) {
    return TaskRecord(
      dayIndex: dayIndex ?? this.dayIndex,
      task: task ?? this.task,
      done: done ?? this.done,
      source: source ?? this.source,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is TaskRecord &&
        other.dayIndex == dayIndex &&
        other.task == task &&
        other.done == done &&
        other.source == source;
  }

  @override
  int get hashCode => Object.hash(dayIndex, task, done, source);

  @override
  String toString() =>
      'TaskRecord(day: $dayIndex, task: $task, done: $done, source: $source)';
}
