import 'battle_type.dart';
import 'journey_status.dart';

/// One personal Journey.
///
/// A Journey is a single commitment ([battleType]) tracked with one binary
/// answer per day. Day counts and streaks are never stored here; they are
/// derived from [startDate] and the stored day answers.
class Journey {
  const Journey({
    required this.id,
    required this.battleType,
    required this.status,
    required this.startedAt,
    required this.startDate,
    this.endedAt,
  });

  /// Stable identity for this journey.
  final String id;

  /// The commitment the user chose for this journey.
  final BattleType battleType;

  final JourneyStatus status;

  /// Exact instant the journey was created.
  final DateTime startedAt;

  /// Local calendar date of day 1. Time components are ignored.
  final DateTime startDate;

  /// Exact instant the journey was ended, or null while active.
  final DateTime? endedAt;

  bool get isActive => status == JourneyStatus.active;

  Journey copyWith({JourneyStatus? status, DateTime? endedAt}) {
    return Journey(
      id: id,
      battleType: battleType,
      status: status ?? this.status,
      startedAt: startedAt,
      startDate: startDate,
      endedAt: endedAt ?? this.endedAt,
    );
  }
}
