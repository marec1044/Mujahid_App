import 'battle_type.dart';
import 'journey_status.dart';

class Journey {
  const Journey({
    required this.id,
    required this.battleType,
    required this.startDate,
    required this.totalDaysElapsed,
    required this.currentStreak,
    required this.status,
  });

  final String id;
  final BattleType battleType;
  final DateTime startDate;
  final int totalDaysElapsed;
  final int currentStreak;
  final JourneyStatus status;
}
