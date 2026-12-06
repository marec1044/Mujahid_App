import 'package:flutter/foundation.dart';

import '../../domain/challenge_constants.dart';
import '../../domain/entities/task_record.dart';
import '../../domain/services/challenge_derived.dart';
import 'fake_challenge_repository.dart';

/// Compile-time define used only by debug previews.
///
/// Examples:
/// `flutter run --dart-define=CHALLENGE_PREVIEW_START_OFFSET=14` → day 15
/// `flutter run --dart-define=CHALLENGE_PREVIEW_START_OFFSET=29` → day 30
/// `flutter run --dart-define=CHALLENGE_PREVIEW_START_OFFSET=30` → day 31
const String kChallengePreviewStartOffsetDefine =
    'CHALLENGE_PREVIEW_START_OFFSET';

/// Pure guard for the debug preview switch.
///
/// Release builds always return null, even if a caller passes a define, so a
/// preview can never leak into a release build. Valid debug offsets are
/// 0..30; every other value (including the -1 default) means "not started".
int? challengePreviewStartOffset({
  required bool debugMode,
  required int configuredOffset,
}) {
  if (!debugMode) return null;
  if (configuredOffset < 0 || configuredOffset > kChallengeDayCount) {
    return null;
  }
  return configuredOffset;
}

/// The preview offset for this build, or null when the app should start with
/// no challenge. There is no mutable global default.
int? debugChallengePreviewStartOffset() {
  return challengePreviewStartOffset(
    debugMode: kDebugMode,
    configuredOffset: const int.fromEnvironment(
      kChallengePreviewStartOffsetDefine,
      defaultValue: -1,
    ),
  );
}

/// Builds a fake repository for manual previews.
///
/// Without the define this is an ordinary empty fake, so normal debug runs and
/// all release runs open the not-started state. With a define, past days are
/// seeded with a deterministic mix so day 15 / day 30 previews have history.
FakeChallengeRepository createDebugChallengeRepository({
  ChallengeClock? clock,
}) {
  final repository = FakeChallengeRepository(clock: clock);
  final offset = debugChallengePreviewStartOffset();
  if (offset == null) return repository;

  final now = (clock ?? DateTime.now)();
  final startDate = DateTime(now.year, now.month, now.day - offset);
  final records = <TaskRecord>[];
  for (var day = 1; day <= offset && day <= kChallengeDayCount; day++) {
    final completed = switch ((day - 1) % 7) {
      0 || 1 || 2 => kChallengeTasksPerDay,
      3 => 3,
      4 => 0,
      5 => 4,
      _ => 2,
    };
    for (final task in ChallengeTask.values.take(completed)) {
      records.add(
        TaskRecord(
          dayIndex: day,
          task: task,
          done: true,
          source: ChallengeTaskSource.manual,
        ),
      );
    }
  }

  repository.seedActiveChallenge(startDate: startDate, records: records);
  return repository;
}
