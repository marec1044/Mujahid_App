enum AssistantAnswerSegmentType {
  heading,
  paragraph,
  bullet,
  quotation,
  quranVerse,
  hadith,
  explanation,
}

enum AssistantSourceStatus { available, unavailable }

class AssistantAnswerSegment {
  const AssistantAnswerSegment({required this.type, required this.text});

  final AssistantAnswerSegmentType type;
  final String text;
}

class AssistantAnswerReference {
  const AssistantAnswerReference({
    required this.title,
    required this.details,
    this.isMock = true,
  });

  final String title;
  final String details;

  /// Mock references are display fixtures and must never imply verification.
  final bool isMock;
}

class AssistantAnswer {
  const AssistantAnswer({
    required this.segments,
    this.references = const [],
    this.sourceStatus = AssistantSourceStatus.unavailable,
    this.isMock = true,
    this.needsClarification = false,
  });

  final List<AssistantAnswerSegment> segments;
  final List<AssistantAnswerReference> references;
  final AssistantSourceStatus sourceStatus;
  final bool isMock;
  final bool needsClarification;

  String get plainText => segments.map((segment) => segment.text).join('\n');
}
