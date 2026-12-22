import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/entities/assistant_answer.dart';
import '../../domain/entities/assistant_message.dart';
import '../utils/assistant_arabic_datetime.dart';
import 'assistant_toast.dart';

class AssistantMessageBubble extends StatelessWidget {
  const AssistantMessageBubble({
    super.key,
    required this.message,
    this.onReport,
  });

  final AssistantMessage message;
  final Future<bool> Function(String reason)? onReport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isUser = message.isFromUser;
    final timestamp = formatAssistantArabicTime(message.createdAt);
    final maxWidth = math.min(MediaQuery.sizeOf(context).width * .88, 760.0);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!isUser) ...[
                    _AssistantIdentity(scheme: scheme),
                    const SizedBox(height: 6),
                  ],
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: isUser
                          ? scheme.primary
                          : theme.brightness == Brightness.dark
                          ? scheme.surfaceContainerHigh
                          : scheme.surfaceContainerLow,
                      borderRadius: BorderRadiusDirectional.only(
                        topStart: const Radius.circular(21),
                        topEnd: const Radius.circular(21),
                        bottomStart: Radius.circular(isUser ? 6 : 21),
                        bottomEnd: Radius.circular(isUser ? 21 : 6),
                      ),
                      border: Border.all(
                        color: isUser
                            ? scheme.primary.withValues(alpha: .55)
                            : scheme.outlineVariant.withValues(alpha: .72),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: scheme.shadow.withValues(alpha: .055),
                          blurRadius: 16,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        17,
                        14,
                        17,
                        13,
                      ),
                      child: isUser
                          ? Text(
                              message.text,
                              textDirection: TextDirection.rtl,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onPrimary,
                                height: 1.75,
                              ),
                            )
                          : message.answer == null
                          ? _FormattedAnswer(text: message.text)
                          : _StructuredAnswer(answer: message.answer!),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: 7,
                end: 7,
                top: 4,
              ),
              child: Text(
                timestamp,
                textDirection: TextDirection.rtl,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant.withValues(alpha: .62),
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          if (!isUser) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: _SourcesPanel(
                  text: message.text,
                  answer: message.answer,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: _MessageActions(message: message, onReport: onReport),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AssistantIdentity extends StatelessWidget {
  const _AssistantIdentity({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 4),
    child: Row(
      textDirection: TextDirection.ltr,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 25,
          height: 25,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.primaryContainer,
          ),
          child: Icon(
            Icons.auto_awesome_rounded,
            size: 14,
            color: scheme.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: 7),
        Text(
          'مساعد مجاهد',
          textDirection: TextDirection.rtl,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _StructuredAnswer extends StatelessWidget {
  const _StructuredAnswer({required this.answer});

  final AssistantAnswer answer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (answer.needsClarification)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              margin: const EdgeInsets.only(bottom: 9),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.secondaryContainer.withValues(alpha: .48),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'السؤال يحتاج توضيحًا',
                textDirection: TextDirection.rtl,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        for (final segment in answer.segments)
          switch (segment.type) {
            AssistantAnswerSegmentType.heading => _AnswerHeading(
              text: segment.text,
            ),
            AssistantAnswerSegmentType.bullet => _AnswerBullet(
              text: segment.text,
            ),
            AssistantAnswerSegmentType.quotation => _QuoteBlock(
              text: segment.text,
            ),
            AssistantAnswerSegmentType.quranVerse => _MockScriptureBlock(
              text: segment.text,
            ),
            AssistantAnswerSegmentType.hadith => _MockScriptureBlock(
              text: segment.text,
            ),
            AssistantAnswerSegmentType.paragraph ||
            AssistantAnswerSegmentType.explanation => _AnswerParagraph(
              text: segment.text,
            ),
          },
      ],
    );
  }
}

class _MockScriptureBlock extends StatelessWidget {
  const _MockScriptureBlock({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          scheme.primary.withValues(
            alpha: theme.brightness == Brightness.dark ? .16 : .055,
          ),
          scheme.surface,
        ),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: scheme.primary.withValues(alpha: .12)),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: scheme.onSurface,
          height: 1.7,
        ),
      ),
    );
  }
}

