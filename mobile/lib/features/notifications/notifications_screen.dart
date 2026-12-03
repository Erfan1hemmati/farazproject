import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/states.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/notifications_providers.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  String _filter = 'همه';

  static const _filters = ['همه', 'گزارش‌ها', 'فرصت‌ها', 'ایده‌ها'];

  String _categoryOf(String filter) => switch (filter) {
        'گزارش‌ها' => 'report',
        'فرصت‌ها' => 'job',
        'ایده‌ها' => 'idea',
        _ => '',
      };

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsControllerProvider);
    final controller = ref.read(notificationsControllerProvider.notifier);
    final target = _categoryOf(_filter);
    final items = target.isEmpty
        ? state.items
        : state.items.where((n) => n.category == target).toList();
    return SimplePageScaffold(
      title: 'اعلان‌ها',
      subtitle: state.unread > 0
          ? '${faNum(state.unread)} اعلان خوانده‌نشده'
          : 'همه اعلان‌ها خوانده شده‌اند',
      actions: [
        if (state.unread > 0)
          TextButton(
            onPressed: controller.markAllRead,
            child: const Text('خواندن همه', style: TextStyle(fontSize: 11.5)),
          ),
      ],
      child: Column(
        children: [
          CategoryChips(
            categories: _filters,
            selected: _filter,
            onSelected: (v) => setState(() => _filter = v),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: RefreshIndicator(
              onRefresh: controller.refresh,
              child: Builder(
                builder: (context) {
                  if (state.loading) return const CardListSkeleton(count: 5);
                  if (state.error != null) {
                    return ListView(children: [
                      const SizedBox(height: 30),
                      ErrorState(
                          message: state.error!, onRetry: controller.refresh),
                    ]);
                  }
                  if (items.isEmpty) {
                    return ListView(children: const [
                      SizedBox(height: 30),
                      EmptyState(
                        title: 'اعلانی وجود ندارد',
                        message:
                            'وقتی خبری برایت باشد، اینجا نمایش داده می‌شود.',
                        icon: Icons.notifications_none_rounded,
                      ),
                    ]);
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 9),
                    itemBuilder: (context, i) => _NotificationTile(
                      notification: items[i],
                      onTap: () {
                        controller.markRead(items[i].id);
                        _navigate(context, items[i].category);
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _navigate(BuildContext context, String category) {
    switch (category) {
      case 'report':
        context.push('/profile/reports');
      case 'job':
        context.push('/employment');
      case 'idea':
        context.push('/ideas');
      default:
        break;
    }
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});
  final AppNotification notification;
  final VoidCallback onTap;

  (IconData, Color) _style() {
    return switch (notification.category) {
      'report' => (Icons.report_gmailerrorred_rounded, BrandColors.warning),
      'job' => (Icons.work_outline_rounded, BrandColors.blue),
      'idea' => (Icons.lightbulb_outline_rounded, BrandColors.electric),
      'service' => (Icons.apps_rounded, BrandColors.success),
      _ => (Icons.notifications_none_rounded, BrandColors.blue),
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, color) = _style();
    return Material(
      color: notification.read ? c.surface : color.withValues(alpha: 0.06),
      borderRadius: AppRadius.r16,
      child: InkWell(
        borderRadius: AppRadius.r16,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: AppRadius.r16,
            border: Border.all(
              color:
                  notification.read ? c.border : color.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: AppRadius.r12,
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (!notification.read)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(left: 5),
                            decoration: BoxDecoration(
                                color: color, shape: BoxShape.circle),
                          ),
                        Expanded(
                          child: Text(
                            notification.title,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: notification.read
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                              color: c.textPrimary,
                              fontFamily: 'Yekan',
                            ),
                          ),
                        ),
                        Text(
                          relativeFa(notification.createdAt),
                          style: TextStyle(
                              fontSize: 9,
                              color: c.textTertiary,
                              fontFamily: 'Yekan'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.7,
                        color: c.textSecondary,
                        fontFamily: 'Yekan',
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
