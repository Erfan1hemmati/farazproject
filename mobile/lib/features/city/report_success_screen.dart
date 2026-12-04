import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/backgrounds.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/pills.dart';

class ReportSuccessScreen extends StatelessWidget {
  const ReportSuccessScreen({super.key, required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final tracking = (data['tracking_code'] ?? '').toString();
    final title = (data['title'] ?? 'گزارش شهری').toString();
    final category = (data['category'] ?? '').toString();
    return Scaffold(
      body: ImmersiveBackground(
        skyline: false,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(
              children: [
                const Spacer(),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.elasticOut,
                  builder: (context, value, child) =>
                      Transform.scale(scale: value, child: child),
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [BrandColors.success, BrandColors.electric],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: BrandColors.success.withValues(alpha: 0.45),
                          blurRadius: 40,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                    child: const Icon(Icons.check_rounded,
                        color: Colors.white, size: 58),
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'گزارشت با موفقیت ثبت شد',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Yekan',
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'از مشارکتت برای ساخت شهری بهتر ممنونیم.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Yekan',
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.7),
                    height: 1.8,
                  ),
                ),
                const SizedBox(height: 26),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: AppRadius.r22,
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.14)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.article_outlined,
                              size: 18, color: Colors.white70),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Yekan',
                              ),
                            ),
                          ),
                          StatusPill(
                              status:
                                  (data['status'] ?? 'submitted').toString(),
                              compact: true),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Divider(
                          color: Colors.white.withValues(alpha: 0.12),
                          height: 1),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Icon(Icons.confirmation_number_outlined,
                              size: 18, color: BrandColors.electric),
                          const SizedBox(width: 8),
                          const Text(
                            'کد پیگیری',
                            style: TextStyle(
                              color: Colors.white60,
                              fontSize: 11,
                              fontFamily: 'Yekan',
                            ),
                          ),
                          const Spacer(),
                          Text(
                            faNum(tracking),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              fontFamily: 'Yekan',
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: tracking));
                              showAppSnack(context, 'کد پیگیری کپی شد.',
                                  success: true);
                            },
                            child: const Icon(Icons.copy_rounded,
                                size: 16, color: BrandColors.electric),
                          ),
                        ],
                      ),
                      if (category.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(Icons.category_outlined,
                                size: 16, color: Colors.white60),
                            const SizedBox(width: 8),
                            Text(
                              category,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontFamily: 'Yekan',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const Spacer(),
                PrimaryButton(
                  label: 'پیگیری گزارش‌های من',
                  icon: Icons.track_changes_rounded,
                  onPressed: () => context.go('/profile/reports'),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () =>
                        context.canPop() ? context.pop() : context.go('/city'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.3)),
                    ),
                    child: const Text('بازگشت به نقشه شهر'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
