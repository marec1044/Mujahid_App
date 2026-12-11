/// The only two answers a day can have.
enum DayAnswerValue { completed, missed }

/// An explicit answer the user gave for one local calendar date.
///
/// Only answered days are stored. Pending, future and unrecorded past days
/// are derived from the calendar, never persisted.
class DayAnswer {
  const DayAnswer({required this.date, required this.answer});

  /// Local calendar date. Time components are ignored by the domain.
  final DateTime date;

  final DayAnswerValue answer;

  DayAnswer copyWith({DateTime? date, DayAnswerValue? answer}) {
    return DayAnswer(date: date ?? this.date, answer: answer ?? this.answer);
  }

  @override
  bool operator ==(Object other) {
    return other is DayAnswer && other.date == date && other.answer == answer;
  }

  @override
  int get hashCode => Object.hash(date, answer);
}