class _FormattedAnswer extends StatelessWidget {
  const _FormattedAnswer({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    final widgets = <Widget>[];
    var readingSources = false;
    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (RegExp(r'^(المصادر|المراجع|المصدر)\s*[:：]').hasMatch(line)) {
        readingSources = true;
        continue;
      }
      if (readingSources && line.isNotEmpty) {
        if (line.startsWith('- ') || line.startsWith('• ')) continue;
        readingSources = false;
      }
      if (line.isEmpty) {
        if (widgets.isNotEmpty && widgets.last is! SizedBox) {
          widgets.add(const SizedBox(height: 7));
        }
      } else if (line.startsWith('### ')) {
        widgets.add(
          _AnswerHeading(text: line.substring(4).replaceAll('**', '')),
        );
      } else if (line.startsWith('> ') ||
          line.startsWith('﴿') ||
          line.startsWith('«')) {
        widgets.add(
          _QuoteBlock(text: line.startsWith('> ') ? line.substring(2) : line),
        );
      } else if (line.startsWith('- ') || line.startsWith('• ')) {
        widgets.add(_AnswerBullet(text: line.substring(2)));
      } else if (RegExp(r'^[0-9٠-٩]+[.)-]').hasMatch(line)) {
        widgets.add(
          _AnswerBullet(
            text: line.replaceFirst(RegExp(r'^[0-9٠-٩]+[.)-] ?'), ''),
          ),
        );
      } else {
        widgets.add(_AnswerParagraph(text: line));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widgets,
    );
  }
}

class _AnswerHeading extends StatelessWidget {
  const _AnswerHeading({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Text(
      text,
      textDirection: TextDirection.rtl,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

class _AnswerParagraph extends StatelessWidget {
  const _AnswerParagraph({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pieces = text.split('**');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text.rich(
        TextSpan(
          children: [
            for (var index = 0; index < pieces.length; index++)
              TextSpan(
                text: pieces[index],
                style: index.isOdd ? const TextStyle() : null,
              ),
          ],
        ),
        textDirection: TextDirection.rtl,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: scheme.onSurface,
          height: 1.72,
        ),
      ),
    );
  }
}

class _AnswerBullet extends StatelessWidget {
  const _AnswerBullet({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(2, 3, 0, 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        textDirection: TextDirection.rtl,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Icon(Icons.circle, size: 6, color: scheme.secondary),
          ),
          const SizedBox(width: 9),
          Expanded(child: _AnswerParagraph(text: text)),
        ],
      ),
    );
  }
}

class _QuoteBlock extends StatelessWidget {
  const _QuoteBlock({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 14, 10),
      decoration: BoxDecoration(
        color: isDark ? scheme.surface : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: BorderDirectional(
          start: BorderSide(color: scheme.secondary, width: 3),
        ),
      ),
      child: Text(
        text,
        textDirection: TextDirection.rtl,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: scheme.onSurface, height: 1.8),
      ),
    );
  }
}

class _SourcesPanel extends StatelessWidget {
  const _SourcesPanel({required this.text, required this.answer});

  final String text;
  final AssistantAnswer? answer;

