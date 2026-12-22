import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/assistant_conversation.dart';
import '../../domain/entities/assistant_message.dart';
import '../../domain/entities/assistant_request_exception.dart';
import '../../domain/use_cases/create_assistant_conversation.dart';
import '../../domain/use_cases/delete_assistant_conversation.dart';
import '../../domain/use_cases/get_assistant_conversation.dart';
import '../../domain/use_cases/get_assistant_conversations.dart';
import '../../domain/use_cases/rename_assistant_conversation.dart';
import '../../domain/use_cases/report_assistant_answer.dart';
import '../../domain/use_cases/search_assistant_conversations.dart';
import '../../domain/use_cases/send_assistant_message.dart';

enum AssistantStatus { initial, ready, sending, failure }

class AssistantState {
  const AssistantState({
    this.status = AssistantStatus.initial,
    this.conversations = const [],
    this.currentConversation,
    this.pendingMessage,
    this.errorMessage,
    this.isLoadingHistory = false,
    this.isSearchingHistory = false,
    this.isOpeningConversation = false,
    this.failedConversationId,
    this.historyQuery = '',
    this.searchResults = const [],
    this.historyError,
    this.reportReasons = const {},
    this.isReporting = false,
  });

  final AssistantStatus status;
  final List<AssistantConversation> conversations;
  final AssistantConversation? currentConversation;
  final String? pendingMessage;
  final String? errorMessage;
  final bool isLoadingHistory;
  final bool isSearchingHistory;
  final bool isOpeningConversation;
  final String? failedConversationId;
  final String historyQuery;
  final List<AssistantConversation> searchResults;
  final String? historyError;
  final Map<String, String> reportReasons;
  final bool isReporting;

  List<AssistantMessage> get messages =>
      currentConversation?.messages ?? const [];

  List<AssistantConversation> get visibleConversations =>
      historyQuery.isEmpty ? conversations : searchResults;

  AssistantState copyWith({
    AssistantStatus? status,
    List<AssistantConversation>? conversations,
    AssistantConversation? currentConversation,
    bool clearCurrentConversation = false,
    String? pendingMessage,
    bool clearPendingMessage = false,
    String? errorMessage,
    bool clearError = false,
    bool? isLoadingHistory,
    bool? isSearchingHistory,
    bool? isOpeningConversation,
    String? failedConversationId,
    bool clearFailedConversationId = false,
    String? historyQuery,
    List<AssistantConversation>? searchResults,
    String? historyError,
    bool clearHistoryError = false,
    Map<String, String>? reportReasons,
    bool? isReporting,
  }) => AssistantState(
    status: status ?? this.status,
    conversations: conversations ?? this.conversations,
    currentConversation: clearCurrentConversation
        ? null
        : currentConversation ?? this.currentConversation,
    pendingMessage: clearPendingMessage
        ? null
        : pendingMessage ?? this.pendingMessage,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    isLoadingHistory: isLoadingHistory ?? this.isLoadingHistory,
    isSearchingHistory: isSearchingHistory ?? this.isSearchingHistory,
    isOpeningConversation: isOpeningConversation ?? this.isOpeningConversation,
    failedConversationId: clearFailedConversationId
        ? null
        : failedConversationId ?? this.failedConversationId,
    historyQuery: historyQuery ?? this.historyQuery,
    searchResults: searchResults ?? this.searchResults,
    historyError: clearHistoryError ? null : historyError ?? this.historyError,
    reportReasons: reportReasons ?? this.reportReasons,
    isReporting: isReporting ?? this.isReporting,
  );
}

class AssistantCubit extends Cubit<AssistantState> {
  AssistantCubit({
    required GetAssistantConversations getConversations,
    required SearchAssistantConversations searchConversations,
    required GetAssistantConversation getConversation,
    required CreateAssistantConversation createConversation,
    required RenameAssistantConversation renameConversation,
    required DeleteAssistantConversation deleteConversation,
    required ReportAssistantAnswer reportAnswer,
    required SendAssistantMessage sendMessage,
  }) : _getConversations = getConversations,
       _searchConversations = searchConversations,
       _getConversation = getConversation,
       _createConversation = createConversation,
       _renameConversation = renameConversation,
       _deleteConversation = deleteConversation,
       _reportAnswer = reportAnswer,
       _sendMessage = sendMessage,
       super(const AssistantState());

