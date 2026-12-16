enum RoutineActivityType {
  adhkar,
  tasbih,
  quran;

  String get value => name;

  static RoutineActivityType? fromValue(String value) {
    for (final type in values) {
      if (type.value == value) return type;
    }
    return null;
  }
}
