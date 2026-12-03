import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../models/models.dart';
import 'app_providers.dart';

const _welcomeText = 'سلام! من دستیار هوشمند فراز هستم. چطور می‌تونم کمکت کنم؟';

class AiState {
  const AiState({
    this.messages = const [],
    this.sending = false,
    this.conversationId,
    this.error,
    this.mode = 'local',
    this.demoNoticeShown = false,
  });

  final List<ChatMessageModel> messages;
  final bool sending;
  final String? conversationId;
  final String? error;
  final String mode;
  final bool demoNoticeShown;

  bool get isDemo => mode == 'demo';

  AiState copyWith({
    List<ChatMessageModel>? messages,
    bool? sending,
    String? conversationId,
    String? error,
    bool clearError = false,
    String? mode,
    bool? demoNoticeShown,
  }) =>
      AiState(
        messages: messages ?? this.messages,
        sending: sending ?? this.sending,
        conversationId: conversationId ?? this.conversationId,
        error: clearError ? null : (error ?? this.error),
        mode: mode ?? this.mode,
        demoNoticeShown: demoNoticeShown ?? this.demoNoticeShown,
      );
}

final _welcome = ChatMessageModel(
  id: 'welcome',
  role: 'assistant',
  content: _welcomeText,
  mode: 'local',
  createdAt: DateTime(2024),
);

class AiController extends AutoDisposeNotifier<AiState> {
  @override
  AiState build() => AiState(messages: [_welcome]);

  Future<void> send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.sending) return;
    final userMsg = ChatMessageModel(
      id: 'u-${DateTime.now().microsecondsSinceEpoch}',
      role: 'user',
      content: trimmed,
      createdAt: DateTime.now(),
    );
    final pending = ChatMessageModel(
      id: 'p-${DateTime.now().microsecondsSinceEpoch}',
      role: 'assistant',
      content: '',
      pending: true,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(
      messages: [...state.messages, userMsg, pending],
      sending: true,
      clearError: true,
    );
    await _request(trimmed);
  }

  Future<void> retry() async {
    if (state.sending) return;
    final lastUser = state.messages.lastWhere(
      (m) => m.isUser,
      orElse: () => const ChatMessageModel(id: '', role: 'user', content: ''),
    );
    if (lastUser.content.isEmpty) return;
    final cleaned =
        state.messages.where((m) => !(m.failed || m.pending)).toList();
    state = state.copyWith(
      messages: [
        ...cleaned,
        ChatMessageModel(
          id: 'p-${DateTime.now().microsecondsSinceEpoch}',
          role: 'assistant',
          content: '',
          pending: true,
        ),
      ],
      sending: true,
      clearError: true,
    );
    await _request(lastUser.content);
  }

  Future<void> _request(String text) async {
    try {
      final reply = await ref.read(catalogRepositoryProvider).chat(
            text,
            conversationId: state.conversationId,
          );
      final msgs = state.messages.where((m) => !m.pending).toList();
      state = state.copyWith(
        messages: [...msgs, reply.message],
        sending: false,
        conversationId: reply.conversationId,
        mode: reply.mode,
        clearError: true,
      );
      ref.invalidate(aiConversationsProvider);
    } catch (e) {
      final msgs = state.messages.map((m) {
        if (m.pending) {
          return ChatMessageModel(
            id: m.id,
            role: 'assistant',
            content: 'پاسخی دریافت نشد. دوباره تلاش کن.',
            failed: true,
            createdAt: m.createdAt,
          );
        }
        return m;
      }).toList();
      state = state.copyWith(
        messages: msgs,
        sending: false,
        error: e is ApiException ? e.message : 'ارتباط با دستیار برقرار نشد.',
      );
    }
  }

  void newConversation() {
    state = AiState(messages: [_welcome], mode: state.mode);
  }

  Future<void> loadConversation(String id) async {
    state = state.copyWith(sending: true, clearError: true);
    try {
      final convo = await ref.read(catalogRepositoryProvider).conversation(id);
      state = AiState(
        messages: convo.messages.isEmpty ? [_welcome] : convo.messages,
        conversationId: convo.id,
        mode: convo.messages.isEmpty
            ? 'local'
            : (convo.messages.last.mode.isEmpty
                ? 'live'
                : convo.messages.last.mode),
      );
    } catch (e) {
      state = state.copyWith(
        sending: false,
        error: e is ApiException ? e.message : 'دریافت گفتگو ناموفق بود.',
      );
    }
  }
}

final aiControllerProvider =
    NotifierProvider.autoDispose<AiController, AiState>(AiController.new);

final aiConversationsProvider =
    FutureProvider.autoDispose<List<ConversationModel>>((ref) {
  return ref.watch(catalogRepositoryProvider).conversations();
});
