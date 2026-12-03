import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/surfaces.dart';
import '../../shared/models/models.dart';

Future<void> showReportSheet(BuildContext context, CityReportModel report) {
  final c = context.colors;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.62,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Row(
            children: [
              GradientIcon(
                icon: AppConstants.reportIcon(report.category),
                colors: [
                  AppConstants.reportColor(report.category),
                  AppConstants.reportColor(report.category)
                      .withValues(alpha: 0.6),
                ],
                size: 44,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.category,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: c.textTertiary,
                        fontFamily: 'Yekan',
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(report.title,
                        style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
              ),
              StatusPill(status: report.status, compact: true),
            ],
          ),
          if (report.imageUrls.isNotEmpty) ...[
            const SizedBox(height: 14),
            AppImage(url: report.imageUrls.first, height: 160, radius: 18),
          ],
          const SizedBox(height: 14),
          Text('توضیحات', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 5),
          Text(
            report.description.isEmpty
                ? 'توضیحی ثبت نشده است.'
                : report.description,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: c.surfaceAlt,
              borderRadius: AppRadius.r16,
              border: Border.all(color: c.border),
            ),
            child: Column(
              children: [
                _row(context, Icons.confirmation_number_outlined, 'کد پیگیری',
                    faNum(report.trackingCode)),
                Divider(color: c.divider, height: 16),
                _row(
                    context,
                    Icons.place_outlined,
                    'موقعیت',
                    report.address.isEmpty
                        ? '${faNum(report.latitude.toStringAsFixed(4))}, ${faNum(report.longitude.toStringAsFixed(4))}'
                        : report.address),
                Divider(color: c.divider, height: 16),
                _row(context, Icons.calendar_today_outlined, 'تاریخ ثبت',
                    jalaliDate(report.createdAt, withWeekday: true)),
              ],
            ),
          ),
          if (report.timeline.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text('مسیر پیگیری', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 10),
            ...report.timeline.map((e) {
              final isLast = e == report.timeline.last;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 11,
                        height: 11,
                        margin: const EdgeInsets.only(top: 4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.primary,
                        ),
                      ),
                      if (!isLast)
                        Container(width: 2, height: 34, color: c.divider),
                    ],
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              StatusPill(status: e.status, compact: true),
                              const Spacer(),
                              Text(
                                jalaliDate(e.createdAt),
                                style: TextStyle(
                                    fontSize: 9,
                                    color: c.textTertiary,
                                    fontFamily: 'Yekan'),
                              ),
                            ],
                          ),
                          if (e.note.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                e.note,
                                style: TextStyle(
                                    fontSize: 11,
                                    height: 1.7,
                                    color: c.textSecondary,
                                    fontFamily: 'Yekan'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }),
          ],
          const SizedBox(height: 10),
          Text(
            'گزارش‌های شهری توسط تیم‌های مربوطه بررسی و به‌روزرسانی می‌شوند. وضعیت رسمی فقط توسط اپراتور شهری تغییر می‌کند.',
            style:
                Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10),
          ),
        ],
      ),
    ),
  );
}

Widget _row(BuildContext context, IconData icon, String label, String value) {
  final c = context.colors;
  return Row(
    children: [
      Icon(icon, size: 16, color: c.primary),
      const SizedBox(width: 7),
      Text(label,
          style: TextStyle(
              fontSize: 11, color: c.textTertiary, fontFamily: 'Yekan')),
      const Spacer(),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.left,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
            fontFamily: 'Yekan',
          ),
        ),
      ),
    ],
  );
}