  final GetAssistantConversations _getConversations;
  final SearchAssistantConversations _searchConversations;
  final GetAssistantConversation _getConversation;
  final CreateAssistantConversation _createConversation;
  final RenameAssistantConversation _renameConversation;
  final DeleteAssistantConversation _deleteConversation;
  final ReportAssistantAnswer _reportAnswer;
  final SendAssistantMessage _sendMessage;
  Future<bool> Function()? _retryHistoryOperation;

  Future<void> loadConversations() async {
    _retryHistoryOperation = null;
    emit(state.copyWith(isLoadingHistory: true, clearHistoryError: true));
    try {
      final conversations = await _getConversations();
      emit(
        state.copyWith(
          isLoadingHistory: false,
          isSearchingHistory: false,
          conversations: conversations,
          searchResults: const [],
          historyQuery: '',
          clearHistoryError: true,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          isLoadingHistory: false,
          isSearchingHistory: false,
          historyError: 'تعذّر تحميل سجل المحادثات. حاول مرة أخرى.',
        ),
      );
    }
  }

  Future<void> searchHistory(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      emit(
        state.copyWith(
          historyQuery: '',
          searchResults: const [],
          isSearchingHistory: false,
          clearHistoryError: true,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        historyQuery: trimmed,
        searchResults: const [],
        isSearchingHistory: true,
        clearHistoryError: true,
      ),
    );
    try {
      final results = await _searchConversations(trimmed);
      if (state.historyQuery != trimmed) return;
      emit(state.copyWith(searchResults: results, isSearchingHistory: false));
    } catch (_) {
      _retryHistoryOperation = null;
      emit(
        state.copyWith(
          isSearchingHistory: false,
          historyError: 'تعذّر البحث في المحادثات.',
        ),
      );
    }
  }

  void startNewConversation() {
    if (state.status == AssistantStatus.sending) return;
    emit(
      state.copyWith(
        status: AssistantStatus.ready,
        clearCurrentConversation: true,
        clearPendingMessage: true,
        clearError: true,
        clearFailedConversationId: true,
      ),
    );
  }

  Future<void> openConversation(String id) async {
    if (state.status == AssistantStatus.sending) return;
    emit(state.copyWith(isOpeningConversation: true, clearError: true));
    try {
      final conversation = await _getConversation(id);
      if (conversation == null) {
        emit(state.copyWith(isOpeningConversation: false));
        return;
      }
      emit(
        state.copyWith(
          status: AssistantStatus.ready,
          currentConversation: conversation,
          isOpeningConversation: false,
          clearPendingMessage: true,
          clearError: true,
          clearFailedConversationId: true,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: AssistantStatus.failure,
          isOpeningConversation: false,
          failedConversationId: id,
          errorMessage: 'تعذّر فتح المحادثة. حاول مرة أخرى.',
        ),
      );
    }
  }

  Future<bool> rename(String id, String title) async {
    if (state.status == AssistantStatus.sending &&
        state.currentConversation?.id == id) {
      return false;
    }
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return false;
    try {
      final updated = await _renameConversation(id: id, title: cleanTitle);
      if (updated == null) return false;
      emit(
        state.copyWith(
          conversations: _replaceConversation(state.conversations, updated),
          searchResults: _replaceConversation(state.searchResults, updated),
          currentConversation: state.currentConversation?.id == id
              ? updated
              : state.currentConversation,
          clearHistoryError: true,
        ),
      );
      _retryHistoryOperation = null;
      if (state.historyQuery.isNotEmpty) {
        await searchHistory(state.historyQuery);
      }
      return true;
    } catch (_) {
      _retryHistoryOperation = () => rename(id, cleanTitle);
      emit(state.copyWith(historyError: 'تعذّرت إعادة تسمية المحادثة.'));
      return false;
    }
  }

  Future<bool> delete(String id) async {
    if (state.status == AssistantStatus.sending &&
        state.currentConversation?.id == id) {
      return false;
    }
    try {
      final deleted = await _deleteConversation(id);
      if (!deleted) return false;
      final deletedMessageIds = state.conversations
          .where((conversation) => conversation.id == id)
          .expand((conversation) => conversation.messages)
          .map((message) => message.id)
          .toSet();
      emit(
        state.copyWith(
          conversations: state.conversations
              .where((conversation) => conversation.id != id)
              .toList(growable: false),
          searchResults: state.searchResults
              .where((conversation) => conversation.id != id)
              .toList(growable: false),
          clearCurrentConversation: state.currentConversation?.id == id,
          reportReasons: Map.of(state.reportReasons)
            ..removeWhere((key, _) => deletedMessageIds.contains(key)),
          clearHistoryError: true,
        ),
      );
      _retryHistoryOperation = null;
      return true;
    } catch (_) {
      _retryHistoryOperation = () => delete(id);
      emit(state.copyWith(historyError: 'تعذّر حذف المحادثة. حاول مرة أخرى.'));
      return false;
    }
  }

