import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mujahid/shared/navigation/app_back_navigation.dart';

import '../../di/assistant_chat_cubit_factory.dart';
import '../../domain/entities/assistant_conversation.dart';
import '../state/assistant_cubit.dart';
import '../utils/assistant_arabic_datetime.dart';
import '../widgets/assistant_message_bubble.dart';
import '../widgets/assistant_message_composer.dart';
import '../widgets/assistant_toast.dart';
import '../widgets/assistant_welcome_panel.dart';

class AssistantChatPage extends StatelessWidget {
  const AssistantChatPage({super.key, this.cubitFactory});

  final AssistantCubit Function()? cubitFactory;

  @override
  Widget build(BuildContext context) {
    final appTheme = Theme.of(context);
    return Theme(
      data: appTheme.copyWith(
        textTheme: _regularAssistantTextTheme(
          appTheme.textTheme,
        ).apply(fontFamily: 'IBMPlexSansArabic'),
        primaryTextTheme: _regularAssistantTextTheme(
          appTheme.primaryTextTheme,
        ).apply(fontFamily: 'IBMPlexSansArabic'),
      ),
      child: BlocProvider(
        create: (_) {
          return (cubitFactory ?? AssistantChatCubitFactory.create)()
            ..loadConversations();
        },
        child: const _AssistantChatView(),
      ),
    );
  }
}

TextTheme _regularAssistantTextTheme(TextTheme textTheme) => textTheme.copyWith(
  displayLarge: textTheme.displayLarge?.copyWith(fontWeight: FontWeight.w400),
  displayMedium: textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w400),
  displaySmall: textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w400),
  headlineLarge: textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w400),
  headlineMedium: textTheme.headlineMedium?.copyWith(
    fontWeight: FontWeight.w400,
  ),
  headlineSmall: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w400),
  titleLarge: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w400),
  titleMedium: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w400),
  titleSmall: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w400),
  bodyLarge: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w400),
  bodyMedium: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w400),
  bodySmall: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w400),
  labelLarge: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w400),
  labelMedium: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w400),
  labelSmall: textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w400),
);

class _AssistantChatView extends StatefulWidget {
  const _AssistantChatView();

  @override
  State<_AssistantChatView> createState() => _AssistantChatViewState();
}

