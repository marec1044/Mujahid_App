import 'dhikr.dart';

class AdhkarCategory {
  const AdhkarCategory({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.detail,
    required this.sessionTitle,
    required this.wirdLabel,
    required this.completionNote,
    required this.dhikrs,
  });

  final String id;
  final String title;
  final String subtitle;
  final String detail;
  final String sessionTitle;
  final String wirdLabel;
  final String completionNote;
  final List<Dhikr> dhikrs;

  int get totalRepeats =>
      dhikrs.fold(0, (total, dhikr) => total + dhikr.targetCount);

  int get estimatedMinutes =>
      dhikrs.fold(0, (total, dhikr) => total + dhikr.estimatedMinutes);
}