  Future<void> send(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || state.status == AssistantStatus.sending) return;

    try {
      final conversation =
          state.currentConversation ?? await _createConversation();
      final userMessage = AssistantMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        text: text,
        role: MessageRole.user,
        createdAt: DateTime.now(),
      );
      final optimisticConversation = AssistantConversation(
        id: conversation.id,
        title: conversation.title,
        messages: [...conversation.messages, userMessage],
        updatedAt: userMessage.createdAt,
      );
      emit(
        state.copyWith(
          status: AssistantStatus.sending,
          conversations: _upsertConversation(
            state.conversations,
            optimisticConversation,
          ),
          currentConversation: optimisticConversation,
          pendingMessage: text,
          clearFailedConversationId: true,
          clearError: true,
        ),
      );
      await _requestReply(conversation.id, text, conversation.messages);
    } catch (error) {
      emit(
        state.copyWith(
          status: AssistantStatus.failure,
          errorMessage: error is AssistantRequestException
              ? error.message
              : 'تعذّر إرسال رسالتك. يمكنك المحاولة مجددًا.',
          pendingMessage: text,
        ),
      );
    }
  }

  Future<void> retryLastMessage() async {
    final text = state.pendingMessage;
    final conversation = state.currentConversation;
    if (text == null || conversation == null) return;
    final messages = conversation.messages;
    final history =
        messages.isNotEmpty &&
            messages.last.role == MessageRole.user &&
            messages.last.text == text
        ? messages.sublist(0, messages.length - 1)
        : messages;
    emit(state.copyWith(status: AssistantStatus.sending, clearError: true));
    await _requestReply(conversation.id, text, history);
  }

  Future<void> retry() async {
    if (state.failedConversationId != null) {
      await openConversation(state.failedConversationId!);
      return;
    }
    if (state.pendingMessage != null) {
      if (state.currentConversation == null) {
        await send(state.pendingMessage!);
      } else {
        await retryLastMessage();
      }
      return;
    }
    await loadConversations();
  }

  Future<void> retryHistory() async {
    final retryOperation = _retryHistoryOperation;
    if (retryOperation != null) {
      await retryOperation();
      return;
    }
    if (state.historyQuery.isNotEmpty) {
      await searchHistory(state.historyQuery);
      return;
    }
    await loadConversations();
  }

  Future<bool> reportAnswer({
    required String messageId,
    required String reason,
  }) async {
    emit(state.copyWith(isReporting: true));
    try {
      await _reportAnswer(messageId: messageId, reason: reason);
      if (isClosed) return false;
      emit(
        state.copyWith(
          isReporting: false,
          reportReasons: Map.of(state.reportReasons)..[messageId] = reason,
        ),
      );
      return true;
    } catch (_) {
      if (!isClosed) emit(state.copyWith(isReporting: false));
      return false;
    }
  }

  Future<void> _requestReply(
    String conversationId,
    String text,
    List<AssistantMessage> conversationHistory,
  ) async {
    try {
      await _sendMessage(
        conversationId: conversationId,
        text: text,
        conversationHistory: conversationHistory,
      );
      final updated = await _getConversation(conversationId);
      if (updated == null) throw StateError('Conversation not found');
      emit(
        state.copyWith(
          status: AssistantStatus.ready,
          conversations: _upsertConversation(state.conversations, updated),
          currentConversation: updated,
          clearPendingMessage: true,
          clearError: true,
          clearFailedConversationId: true,
        ),
      );
    } catch (error) {
      if (state.currentConversation?.id != conversationId) return;
      emit(
        state.copyWith(
          status: AssistantStatus.failure,
          errorMessage: error is AssistantRequestException
              ? error.message
              : 'تعذّر إرسال رسالتك. يمكنك المحاولة مجددًا.',
          pendingMessage: text,
        ),
      );
    }
  }

  List<AssistantConversation> _replaceConversation(
    List<AssistantConversation> conversations,
    AssistantConversation updated,
  ) => ([
    for (final conversation in conversations)
      if (conversation.id == updated.id) updated else conversation,
  ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)));

  List<AssistantConversation> _upsertConversation(
    List<AssistantConversation> conversations,
    AssistantConversation conversation,
  ) => [
    conversation,
    ...conversations.where((item) => item.id != conversation.id),
  ];
}
