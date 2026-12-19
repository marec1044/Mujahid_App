import 'package:flutter/material.dart' show DateUtils;

import '../../challenge/di/challenge_cubit_factory.dart';
import '../../challenge/domain/entities/task_record.dart';
import '../../challenge/domain/repositories/challenge_repository.dart';
import '../../journey/di/journey_cubit_factory.dart';
import '../../journey/domain/repositories/journey_repository.dart';

/// Mirrors today's prayer log into the active Journey and 30-day Challenge.
/// Prayer remains usable offline; this bridge only writes when a commitment is active.
abstract final class PrayerCommitmentSync {
  static Future<void> sync({
    required DateTime day,
    required List<bool> prayers,
    String? uid,
    ChallengeRepository? challengeRepository,
    JourneyRepository? journeyRepository,
    DateTime? now,
  }) async {
    final resolvedUid = uid ?? await _resolveUid();
    if (resolvedUid == null || resolvedUid.isEmpty) return;

    Object? firstError;
    StackTrace? firstStackTrace;

    final challenge =
        challengeRepository ?? ChallengeCubitFactory.repositoryFor(resolvedUid);
    try {
      final activeChallenge = await challenge.watchActiveChallenge().first;
      if (activeChallenge != null) {
        final dayIndex = _dayIndex(activeChallenge.startDate, day);
        if (dayIndex >= 1 && dayIndex <= 30) {
          await challenge.setTask(
            dayIndex,
            ChallengeTask.prayer,
            prayers.every((done) => done),
          );
        }
      }
    } catch (error, stackTrace) {
      // A problem in one commitment must not block mirroring the other.
      firstError = error;
      firstStackTrace = stackTrace;
    }

    final journey =
        journeyRepository ?? JourneyCubitFactory.repositoryFor(resolvedUid);
    try {
      final activeJourney = await journey.watchActiveJourney().first;
      if (activeJourney != null &&
          DateUtils.isSameDay(day, now ?? DateTime.now())) {
        await journey.answerToday(prayers.every((done) => done));
      }
    } catch (error, stackTrace) {
      firstError ??= error;
      firstStackTrace ??= stackTrace;
    }

    if (firstError != null) {
      Error.throwWithStackTrace(
        firstError,
        firstStackTrace ?? StackTrace.current,
      );
    }
  }

  static Future<String?> _resolveUid() async {
    for (var attempt = 0; attempt < 3; attempt++) {
      final uid = ChallengeCubitFactory.resolveUid();
      if (uid != null && uid.isNotEmpty) return uid;
      if (attempt < 2) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
    }
    return null;
  }

  static int _dayIndex(DateTime start, DateTime day) {
    final startDate = DateTime(start.year, start.month, start.day);
    final targetDate = DateTime(day.year, day.month, day.day);
    return targetDate.difference(startDate).inDays + 1;
  }
}
