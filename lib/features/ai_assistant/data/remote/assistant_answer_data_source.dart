import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../domain/entities/assistant_answer.dart';
import '../../domain/entities/assistant_request_exception.dart';
import '../../domain/entities/assistant_message.dart';

typedef AssistantTokenProvider = Future<String?> Function();

abstract interface class AssistantAnswerDataSource {
  Future<AssistantAnswer> answer(
    String question, {
    List<AssistantMessage> conversationHistory = const [],
  });
}

class AssistantApiException extends AssistantRequestException {
  const AssistantApiException(super.message, {this.statusCode, this.code});

  final int? statusCode;
  final String? code;
}

class HttpAssistantAnswerDataSource implements AssistantAnswerDataSource {
  HttpAssistantAnswerDataSource({
    required this.baseUrl,
    http.Client? client,
    AssistantTokenProvider? tokenProvider,
    this.timeout = const Duration(minutes: 7),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _tokenProvider = tokenProvider;

  final String baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final AssistantTokenProvider? _tokenProvider;
  final Duration timeout;

  @override
  Future<AssistantAnswer> answer(
    String question, {
    List<AssistantMessage> conversationHistory = const [],
  }) async {
    final cleanQuestion = question.trim();
    if (cleanQuestion.length < 3 || cleanQuestion.length > 2000) {
      throw const AssistantApiException('السؤال يجب أن يكون بين 3 و2000 حرف.');
    }

    final Uri endpoint;
    try {
      final base = Uri.parse(baseUrl);
      if (!base.hasScheme ||
          !const {'http', 'https'}.contains(base.scheme) ||
          base.host.isEmpty) {
        throw const FormatException();
      }
      endpoint = base.replace(
        path:
            '${base.path.replaceFirst(RegExp(r'/+$'), '')}/v1/assistant/answer',
        query: null,
        fragment: null,
      );
    } on FormatException {
      throw const AssistantApiException('عنوان خدمة المساعد غير مضبوط.');
    }

    final headers = <String, String>{'content-type': 'application/json'};
    try {
      final token = await _tokenProvider?.call();
      if (token != null && token.isNotEmpty) {
        headers['authorization'] = 'Bearer $token';
      }
      final response = await _client
          .post(
            endpoint,
            headers: headers,
            body: jsonEncode({
              'question': cleanQuestion,
              'conversationHistory': conversationHistory
                  .where((message) => message.text.trim().isNotEmpty)
                  .toList(growable: false)
                  .reversed
                  .take(8)
                  .toList(growable: false)
                  .reversed
                  .map(
                    (message) => {
                      'role': message.role.name,
                      'text': message.text.trim().substring(
                        0,
                        message.text.trim().length > 2000
                            ? 2000
                            : message.text.trim().length,
                      ),
                    },
                  )
                  .toList(growable: false),
            }),
          )
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final error = _decodeError(response.body);
        throw AssistantApiException(
          error.message,
          statusCode: response.statusCode,
          code: error.code,
        );
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Response must be an object');
      }
      return _parseAnswer(decoded);
    } on AssistantApiException {
      rethrow;
    } on TimeoutException {
      throw const AssistantApiException(
        'انتهت مهلة الاتصال بالمساعد. حاول مجددًا.',
      );
    } on SocketException {
      throw const AssistantApiException(
        'تعذر الاتصال بخدمة المساعد. تحقق من الاتصال وحاول مجددًا.',
      );
    } on IOException {
      throw const AssistantApiException(
        'تعذر الاتصال بخدمة المساعد. تحقق من الاتصال وحاول مجددًا.',
      );
    } on http.ClientException {
      throw const AssistantApiException(
        'تعذر الاتصال بخدمة المساعد. تحقق من الاتصال وحاول مجددًا.',
      );
    } on FormatException {
      throw const AssistantApiException(
        'استجابة خدمة المساعد غير مطابقة للعقد.',
      );
    }
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}

AssistantAnswer _parseAnswer(Map<String, dynamic> json) {
  final rawSegments = json['segments'];
  final rawReferences = json['references'];
  if (rawSegments is! List || rawReferences is! List) {
    throw const FormatException('Missing segments or references');
  }
  if (rawSegments.isEmpty) {
    throw const FormatException('Answer must contain at least one segment');
  }
  final isMock = _requiredBool(json, 'isMock');
  if (isMock) {
    throw const AssistantApiException(
      'أعاد الخادم إجابة تجريبية؛ لم تُعرض باعتبارها إجابة حقيقية.',
    );
  }
  final sourceStatus = _enumValue(json, 'sourceStatus', {
    'available': AssistantSourceStatus.available,
    'unavailable': AssistantSourceStatus.unavailable,
  });
  final retrievalStatus = _enumValue(json, 'retrievalStatus', {
    'not_used': AssistantRetrievalStatus.notUsed,
    'unavailable': AssistantRetrievalStatus.unavailable,
    'no_results': AssistantRetrievalStatus.noResults,
    'insufficient_evidence': AssistantRetrievalStatus.insufficientEvidence,
    'conflicting_evidence': AssistantRetrievalStatus.conflictingEvidence,
    'clarification_required': AssistantRetrievalStatus.clarificationRequired,
    'sufficient': AssistantRetrievalStatus.sufficient,
  });
  final answerStatus = _enumValue(json, 'answerStatus', {
    'not_used': AssistantAnswerStatus.notUsed,
    'conversational': AssistantAnswerStatus.conversational,
    'answered': AssistantAnswerStatus.answered,
    'clarification_required': AssistantAnswerStatus.clarificationRequired,
    'abstained': AssistantAnswerStatus.abstained,
  });

  final segments = rawSegments
      .map((item) {
        if (item is! Map<String, dynamic> || item['text'] is! String) {
          throw const FormatException('Invalid answer segment');
        }
        const types = {
          'heading': AssistantAnswerSegmentType.heading,
          'paragraph': AssistantAnswerSegmentType.paragraph,
          'bullet': AssistantAnswerSegmentType.bullet,
          'quotation': AssistantAnswerSegmentType.quotation,
          'quranVerse': AssistantAnswerSegmentType.quranVerse,
          'hadith': AssistantAnswerSegmentType.hadith,
          'explanation': AssistantAnswerSegmentType.explanation,
        };
        final type = types[item['type']];
        if (type == null) throw const FormatException('Unknown segment type');
        final rawIds = item['evidenceIds'];
        if (rawIds != null &&
            (rawIds is! List ||
                rawIds.any((id) => id is! String) ||
                rawIds.toSet().length != rawIds.length)) {
          throw const FormatException('Invalid evidence IDs');
        }
        return AssistantAnswerSegment(
          type: type,
          text: item['text'] as String,
          evidenceIds: List.unmodifiable(
            (rawIds as List? ?? const []).cast<String>(),
          ),
        );
      })
      .toList(growable: false);

  final references = rawReferences
      .map((item) {
        if (item is! Map<String, dynamic> ||
            item['title'] is! String ||
            item['details'] is! String) {
          throw const FormatException('Invalid source reference');
        }
        final locator = item['locator'];
        if (locator != null && locator is! Map<String, dynamic>) {
          throw const FormatException('Invalid source locator');
        }
        return AssistantAnswerReference(
          title: item['title'] as String,
          details: item['details'] as String,
          isMock: _requiredBool(item, 'isMock'),
          sourceId: _optionalString(item, 'sourceId'),
          sourceWorkId: _optionalString(item, 'sourceWorkId'),
          sourceEditionId: _optionalString(item, 'sourceEditionId'),
          quotedText: _optionalString(item, 'quotedText'),
          position: _optionalString(item, 'position'),
          sourceType: _optionalString(item, 'sourceType'),
          workType: _optionalString(item, 'workType'),
          locator: locator == null
              ? null
              : Map.unmodifiable(
                  (locator as Map<String, dynamic>).cast<String, Object?>(),
                ),
          hadithNumber: _optionalString(item, 'hadithNumber'),
          numberingScheme: _optionalString(item, 'numberingScheme'),
          bookReference: _optionalString(item, 'bookReference'),
          chapterReference: _optionalString(item, 'chapterReference'),
          surahNumber: _optionalInt(item, 'surahNumber'),
          ayahNumber: _optionalInt(item, 'ayahNumber'),
        );
      })
      .toList(growable: false);

  final answer = AssistantAnswer(
    segments: List.unmodifiable(segments),
    references: List.unmodifiable(references),
    sourceStatus: sourceStatus,
    isMock: false,
    needsClarification: _requiredBool(json, 'needsClarification'),
    retrievalStatus: retrievalStatus,
    answerStatus: answerStatus,
  );
  _validateAnswerContract(answer);
  return answer;
}

void _validateAnswerContract(AssistantAnswer answer) {
  if (answer.answerStatus == AssistantAnswerStatus.answered) {
    if (answer.retrievalStatus != AssistantRetrievalStatus.sufficient ||
        answer.sourceStatus != AssistantSourceStatus.available ||
        answer.needsClarification) {
      throw const FormatException('Inconsistent answered status');
    }
    if (answer.segments.any((segment) => segment.evidenceIds.isEmpty)) {
      throw const FormatException('Answered segment is not grounded');
    }
    final segmentIds = answer.segments
        .expand((segment) => segment.evidenceIds)
        .toSet();
    final referenceIds = answer.references
        .map((reference) => reference.sourceId)
        .toSet();
    if (answer.references.isEmpty ||
        referenceIds.contains(null) ||
        segmentIds.length != referenceIds.length ||
        !segmentIds.containsAll(referenceIds) ||
        !referenceIds.containsAll(segmentIds) ||
        answer.references.any(
          (reference) =>
              reference.sourceWorkId == null ||
              reference.sourceEditionId == null ||
              reference.isMock,
        )) {
      throw const FormatException('References do not match answer evidence');
    }
  }
  if (answer.answerStatus == AssistantAnswerStatus.abstained &&
      (answer.references.isNotEmpty ||
          answer.segments.any((segment) => segment.evidenceIds.isNotEmpty) ||
          answer.needsClarification)) {
    throw const FormatException('Abstained response claims evidence');
  }
  if (answer.answerStatus == AssistantAnswerStatus.clarificationRequired &&
      !answer.needsClarification) {
    throw const FormatException('Clarification response is inconsistent');
  }
}

T _enumValue<T>(Map<String, dynamic> json, String key, Map<String, T> names) {
  final raw = json[key];
  final value = names[raw];
  if (value == null) throw FormatException('Invalid $key');
  return value;
}

bool _requiredBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! bool) throw FormatException('Invalid $key');
  return value;
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! String) throw FormatException('Invalid $key');
  return value;
}

int? _optionalInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! int) throw FormatException('Invalid $key');
  return value;
}

({String message, String? code}) _decodeError(String body) {
  try {
    final decoded = jsonDecode(body);
    final error = decoded is Map ? decoded['error'] : null;
    if (error is Map) {
      final code = error['code'] is String ? error['code'] as String : null;
      return (message: _friendlyError(code), code: code);
    }
  } on FormatException {
    // HTTP status still provides a safe user-facing failure below.
  }
  return (
    message: 'تعذر على خدمة المساعد معالجة الطلب. حاول مجددًا.',
    code: null,
  );
}

String _friendlyError(String? code) => switch (code) {
  'validation_error' => 'تعذر قبول السؤال. راجع طوله ثم حاول مجددًا.',
  'provider_timeout' => 'تأخر إنشاء الإجابة. حاول مجددًا.',
  'provider_unavailable' ||
  'rate_limit_exceeded' => 'خدمة المساعد مشغولة مؤقتًا. حاول بعد قليل.',
  _ => 'تعذر على خدمة المساعد معالجة الطلب. حاول مجددًا.',
};
