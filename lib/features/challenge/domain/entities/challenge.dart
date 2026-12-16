/// Lifecycle of one challenge run.
enum ChallengeStatus { active, completed, abandoned }

/// One personal 30-day challenge.
///
/// [startDate] is a local calendar date (year, month, day) with no time
/// component. Elapsed days and the current day are always derived from that
/// date, never from a 24-hour duration.
class Challenge {
  const Challenge({
    required this.id,
    required this.status,
    required this.startedAt,
    required this.startDate,
  });

  final String id;
  final ChallengeStatus status;
  final DateTime startedAt;
  final DateTime startDate;

  bool get isActive => status == ChallengeStatus.active;

  Challenge copyWith({
    String? id,
    ChallengeStatus? status,
    DateTime? startedAt,
    DateTime? startDate,
  }) {
    return Challenge(
      id: id ?? this.id,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      startDate: startDate ?? this.startDate,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is Challenge &&
        other.id == id &&
        other.status == status &&
        other.startedAt == startedAt &&
        other.startDate == startDate;
  }

  @override
  int get hashCode => Object.hash(id, status, startedAt, startDate);

  @override
  String toString() =>
      'Challenge(id: $id, status: $status, startDate: $startDate)';
}
