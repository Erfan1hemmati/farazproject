import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class AppConstants {
  /// Alborz province cities (the platform is focused on this province).
  static const alborzCities = [
    'کرج',
    'فردیس',
    'کمالشهر',
    'مهرشهر',
    'محمدشهر',
    'ماهدشت',
    'گرمدره',
    'گلسار',
    'اشتهارد',
    'نظرآباد',
    'هشتگرد',
    'شهر جدید مهستان',
    'چهارباغ',
    'طالقان',
    'آسارا',
    'تنکمان',
    'کوهسار',
  ];

  static const cities = alborzCities;

  static const interests = [
    'فناوری',
    'برنامه‌نویسی',
    'هوش مصنوعی',
    'کارآفرینی',
    'طراحی',
    'آموزش',
    'شهر هوشمند',
    'محیط زیست',
    'فرهنگ و هنر',
    'اشتغال',
  ];

  static const jobCategories = [
    'همه',
    'فناوری',
    'مهندسی',
    'فروش و بازاریابی',
    'مدیریت',
    'طراحی',
    'مالی و اداری',
    'پشتیبانی و خدمات',
    'تولید و صنعت',
    'آموزش',
    'سلامت',
    'دورکاری',
  ];
  static const courseCategories = [
    'همه',
    'برنامه‌نویسی',
    'هوش مصنوعی',
    'مدیریت',
    'مهارت‌های فردی',
    'کارآفرینی',
    'طراحی'
  ];
  static const ideaCategories = [
    'همه',
    'فناوری',
    'شهر هوشمند',
    'محیط زیست',
    'آموزش',
    'سلامت',
    'فرهنگ',
    'کارآفرینی'
  ];
  static const newsCategories = [
    'همه',
    'البرز',
    'شهر و عمران',
    'اقتصاد',
    'سلامت',
    'آموزش',
    'فرهنگ و هنر',
    'ورزش',
    'حوادث',
    'سیاسی و اجتماعی',
  ];
  static const educationTabs = ['دوره‌ها', 'مقالات', 'ویدیوها', 'کتابخانه'];

  static const articleCategories = [
    'همه',
    'مهارت‌های فردی',
    'فناوری',
    'کارآفرینی',
    'جوانان',
    'شهری',
    'علمی',
  ];

  static const reportCategories = [
    'خرابی آسفالت',
    'مشکلات روشنایی',
    'جمع‌آوری زباله',
    'مشکلات فضای سبز',
    'خرابی تجهیزات شهری',
    'مشکلات ترافیکی',
    'سایر موارد',
  ];

  static IconData reportIcon(String category) => switch (category) {
        'خرابی آسفالت' => Icons.add_road_rounded,
        'مشکلات روشنایی' => Icons.lightbulb_outline_rounded,
        'جمع‌آوری زباله' => Icons.delete_outline_rounded,
        'مشکلات فضای سبز' => Icons.park_outlined,
        'خرابی تجهیزات شهری' => Icons.build_outlined,
        'مشکلات ترافیکی' => Icons.traffic_outlined,
        _ => Icons.report_gmailerrorred_rounded,
      };

  static Color reportColor(String category) => switch (category) {
        'خرابی آسفالت' => BrandColors.blue,
        'مشکلات روشنایی' => BrandColors.warning,
        'جمع‌آوری زباله' => BrandColors.success,
        'مشکلات فضای سبز' => const Color(0xFF2ECC71),
        'خرابی تجهیزات شهری' => BrandColors.accentBlue,
        'مشکلات ترافیکی' => BrandColors.error,
        _ => BrandColors.electric,
      };

  static const reportStatuses = [
    ('submitted', 'ثبت‌شده'),
    ('under_review', 'در حال بررسی'),
    ('referred', 'ارجاع به واحد مربوطه'),
    ('in_progress', 'در حال پیگیری'),
    ('resolved', 'حل‌شده'),
  ];

  static const aiQuickActions = [
    (
      'راهنمایی شغلی',
      'برای مسیر شغلیم راهنمایی می‌خوام',
      Icons.work_outline_rounded
    ),
    (
      'مشاوره ایده',
      'می‌خوام ایده‌ام رو بررسی کنم',
      Icons.lightbulb_outline_rounded
    ),
    ('راهنمایی آموزشی', 'چه مهارتی یاد بگیرم؟', Icons.school_outlined),
    (
      'خدمات شهری',
      'برای خدمات شهری راهنمایی می‌خوام',
      Icons.location_city_rounded
    ),
    ('شناخت فرصت‌ها', 'فرصت‌های مناسب من رو پیدا کن', Icons.explore_outlined),
  ];
}
