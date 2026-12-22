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

enum AssistantRetrievalStatus {
  notUsed,
  unavailable,
  noResults,
  insufficientEvidence,
  conflictingEvidence,
  clarificationRequired,
  sufficient,
}

enum AssistantAnswerStatus {
  notUsed,
  conversational,
  answered,
  clarificationRequired,
  abstained,
}

class AssistantAnswerSegment {
  const AssistantAnswerSegment({
    required this.type,
    required this.text,
    this.evidenceIds = const [],
  });

  final AssistantAnswerSegmentType type;
  final String text;
  final List<String> evidenceIds;
}

class AssistantAnswerReference {
  const AssistantAnswerReference({
    required this.title,
    required this.details,
    this.isMock = true,
    this.sourceId,
    this.sourceWorkId,
    this.sourceEditionId,
    this.quotedText,
    this.position,
    this.sourceType,
    this.workType,
    this.locator,
    this.hadithNumber,
    this.numberingScheme,
    this.bookReference,
    this.chapterReference,
    this.surahNumber,
    this.ayahNumber,
  });

  final String title;
  final String details;

  /// Mock references are display fixtures and must never imply verification.
  final bool isMock;
  final String? sourceId;
  final String? sourceWorkId;
  final String? sourceEditionId;
  final String? quotedText;
  final String? position;
  final String? sourceType;
  final String? workType;
  final Map<String, Object?>? locator;
  final String? hadithNumber;
  final String? numberingScheme;
  final String? bookReference;
  final String? chapterReference;
  final int? surahNumber;
  final int? ayahNumber;
}

class AssistantAnswer {
  const AssistantAnswer({
    required this.segments,
    this.references = const [],
    this.sourceStatus = AssistantSourceStatus.unavailable,
    this.isMock = true,
    this.needsClarification = false,
    this.retrievalStatus = AssistantRetrievalStatus.notUsed,
    this.answerStatus = AssistantAnswerStatus.notUsed,
  });

  final List<AssistantAnswerSegment> segments;
  final List<AssistantAnswerReference> references;
  final AssistantSourceStatus sourceStatus;
  final bool isMock;
  final bool needsClarification;
  final AssistantRetrievalStatus retrievalStatus;
  final AssistantAnswerStatus answerStatus;

  String get plainText => segments.map((segment) => segment.text).join('\n');
}
