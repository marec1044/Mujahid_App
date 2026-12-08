import 'package:flutter/foundation.dart';

import '../../domain/entities/battle_type.dart';
import '../../domain/entities/day_answer.dart';
import '../../domain/services/journey_derived.dart';
import 'fake_journey_repository.dart';

/// Compile-time define used only by debug previews.
///
/// Examples:
/// `flutter run --dart-define=JOURNEY_PREVIEW_START_OFFSET=14` → day 15
/// `flutter run --dart-define=JOURNEY_PREVIEW_START_OFFSET=29` → day 30
const String kJourneyPreviewStartOffsetDefine = 'JOURNEY_PREVIEW_START_OFFSET';

/// The widest preview offset accepted in debug builds.
const int _kJourneyPreviewMaxOffset = 60;

/// Pure guard for the debug preview switch.
///
/// Release builds always return null, even if a caller passes a define, so a
/// preview can never leak into a release build. Valid debug offsets are
/// 0..60; every other value (including the -1 default) means "not started".
int? journeyPreviewStartOffset({
  required bool debugMode,
  required int configuredOffset,
}) {
  if (!debugMode) return null;
  if (configuredOffset < 0 || configuredOffset > _kJourneyPreviewMaxOffset) {
    return null;
  }
  return configuredOffset;
}

/// The preview offset for this build, or null when the app should start with
/// no journey. There is no mutable global default.
int? debugJourneyPreviewStartOffset() {
  return journeyPreviewStartOffset(
    debugMode: kDebugMode,
    configuredOffset: const int.fromEnvironment(
      kJourneyPreviewStartOffsetDefine,
      defaultValue: -1,
    ),
  );
}

/// Builds a fake repository for manual previews.
///
/// Without the define this is an ordinary empty fake, so normal debug runs and
/// all release runs open the not-started state. With a define, the past days
/// are seeded with a deterministic, mostly-completed history that includes a
/// recent miss; today stays unanswered.
FakeJourneyRepository createDebugJourneyRepository({
  JourneyClock? clock,
  bool debugMode = kDebugMode,
  int? configuredOffset,
}) {
  final repository = FakeJourneyRepository(clock: clock);
  final offset = journeyPreviewStartOffset(
    debugMode: debugMode,
    configuredOffset:
        configuredOffset ??
        const int.fromEnvironment(
          kJourneyPreviewStartOffsetDefine,
          defaultValue: -1,
        ),
  );
  if (offset == null) return repository;

  final now = (clock ?? DateTime.now)();
  final today = DateTime(now.year, now.month, now.day);
  final startDate = DateTime(today.year, today.month, today.day - offset);
  final answers = <DayAnswer>[];
  for (var day = 1; day <= offset; day++) {
    // A fixed pattern keeps most days completed, while `offset - 2` guarantees
    // one recent miss so the streak and strip show a visible gap.
    final isPatternMiss = (day - 1) % 7 == 3 && day < offset - 2;
    final isRecentMiss = day == offset - 2;
    answers.add(
      DayAnswer(
        date: DateTime(
          startDate.year,
          startDate.month,
          startDate.day + day - 1,
        ),
        answer: isPatternMiss || isRecentMiss
            ? DayAnswerValue.missed
            : DayAnswerValue.completed,
      ),
    );
  }

  repository.seedActiveJourney(
    battleType: BattleType.maintainPrayer,
    startDate: startDate,
    answers: answers,
  );
  return repository;
}
