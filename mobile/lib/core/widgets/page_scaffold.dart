import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class SimplePageScaffold extends StatelessWidget {
  const SimplePageScaffold({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const [],
    this.showBack = true,
    this.bottomBar,
    this.floatingActionButton,
    this.padding = EdgeInsets.zero,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;
  final bool showBack;
  final Widget? bottomBar;
  final Widget? floatingActionButton;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final canPop = context.canPop();
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (showBack && canPop)
                    IconButton(
                      onPressed: () => context.pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: c.surface,
                        side: BorderSide(color: c.border),
                      ),
                    ),
                  if (showBack && canPop) const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: Theme.of(context).textTheme.headlineSmall),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
            Expanded(child: Padding(padding: padding, child: child)),
            if (bottomBar != null)
              Container(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  12 + MediaQuery.of(context).padding.bottom,
                ),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(top: BorderSide(color: c.border)),
                ),
                child: bottomBar,
              ),
          ],
        ),
      ),
      floatingActionButton: floatingActionButton,
    );
  }
}

class DetailScaffold extends StatelessWidget {
  const DetailScaffold({
    super.key,
    required this.title,
    required this.slivers,
    this.actions = const [],
    this.bottomBar,
    this.expandedHeight = 260,
    this.coverUrl,
    this.coverChild,
  });

  final String title;
  final List<Widget> slivers;
  final List<Widget> actions;
  final Widget? bottomBar;
  final double expandedHeight;
  final String? coverUrl;
  final Widget? coverChild;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: coverUrl == null ? 80 : expandedHeight,
            backgroundColor: c.background,
            surfaceTintColor: Colors.transparent,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: IconButton(
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/home'),
                icon: const Icon(Icons.arrow_back_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: c.isDark
                      ? Colors.black.withValues(alpha: 0.35)
                      : Colors.white.withValues(alpha: 0.9),
                  side: BorderSide(color: c.border),
                ),
              ),
            ),
            actions: actions,
            flexibleSpace: coverUrl == null
                ? null
                : FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          coverUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF16306B), Color(0xFF123A75)],
                              ),
                            ),
                          ),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                c.background,
                              ],
                              stops: const [0.45, 1],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          ...slivers,
        ],
      ),
      bottomNavigationBar: bottomBar == null
          ? null
          : Container(
              padding: EdgeInsets.fromLTRB(
                  16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.border)),
              ),
              child: bottomBar,
            ),
    );
  }
}

class ContentSection extends StatelessWidget {
  const ContentSection({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.trailing,
  });

  final String title;
  final Widget child;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: c.primary),
                const SizedBox(width: 7),
              ],
              Expanded(
                child:
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class BulletList extends StatelessWidget {
  const BulletList(
      {super.key,
      required this.items,
      this.icon = Icons.check_circle_outline_rounded});
  final List<String> items;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (items.isEmpty) {
      return Text('اطلاعاتی ثبت نشده است.',
          style: Theme.of(context).textTheme.bodySmall);
    }
    return Column(
      children: items
          .map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(icon, size: 16, color: c.primary),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      e,
                      style: TextStyle(
                        fontFamily: 'Yekan',
                        fontSize: 13,
                        height: 1.7,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}

class NumberedList extends StatelessWidget {
  const NumberedList({super.key, required this.items});
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: List.generate(items.length, (i) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: 0.12),
                  borderRadius: AppRadius.r12,
                ),
                child: Text(
                  '${i + 1}'
                      .replaceAll('1', '۱')
                      .replaceAll('2', '۲')
                      .replaceAll('3', '۳')
                      .replaceAll('4', '۴')
                      .replaceAll('5', '۵')
                      .replaceAll('6', '۶')
                      .replaceAll('7', '۷')
                      .replaceAll('8', '۸')
                      .replaceAll('9', '۹')
                      .replaceAll('0', '۰'),
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: c.primary,
                      fontFamily: 'Yekan'),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  items[i],
                  style: TextStyle(
                      fontFamily: 'Yekan',
                      fontSize: 13,
                      height: 1.7,
                      color: c.textSecondary),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
