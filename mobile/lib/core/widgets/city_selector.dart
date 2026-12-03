import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/providers/app_providers.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class CitySelector extends ConsumerWidget {
  const CitySelector({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = ref.watch(selectedCityProvider);
    final c = context.colors;
    return InkWell(
      borderRadius: AppRadius.pillR,
      onTap: () => _showSheet(context, ref, city),
      child: Container(
        padding: EdgeInsets.symmetric(
            horizontal: compact ? 9 : 11, vertical: compact ? 5 : 7),
        decoration: BoxDecoration(
          color: c.surfaceAlt.withValues(alpha: c.isDark ? 0.8 : 1),
          borderRadius: AppRadius.pillR,
          border: Border.all(color: c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.place_rounded,
                size: compact ? 13 : 15, color: c.primary),
            const SizedBox(width: 4),
            Text(
              city,
              style: TextStyle(
                fontSize: compact ? 10.5 : 11.5,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
                fontFamily: 'Yekan',
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.keyboard_arrow_down_rounded,
                size: compact ? 14 : 16, color: c.textTertiary),
          ],
        ),
      ),
    );
  }

  void _showSheet(BuildContext context, WidgetRef ref, String current) {
    final c = context.colors;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.62,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          builder: (_, controller) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Text('انتخاب شهر',
                    style: Theme.of(context).textTheme.titleLarge),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'شهر خودت را انتخاب کن تا محتوای مرتبط با آن نمایش داده شود.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: AppConstants.cities.length,
                  separatorBuilder: (_, __) =>
                      Divider(color: c.divider, height: 1),
                  itemBuilder: (context, index) {
                    final city = AppConstants.cities[index];
                    final active = city == current;
                    return ListTile(
                      onTap: () {
                        ref.read(selectedCityProvider.notifier).setCity(city);
                        Navigator.of(sheetContext).pop();
                      },
                      leading: Icon(
                        active
                            ? Icons.check_circle_rounded
                            : Icons.place_outlined,
                        color: active ? c.primary : c.textTertiary,
                        size: 20,
                      ),
                      title: Text(
                        city,
                        style: TextStyle(
                          fontFamily: 'Yekan',
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w500,
                          color: active ? c.primary : c.textPrimary,
                          fontSize: 13.5,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