  List<String> _extractSources() {
    final sources = <String>[];
    final labels = [
      '\u{627}\u{644}\u{645}\u{635}\u{627}\u{62f}\u{631}',
      '\u{627}\u{644}\u{645}\u{631}\u{627}\u{62c}\u{639}',
      '\u{627}\u{644}\u{645}\u{635}\u{62f}\u{631}',
    ].join('|');
    final startPattern = RegExp('^($labels)\\s*:');
    final prefixPattern = RegExp('^($labels)\\s*:\\s*');
    var readingSources = false;
    for (final rawLine in text.split('\n')) {
      final line = rawLine.trim();
      if (startPattern.hasMatch(line)) {
        readingSources = true;
        final value = line.replaceFirst(prefixPattern, '');
        if (value.isNotEmpty) sources.add(value);
      } else if (readingSources && line.isNotEmpty) {
        sources.add(
          line.startsWith('- ') || line.startsWith('\u{2022} ')
              ? line.substring(2)
              : line,
        );
      } else if (line.isEmpty) {
        readingSources = false;
      }
    }
    return sources;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final references = answer?.references ?? const <AssistantAnswerReference>[];
    final hasStructuredAnswer = answer != null;
    final textSources = _extractSources();
    return Container(
      margin: const EdgeInsetsDirectional.only(start: 7, end: 7, top: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: theme.brightness == Brightness.dark
            ? scheme.surfaceContainerHighest.withValues(alpha: .38)
            : scheme.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .8)),
      ),
      child: hasStructuredAnswer && references.isNotEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      size: 20,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '\u{627}\u{644}\u{645}\u{635}\u{627}\u{62f}\u{631} \u{648}\u{627}\u{644}\u{645}\u{631}\u{627}\u{62c}\u{639}',
                        textDirection: TextDirection.rtl,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: .09),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        references.length.toString(),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Container(
                  padding: const EdgeInsetsDirectional.fromSTEB(11, 10, 11, 10),
                  decoration: BoxDecoration(
                    color: theme.brightness == Brightness.dark
                        ? scheme.surface
                        : scheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: .65),
                    ),
                  ),
                  child: Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      Icon(
                        Icons.menu_book_outlined,
                        size: 21,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              references.first.title,
                              textDirection: TextDirection.rtl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              references.first.details,
                              textDirection: TextDirection.rtl,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 9),
                OutlinedButton.icon(
                  onPressed: () => _showSources(context, references),
                  icon: const Icon(Icons.library_books_outlined, size: 18),
                  label: Text(
                    '\u{627}\u{644}\u{645}\u{635}\u{627}\u{62f}\u{631} \u{648}\u{627}\u{644}\u{645}\u{631}\u{627}\u{62c}\u{639} (${references.length})',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.primary,
                    side: BorderSide(
                      color: scheme.primary.withValues(alpha: .35),
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ],
            )
          : Text(
              hasStructuredAnswer &&
                      answer!.sourceStatus == AssistantSourceStatus.unavailable
                  ? '\u{644}\u{627} \u{62a}\u{62a}\u{648}\u{641}\u{631} \u{645}\u{635}\u{627}\u{62f}\u{631} \u{645}\u{648}\u{62b}\u{648}\u{642}\u{629} \u{644}\u{647}\u{630}\u{647} \u{627}\u{644}\u{625}\u{62c}\u{627}\u{628}\u{629}.'
                  : textSources.isEmpty
                  ? '\u{644}\u{627} \u{62a}\u{62a}\u{648}\u{641}\u{631} \u{645}\u{635}\u{627}\u{62f}\u{631} \u{645}\u{648}\u{62b}\u{648}\u{642}\u{629} \u{644}\u{647}\u{630}\u{647} \u{627}\u{644}\u{625}\u{62c}\u{627}\u{628}\u{629}.'
                  : textSources.join(String.fromCharCode(10)),
              textDirection: TextDirection.rtl,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
    );
  }

  void _showSources(
    BuildContext context,
    List<AssistantAnswerReference> references,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: .76,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                textDirection: TextDirection.rtl,
                children: [
                  Icon(
                    Icons.menu_book_rounded,
                    size: 25,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      '\u{627}\u{644}\u{645}\u{635}\u{627}\u{62f}\u{631} \u{648}\u{627}\u{644}\u{645}\u{631}\u{627}\u{62c}\u{639}',
                      textDirection: TextDirection.rtl,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  itemCount: references.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final reference = references[index];
                    return Material(
                      color: theme.brightness == Brightness.dark
                          ? scheme.surfaceContainerHighest.withValues(alpha: .5)
                          : scheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _showReferenceDetails(context, reference),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: scheme.outlineVariant.withValues(
                                alpha: .8,
                              ),
                            ),
                          ),
                          child: Row(
                            textDirection: TextDirection.rtl,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 42,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(alpha: .09),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(
                                  Icons.menu_book_rounded,
                                  color: scheme.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      textDirection: TextDirection.rtl,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            reference.title,
                                            textDirection: TextDirection.rtl,
                                            style: theme.textTheme.titleSmall,
                                          ),
                                        ),
                                        if (reference.isMock) ...[
                                          const SizedBox(width: 7),
                                          Icon(
                                            Icons.info_outline_rounded,
                                            size: 17,
                                            color: scheme.primary,
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      reference.details,
                                      textDirection: TextDirection.rtl,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                            height: 1.45,
                                          ),
                                    ),
                                    const SizedBox(height: 9),
                                    Icon(
                                      Icons.open_in_new_rounded,
                                      size: 16,
                                      color: scheme.primary,
                                      textDirection: TextDirection.rtl,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showReferenceDetails(
    BuildContext context,
    AssistantAnswerReference reference,
  ) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(22, 8, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              reference.title,
              textDirection: TextDirection.rtl,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (reference.isMock) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  reference.details,
                  textDirection: TextDirection.rtl,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 8),
              Text(reference.details, textDirection: TextDirection.rtl),
            ],
          ],
        ),
      ),
    );
  }
}

