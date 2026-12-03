import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/surfaces.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/ai_providers.dart';

class AiScreen extends ConsumerStatefulWidget {
  const AiScreen({super.key});

  @override
  ConsumerState<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends ConsumerState<AiScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty) return;
    HapticFeedback.selectionClick();
    _input.clear();
    _scrollToBottom();
    await ref.read(aiControllerProvider.notifier).send(text);
    _scrollToBottom();
  }

  void _openHistory() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (context, controller) {
          final async = ref.watch(aiConversationsProvider);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text('گفتگوهای قبلی',
                    style: Theme.of(context).textTheme.titleLarge),
              ),
              Expanded(
                child: async.when(
                  loading: () => const AppLoader(),
                  error: (e, _) => ErrorState(
                    message: e.toString(),
                    onRetry: () => ref.invalidate(aiConversationsProvider),
                  ),
                  data: (items) {
                    if (items.isEmpty) {
                      return const EmptyState(
                        title: 'گفتگویی ثبت نشده',
                        message: 'اولین گفتگو را با دستیار شروع کن.',
                        icon: Icons.forum_outlined,
                      );
                    }
                    return ListView.separated(
                      controller: controller,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final convo = items[i];
                        return ListTile(
                          onTap: () {
                            ref
                                .read(aiControllerProvider.notifier)
                                .loadConversation(convo.id);
                            Navigator.pop(context);
                          },
                          leading: const GradientIcon(
                            icon: Icons.chat_bubble_outline_rounded,
                            colors: [
                              BrandColors.electric,
                              BrandColors.accentBlue
                            ],
                            size: 38,
                          ),
                          title: Text(convo.title,
                              style: Theme.of(context).textTheme.titleSmall),
                          subtitle: Text(
                            relativeFa(convo.updatedAt ?? convo.createdAt),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          shape: const RoundedRectangleBorder(
                              borderRadius: AppRadius.r16),
                          tileColor: Theme.of(context).colorScheme.surface,
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _attach() async {
    try {
      final file = await ImagePicker()
          .pickImage(source: ImageSource.gallery, imageQuality: 70);
      if (file == null) return;
      if (!mounted) return;
      showAppSnack(
        context,
        'ارسال تصویر به دستیار در نسخه MVP فعال نیست. لطفاً سؤالت را متنی بنویس.',
        error: false,
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aiControllerProvider);
    final c = context.colors;
    final isDark = c.isDark;
    final visibleMessages =
        state.messages.where((m) => m.id != 'welcome').toList();
    final hasConversation = visibleMessages.any((m) => m.isUser);
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      backgroundColor: c.background,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? [
                    const Color(0xFF0A0A0A),
                    const Color(0xFF000000),
                    const Color(0xFF050505)
                  ]
                : [const Color(0xFFEDF3FF), c.background, c.background],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.r16,
                        gradient: const LinearGradient(
                          colors: [
                            BrandColors.electric,
                            BrandColors.blue,
                            BrandColors.accentBlue
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: BrandColors.blue.withValues(alpha: 0.4),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.auto_awesome,
                          color: Colors.white, size: 23),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('دستیار هوشمند فراز',
                              style: Theme.of(context).textTheme.titleMedium),
                          Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: BrandColors.success,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'همیشه در کنار تو',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: c.textTertiary,
                                  fontFamily: 'Yekan',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconCircleButton(
                      icon: Icons.history_rounded,
                      size: 38,
                      tooltip: 'گفتگوهای قبلی',
                      onPressed: _openHistory,
                    ),
                    const SizedBox(width: 6),
                    IconCircleButton(
                      icon: Icons.add_comment_outlined,
                      size: 38,
                      tooltip: 'گفتگوی جدید',
                      onPressed: () => ref
                          .read(aiControllerProvider.notifier)
                          .newConversation(),
                    ),
                  ],
                ),
              ),
              if (state.isDemo)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: InlineMessage(
                    type: InlineMessageType.warning,
                    message: state.demoNoticeShown
                        ? 'حالت نمایشی: پاسخ‌ها توسط موتور آزمایشی تولید می‌شوند و مدل زنده نیست.'
                        : 'حالت نمایشی فعال است. برای پاسخ‌های زنده، کلید سرویس هوش مصنوعی را در بک‌اند تنظیم کن.',
                  ),
                ),
              Expanded(
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  children: [
                    if (!hasConversation) _WelcomeHero(onSuggestion: _send),
                    for (final message in visibleMessages)
                      _Bubble(
                        message: message,
                        onCopy: () {
                          Clipboard.setData(
                              ClipboardData(text: message.content));
                          showAppSnack(context, 'متن پاسخ کپی شد.',
                              success: true);
                        },
                        onRetry: () =>
                            ref.read(aiControllerProvider.notifier).retry(),
                      ),
                    if (state.sending &&
                        visibleMessages.isNotEmpty &&
                        !visibleMessages.last.pending)
                      const _TypingBubble(),
                    if (state.error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: InlineMessage(
                          type: InlineMessageType.error,
                          message: state.error!,
                          actionLabel: 'تلاش دوباره',
                          onAction: () =>
                              ref.read(aiControllerProvider.notifier).retry(),
                        ),
                      ),
                  ],
                ),
              ),
              _buildComposer(context, c, state, keyboardOpen: keyboardOpen),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildComposer(
    BuildContext context,
    AppColorsX c,
    AiState state, {
    required bool keyboardOpen,
  }) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final bottomPad = keyboardOpen ? 8.0 : 84 + bottomInset * 0.55;
    return Padding(
      padding: EdgeInsets.fromLTRB(14, 8, 14, bottomPad),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: AppRadius.r22,
          border: Border.all(color: c.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: c.isDark ? 0.45 : 0.08),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            IconButton(
              onPressed: _attach,
              icon: const Icon(Icons.attach_file_rounded, size: 21),
              style: IconButton.styleFrom(
                backgroundColor: c.surfaceAlt,
                foregroundColor: c.textSecondary,
                minimumSize: const Size(44, 44),
                shape:
                    const RoundedRectangleBorder(borderRadius: AppRadius.r14),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Container(
                constraints: const BoxConstraints(maxHeight: 120),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: AppRadius.r16,
                  border: Border.all(color: c.border),
                ),
                child: TextField(
                  controller: _input,
                  maxLines: 4,
                  minLines: 1,
                  textInputAction: TextInputAction.newline,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: 'Yekan',
                    fontSize: 13,
                    color: c.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'پیامت رو اینجا بنویس...',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                    hintStyle: TextStyle(
                      fontFamily: 'Yekan',
                      fontSize: 12.5,
                      color: c.textTertiary,
                    ),
                  ),
                  onTapOutside: (_) => FocusScope.of(context).unfocus(),
                  onSubmitted: (v) {
                    if (v.trim().isNotEmpty) _send(v);
                  },
                ),
              ),
            ),
            const SizedBox(width: 8),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _input,
              builder: (context, value, _) {
                final canSend = value.text.trim().isNotEmpty && !state.sending;
                return GestureDetector(
                  onTap: canSend ? () => _send(_input.text) : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: canSend
                          ? const LinearGradient(
                              colors: [
                                BrandColors.electric,
                                BrandColors.blue,
                                BrandColors.accentBlue
                              ],
                            )
                          : null,
                      color: canSend ? null : c.surfaceAlt,
                      borderRadius: AppRadius.r14,
                      boxShadow: canSend
                          ? [
                              BoxShadow(
                                color: BrandColors.blue.withValues(alpha: 0.35),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                            ]
                          : null,
                    ),
                    child: Icon(
                      state.sending
                          ? Icons.hourglass_top_rounded
                          : Icons.send_rounded,
                      color: canSend ? Colors.white : c.textTertiary,
                      size: 21,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeHero extends StatelessWidget {
  const _WelcomeHero({required this.onSuggestion});
  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      BrandColors.accentBlue.withValues(alpha: 0.28),
                      BrandColors.blue.withValues(alpha: 0.07),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      BrandColors.electric,
                      BrandColors.blue,
                      BrandColors.accentBlue
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: BrandColors.blue.withValues(alpha: 0.4),
                      blurRadius: 26,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: const Icon(Icons.auto_awesome,
                    color: Colors.white, size: 36),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'سلام! من دستیار هوشمند فراز هستم.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          'چطور می‌تونم کمکت کنم؟',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Icon(Icons.tips_and_updates_outlined, size: 16, color: c.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'می‌تونی از این‌ها شروع کنی',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final action in AppConstants.aiQuickActions)
              _SuggestionChip(
                label: action.$1,
                icon: action.$3,
                onTap: () => onSuggestion(action.$2),
              ),
          ],
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip(
      {required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface.withValues(alpha: 0.92),
      borderRadius: AppRadius.pillR,
      child: InkWell(
        borderRadius: AppRadius.pillR,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: AppRadius.pillR,
            border: Border.all(color: c.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: 0.10),
                  borderRadius: AppRadius.r12,
                ),
                child: Icon(icon, size: 14, color: c.primary),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Yekan',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(
      {required this.message, required this.onCopy, required this.onRetry});
  final ChatMessageModel message;
  final VoidCallback onCopy;
  final VoidCallback onRetry;

  String _time(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    return faNum(
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isUser = message.isUser;
    if (message.pending) return const _TypingBubble();
    return Align(
      alignment: isUser ? Alignment.centerLeft : Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          textDirection: isUser ? TextDirection.ltr : TextDirection.rtl,
          children: [
            if (!isUser) ...[
              Container(
                width: 30,
                height: 30,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [BrandColors.electric, BrandColors.accentBlue],
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.auto_awesome,
                    color: Colors.white, size: 15),
              ),
              const SizedBox(width: 7),
            ],
            Flexible(
              child: Container(
                constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.72),
                padding: const EdgeInsets.fromLTRB(13, 10, 13, 8),
                decoration: BoxDecoration(
                  gradient: isUser
                      ? const LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [BrandColors.blue, BrandColors.accentBlue],
                        )
                      : null,
                  color: isUser ? null : c.surface,
                  borderRadius: BorderRadius.only(
                    topRight: const Radius.circular(18),
                    topLeft: const Radius.circular(18),
                    bottomLeft: Radius.circular(isUser ? 18 : 5),
                    bottomRight: Radius.circular(isUser ? 5 : 18),
                  ),
                  border: isUser ? null : Border.all(color: c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message.content,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: 'Yekan',
                        fontSize: 12.5,
                        height: 1.9,
                        color: isUser ? Colors.white : c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (message.mode == 'demo')
                          Padding(
                            padding: const EdgeInsets.only(left: 5),
                            child: Text(
                              'نمایشی',
                              style: TextStyle(
                                fontSize: 8.5,
                                color: isUser ? Colors.white70 : c.warning,
                                fontFamily: 'Yekan',
                              ),
                            ),
                          ),
                        Text(
                          _time(message.createdAt),
                          style: TextStyle(
                            fontSize: 8.5,
                            color: isUser
                                ? Colors.white.withValues(alpha: 0.7)
                                : c.textTertiary,
                            fontFamily: 'Yekan',
                          ),
                        ),
                        if (!isUser) ...[
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: onCopy,
                            child: Icon(Icons.copy_rounded,
                                size: 12, color: c.textTertiary),
                          ),
                        ],
                      ],
                    ),
                    if (message.failed)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: InkWell(
                          onTap: onRetry,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.refresh_rounded,
                                  size: 13, color: c.error),
                              const SizedBox(width: 4),
                              Text(
                                'تلاش دوباره',
                                style: TextStyle(
                                    fontSize: 10,
                                    color: c.error,
                                    fontFamily: 'Yekan'),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                    colors: [BrandColors.electric, BrandColors.accentBlue]),
                shape: BoxShape.circle,
              ),
              child:
                  const Icon(Icons.auto_awesome, color: Colors.white, size: 15),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(18),
                  topLeft: Radius.circular(18),
                  bottomRight: Radius.circular(5),
                  bottomLeft: Radius.circular(18),
                ),
                border: Border.all(color: c.border),
              ),
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(3, (i) {
                      final t = (_controller.value + i * 0.18) % 1;
                      final scale = 0.7 + (t < 0.5 ? t : 1 - t) * 0.9;
                      return Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: c.primary.withValues(alpha: 0.5 + scale * 0.4),
                          shape: BoxShape.circle,
                        ),
                        transform: Matrix4.diagonal3Values(scale, scale, 1),
                      );
                    }),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