class _AssistantChatViewState extends State<_AssistantChatView> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _showConversationHistory() async {
    final cubit = context.read<AssistantCubit>();
    unawaited(cubit.loadConversations());
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => BlocBuilder<AssistantCubit, AssistantState>(
        bloc: cubit,
        builder: (context, state) => FractionallySizedBox(
          heightFactor: .62,
          child: _ConversationHistory(
            state: state,
            onSearch: cubit.searchHistory,
            onRetry: cubit.retryHistory,
            onSelected: (conversation) {
              Navigator.of(sheetContext).pop();
              cubit.openConversation(conversation.id);
            },
            onRename: cubit.rename,
            onDelete: cubit.delete,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cubit = context.read<AssistantCubit>();

    return Scaffold(
      backgroundColor: isDark ? scheme.surface : Colors.white,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? [
                    Color.alphaBlend(
                      scheme.primary.withValues(alpha: .055),
                      scheme.surface,
                    ),
                    scheme.surface,
                  ]
                : [Colors.white, Colors.white],
          ),
        ),
        child: BlocBuilder<AssistantCubit, AssistantState>(
          buildWhen: (previous, current) =>
              previous.messages.isEmpty != current.messages.isEmpty ||
              previous.isOpeningConversation != current.isOpeningConversation,
          builder: (context, pageState) => Stack(
            fit: StackFit.expand,
            children: [
              if (pageState.messages.isEmpty &&
                  !pageState.isOpeningConversation)
                const Positioned.fill(child: AssistantWelcomeBackground()),
              SafeArea(
                child: Column(
                  children: [
                    _AssistantHeader(
                      onHistory: _showConversationHistory,
                      onNewConversation: () {
                        _messageController.clear();
                        cubit.startNewConversation();
                      },
                    ),
                    Expanded(
                      child: BlocListener<AssistantCubit, AssistantState>(
                        listenWhen: (previous, current) =>
                            previous.messages.length !=
                                current.messages.length ||
                            previous.status != current.status,
                        listener: (context, state) {
                          if (state.messages.isNotEmpty) _scrollToLatest();
                        },
                        child: BlocBuilder<AssistantCubit, AssistantState>(
                          builder: (context, state) => AnimatedSwitcher(
                            duration: const Duration(milliseconds: 360),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                  opacity: animation,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, .025),
                                      end: Offset.zero,
                                    ).animate(animation),
                                    child: child,
                                  ),
                                ),
                            child: state.isOpeningConversation
                                ? const Center(
                                    child: CircularProgressIndicator(),
                                  )
                                : state.messages.isEmpty
                                ? AssistantWelcomePanel(
                                    key: const ValueKey('assistant-welcome'),
                                    onSuggestionSelected: (text) {
                                      _messageController.text = text;
                                      _messageController.selection =
                                          TextSelection.collapsed(
                                            offset: text.length,
                                          );
                                    },
                                  )
                                : _ConversationMessages(
                                    key: const ValueKey('assistant-messages'),
                                    controller: _scrollController,
                                    state: state,
                                  ),
                          ),
                        ),
                      ),
                    ),
                    BlocBuilder<AssistantCubit, AssistantState>(
                      buildWhen: (previous, current) =>
                          previous.status != current.status ||
                          previous.errorMessage != current.errorMessage ||
                          previous.pendingMessage != current.pendingMessage,
                      builder: (context, state) =>
                          state.status == AssistantStatus.failure &&
                              state.pendingMessage == null
                          ? _ErrorNotice(
                              message:
                                  state.errorMessage ?? 'حدث خطأ غير متوقع.',
                              onRetry: cubit.retry,
                            )
                          : const SizedBox.shrink(),
                    ),
                    BlocBuilder<AssistantCubit, AssistantState>(
                      buildWhen: (previous, current) =>
                          previous.status != current.status,
                      builder: (context, state) => AssistantMessageComposer(
                        controller: _messageController,
                        onSend: cubit.send,
                        isSending: state.status == AssistantStatus.sending,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssistantHeader extends StatelessWidget {
  const _AssistantHeader({
    required this.onHistory,
    required this.onNewConversation,
  });

  final VoidCallback onHistory;
  final VoidCallback onNewConversation;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(8, 5, 8, 5),
      child: SizedBox(
        height: 48,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'مساعد ',
                        style: TextStyle(color: scheme.onSurface),
                      ),
                      TextSpan(
                        text: 'مجاهد',
                        style: TextStyle(color: scheme.primary),
                      ),
                    ],
                  ),
                  textDirection: TextDirection.rtl,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(),
                ),
              ),
            ),
            Positioned(
              left: 0,
              child: IconButton(
                tooltip: 'العودة إلى الرئيسية',
                onPressed: () => appBack(context),
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  textDirection: TextDirection.ltr,
                ),
              ),
            ),
            Positioned(
              right: 48,
              child: IconButton(
                tooltip: 'محادثة جديدة',
                onPressed: onNewConversation,
                icon: const Icon(Icons.add_rounded),
              ),
            ),
            Positioned(
              right: 0,
              child: IconButton(
                tooltip: 'سجل المحادثات',
                onPressed: onHistory,
                icon: const Icon(Icons.history_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationHistory extends StatefulWidget {
  const _ConversationHistory({
    required this.state,
    required this.onSearch,
    required this.onRetry,
    required this.onSelected,
    required this.onRename,
    required this.onDelete,
  });

  final AssistantState state;
  final ValueChanged<String> onSearch;
  final VoidCallback onRetry;
  final ValueChanged<AssistantConversation> onSelected;
  final Future<bool> Function(String id, String title) onRename;
  final Future<bool> Function(String id) onDelete;

  @override
  State<_ConversationHistory> createState() => _ConversationHistoryState();
}

class _ConversationHistoryState extends State<_ConversationHistory> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'سجل المحادثات',
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            textDirection: TextDirection.rtl,
            onChanged: widget.onSearch,
            decoration: InputDecoration(
              hintText: 'ابحث في المحادثات والرسائل',
              hintStyle: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant.withValues(alpha: .55),
              ),
              prefixIcon: Icon(
                Icons.search_rounded,
                color: scheme.onSurfaceVariant.withValues(alpha: .6),
              ),
              suffixIcon: state.historyQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'مسح البحث',
                      onPressed: () {
                        _searchController.clear();
                        widget.onSearch('');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (state.isSearchingHistory)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (state.historyError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      state.historyError!,
                      textDirection: TextDirection.rtl,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.error,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onRetry,
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
          if (state.isLoadingHistory)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (state.visibleConversations.isEmpty)
            Expanded(
              child: Center(
                child: Text(
                  state.historyQuery.isEmpty
                      ? 'ستظهر محادثاتك هنا أثناء هذه الجلسة.'
                      : 'لا توجد محادثات تطابق البحث.',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant.withValues(alpha: .6),
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: state.visibleConversations.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: .55),
                ),
                itemBuilder: (context, index) {
                  final conversation = state.visibleConversations[index];
                  return Row(
                    children: [
                      Expanded(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            conversation.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.rtl,
                          ),
                          subtitle: Text(
                            '${conversation.messages.length} رسالة • ${formatAssistantArabicDateTime(conversation.updatedAt)}',
                            textDirection: TextDirection.rtl,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant.withValues(
                                alpha: .6,
                              ),
                            ),
                          ),
                          onTap: state.status == AssistantStatus.sending
                              ? null
                              : () => widget.onSelected(conversation),
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'إجراءات المحادثة',
                        enabled: state.status != AssistantStatus.sending,
                        onSelected: (action) async {
                          if (action == 'rename') {
                            final title = await _requestTitle(
                              context,
                              conversation.title,
                            );
                            if (title == null || !context.mounted) return;
                            final renamed = await widget.onRename(
                              conversation.id,
                              title,
                            );
                            if (context.mounted && renamed) {
                              showAssistantToast(
                                context,
                                '\u{62a}\u{645}\u{62a} \u{625}\u{639}\u{627}\u{62f}\u{629} \u{627}\u{644}\u{62a}\u{633}\u{645}\u{64a}\u{629}',
                              );
                            }
                          } else {
                            final confirmed = await _confirmDelete(context);
                            if (!confirmed || !context.mounted) return;
                            final deleted = await widget.onDelete(
                              conversation.id,
                            );
                            if (context.mounted && deleted) {
                              showAssistantToast(
                                context,
                                '\u{62a}\u{645} \u{62d}\u{630}\u{641} \u{627}\u{644}\u{645}\u{62d}\u{627}\u{62f}\u{62b}\u{629}',
                              );
                            }
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'rename',
                            child: Text('إعادة التسمية'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(
                              'حذف المحادثة',
                              style: TextStyle(color: scheme.error),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  ButtonStyle _dialogActionStyle(
    BuildContext context, {
    required bool destructive,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return FilledButton.styleFrom(
      backgroundColor: scheme.secondaryContainer,
      foregroundColor: destructive
          ? scheme.error
          : (isDark ? scheme.onSurface : scheme.primary),
      side: BorderSide(color: scheme.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: theme.textTheme.labelLarge,
    );
  }

  Future<String?> _requestTitle(BuildContext context, String initialTitle) {
    var updatedTitle = initialTitle;
    final formKey = GlobalKey<FormState>();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إعادة تسمية المحادثة'),
        content: Form(
          key: formKey,
          child: TextFormField(
            initialValue: initialTitle,
            autofocus: true,
            textDirection: TextDirection.rtl,
            maxLength: 60,
            decoration: const InputDecoration(labelText: 'اسم المحادثة'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'اكتب اسمًا للمحادثة.'
                : null,
            onSaved: (value) => updatedTitle = value!.trim(),
            onFieldSubmitted: (_) {
              if (formKey.currentState?.validate() ?? false) {
                formKey.currentState!.save();
                Navigator.pop(dialogContext, updatedTitle);
              }
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          FilledButton.tonal(
            style: _dialogActionStyle(dialogContext, destructive: false),
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                formKey.currentState!.save();
                Navigator.pop(dialogContext, updatedTitle);
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('حذف المحادثة؟'),
          content: const Text('سيتم حذف هذه المحادثة من سجل الجلسة.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            FilledButton.tonal(
              style: _dialogActionStyle(dialogContext, destructive: true),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('حذف'),
            ),
          ],
        ),
      ) ??
      false;
}

class _ConversationMessages extends StatelessWidget {
  const _ConversationMessages({
    super.key,
    required this.controller,
    required this.state,
  });

  final ScrollController controller;
  final AssistantState state;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView.builder(
          controller: controller,
          padding: const EdgeInsetsDirectional.fromSTEB(16, 18, 16, 20),
          itemCount:
              state.messages.length +
              (state.status == AssistantStatus.sending ||
                      (state.status == AssistantStatus.failure &&
                          state.pendingMessage != null)
                  ? 1
                  : 0),
          itemBuilder: (context, index) {
            if (index == state.messages.length) {
              if (state.status == AssistantStatus.sending) {
                return const _TypingIndicator();
              }
              return _ServiceUnavailableReply(
                onRetry: context.read<AssistantCubit>().retry,
              );
            }
            final message = state.messages[index];
            return TweenAnimationBuilder<double>(
              key: ValueKey(message.id),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) => Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, 10 * (1 - value)),
                  child: child,
                ),
              ),
              child: AssistantMessageBubble(
                message: message,
                onReport: (reason) => context
                    .read<AssistantCubit>()
                    .reportAnswer(messageId: message.id, reason: reason),
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _ServiceUnavailableReply extends StatelessWidget {
  const _ServiceUnavailableReply({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .84,
        ),
        margin: const EdgeInsetsDirectional.fromSTEB(4, 8, 4, 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark
              ? scheme.surfaceContainerHigh
              : scheme.surfaceContainerLow,
          borderRadius: const BorderRadiusDirectional.only(
            topStart: Radius.circular(21),
            topEnd: Radius.circular(21),
            bottomStart: Radius.circular(21),
            bottomEnd: Radius.circular(7),
          ),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: .75),
          ),
          boxShadow: [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: .05),
              blurRadius: 15,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              textDirection: TextDirection.ltr,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 17,
                  color: scheme.primary,
                ),
                const SizedBox(width: 7),
                Text(
                  'مساعد مجاهد',
                  textDirection: TextDirection.rtl,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'أعتذر، خدمة المساعد غير متاحة الآن. سيعود مساعد مجاهد قريبًا؛ يمكنك المحاولة مرة أخرى بعد قليل.',
              textDirection: TextDirection.rtl,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface,
                height: 1.7,
              ),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('إعادة المحاولة'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsetsDirectional.fromSTEB(4, 8, 4, 12),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: SizedBox(
          width: 22,
          height: 16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var index = 0; index < 3; index++)
                _TypingDot(delay: index * 140),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypingDot extends StatefulWidget {
  const _TypingDot({required this.delay});

  final int delay;

  @override
  State<_TypingDot> createState() => _TypingDotState();
}

class _TypingDotState extends State<_TypingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  )..repeat(reverse: true, period: Duration(milliseconds: 520 + widget.delay));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FadeTransition(
      opacity: Tween<double>(begin: .35, end: 1).animate(_controller),
      child: Container(
        width: 5,
        height: 5,
        decoration: BoxDecoration(
          color: scheme.primary,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _ErrorNotice extends StatelessWidget {
  const _ErrorNotice({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 14, 6),
      child: Material(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 7, 8, 7),
          child: Row(
            children: [
              Icon(Icons.error_outline_rounded, color: scheme.onErrorContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  textDirection: TextDirection.rtl,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onErrorContainer,
                  ),
                ),
              ),
              TextButton(
                onPressed: onRetry,
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