class _MessageActions extends StatelessWidget {
  const _MessageActions({required this.message, required this.onReport});

  final AssistantMessage message;
  final Future<bool> Function(String reason)? onReport;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: message.text));
    if (!context.mounted) return;
    showAssistantToast(
      context,
      '\u{62a}\u{645} \u{646}\u{633}\u{62e} \u{627}\u{644}\u{625}\u{62c}\u{627}\u{628}\u{629}',
    );
  }

  Future<void> _report(BuildContext context) async {
    const reasons = [
      'معلومة غير دقيقة',
      'مصدر أو توثيق غير كافٍ',
      'إجابة غير مناسبة',
      'سبب آخر',
    ];
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReportReasonSheet(reasons: reasons),
    );
    if (reason == null || onReport == null || !context.mounted) return;
    final success = await onReport!(reason);
    if (!context.mounted) return;
    showAssistantToast(
      context,
      success
          ? '\u{62a}\u{645} \u{627}\u{644}\u{625}\u{628}\u{644}\u{627}\u{63a} \u{639}\u{646} \u{627}\u{644}\u{625}\u{62c}\u{627}\u{628}\u{629}'
          : '\u{62a}\u{639}\u{630}\u{651}\u{631} \u{627}\u{644}\u{625}\u{628}\u{644}\u{627}\u{63a} \u{639}\u{646} \u{627}\u{644}\u{625}\u{62c}\u{627}\u{628}\u{629}',
      icon: success ? Icons.check_rounded : Icons.error_outline_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 5, top: 3),
      child: Wrap(
        spacing: 1,
        children: [
          _ActionIcon(
            icon: Icons.copy_rounded,
            tooltip: 'نسخ الإجابة',
            onPressed: () => _copy(context),
          ),
          _ActionIcon(
            icon: Icons.flag_outlined,
            tooltip: 'الإبلاغ عن الإجابة',
            onPressed: () => _report(context),
          ),
        ],
      ),
    );
  }
}

class _ReportReasonSheet extends StatefulWidget {
  const _ReportReasonSheet({required this.reasons});
  final List<String> reasons;
  @override
  State<_ReportReasonSheet> createState() => _ReportReasonSheetState();
}

class _ReportReasonSheetState extends State<_ReportReasonSheet> {
  late String selected = widget.reasons.first;
  final details = TextEditingController();
  String? error;
  @override
  void dispose() {
    details.dispose();
    super.dispose();
  }

  void submit() {
    if (selected == 'سبب آخر' && details.text.trim().isEmpty) {
      setState(() => error = 'اكتب سبب الإبلاغ من فضلك.');
      return;
    }
    Navigator.pop(
      context,
      selected == 'سبب آخر' ? details.text.trim() : selected,
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        22,
        8,
        22,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'الإبلاغ عن الإجابة',
            textDirection: TextDirection.rtl,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          const Text(
            'اختر السبب الأقرب لملاحظتك.',
            textDirection: TextDirection.rtl,
          ),
          RadioGroup<String>(
            groupValue: selected,
            onChanged: (value) => setState(() {
              selected = value ?? selected;
              error = null;
            }),
            child: Column(
              children: [
                for (final reason in widget.reasons)
                  RadioListTile<String>(
                    value: reason,
                    title: Text(reason, textDirection: TextDirection.rtl),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
              ],
            ),
          ),
          if (selected == 'سبب آخر') ...[
            TextField(
              controller: details,
              minLines: 2,
              maxLines: 4,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(
                hintText: 'اكتب سبب الإبلاغ',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) {
                if (error != null) setState(() => error = null);
              },
            ),
            if (error != null)
              Text(
                error!,
                textDirection: TextDirection.rtl,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 8),
          ],
          FilledButton(onPressed: submit, child: const Text('إرسال البلاغ')),
        ],
      ),
    ),
  );
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      padding: const EdgeInsets.all(8),
      style: IconButton.styleFrom(foregroundColor: scheme.onSurfaceVariant),
      icon: Icon(icon, size: 17),
    );
  }
}
