import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../core/config/app_config.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/misc.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/providers/city_providers.dart';

class ReportFlowScreen extends ConsumerStatefulWidget {
  const ReportFlowScreen({super.key});

  @override
  ConsumerState<ReportFlowScreen> createState() => _ReportFlowScreenState();
}

class _ReportFlowScreenState extends ConsumerState<ReportFlowScreen> {
  static const _steps = [
    ('دسته‌بندی', Icons.category_outlined),
    ('موقعیت', Icons.place_outlined),
    ('تصویر', Icons.image_outlined),
    ('توضیحات', Icons.edit_note_rounded),
    ('بازبینی', Icons.fact_check_outlined),
  ];

  int _step = 0;
  String? _category;
  LatLng? _point;
  final _address = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final List<String> _images = [];
  bool _uploading = false;
  bool _submitting = false;
  bool _locating = false;
  final _mapController = MapController();

  @override
  void dispose() {
    _address.dispose();
    _title.dispose();
    _description.dispose();
    _mapController.dispose();
    super.dispose();
  }

  bool _validateCurrent() {
    switch (_step) {
      case 0:
        if (_category == null) {
          showAppSnack(context, 'نوع مشکل را انتخاب کن.', error: true);
          return false;
        }
        return true;
      case 1:
        if (_point == null) {
          showAppSnack(context,
              'موقعیت گزارش را روی نقشه انتخاب کن یا از موقعیت فعلی استفاده کن.',
              error: true);
          return false;
        }
        return true;
      case 3:
        if (_description.text.trim().length < 10) {
          showAppSnack(context, 'مشکل را کمی کامل‌تر توضیح بده (حداقل ۱۰ حرف).',
              error: true);
          return false;
        }
        return true;
      default:
        return true;
    }
  }

  void _next() {
    if (!_validateCurrent()) return;
    if (_step < 4) {
      setState(() => _step++);
    } else {
      _submit();
    }
  }

  void _prev() {
    if (_step > 0) {
      setState(() => _step--);
    } else {
      context.pop();
    }
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) {
          showAppSnack(context, 'سرویس موقعیت‌یاب دستگاه غیرفعال است.',
              error: true);
        }
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          showAppSnack(
              context, 'دسترسی به موقعیت داده نشد. می‌توانی روی نقشه لمس کنی.',
              error: true);
        }
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
      final point = LatLng(pos.latitude, pos.longitude);
      setState(() => _point = point);
      _mapController.move(point, 16);
    } catch (_) {
      if (mounted) {
        showAppSnack(context, 'دریافت موقعیت ممکن نشد.', error: true);
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pickImages() async {
    if (_images.length >= 3) {
      showAppSnack(context, 'حداکثر ۳ تصویر می‌توانی اضافه کنی.', error: true);
      return;
    }
    try {
      final picked = await ImagePicker().pickMultiImage(imageQuality: 80);
      if (picked.isEmpty) return;
      setState(() => _uploading = true);
      for (final file in picked.take(3 - _images.length)) {
        final bytes = await file.readAsBytes();
        if (bytes.length > 5 * 1024 * 1024) {
          if (mounted) {
            showAppSnack(context, 'حجم هر تصویر باید کمتر از ۵ مگابایت باشد.',
                error: true);
          }
          continue;
        }
        final url = await ref
            .read(catalogRepositoryProvider)
            .uploadImage(bytes, file.name);
        if (url.isNotEmpty) setState(() => _images.add(url));
      }
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
          context, e is ApiException ? e.message : 'بارگذاری تصویر ناموفق بود.',
          error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _submit() async {
    if (!_validateCurrent()) return;
    if (_point == null || _category == null) return;
    setState(() => _submitting = true);
    try {
      final report = await ref.read(catalogRepositoryProvider).createReport(
            title: _title.text.trim().isEmpty ? _category! : _title.text.trim(),
            category: _category!,
            description: _description.text.trim(),
            latitude: _point!.latitude,
            longitude: _point!.longitude,
            address: _address.text.trim(),
            imageUrls: _images,
          );
      ref.invalidate(cityReportsControllerProvider);
      ref.invalidate(myReportsProvider);
      if (!mounted) return;
      context.pushReplacement('/city/report/success', extra: {
        'tracking_code': report.trackingCode,
        'title': report.title,
        'category': report.category,
        'status': report.status,
        'created_at': report.createdAt?.toIso8601String(),
      });
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
          context, e is ApiException ? e.message : 'ارسال گزارش ناموفق بود.',
          error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _prev,
                    icon: const Icon(Icons.arrow_back_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: c.surface,
                      side: BorderSide(color: c.border),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ثبت گزارش شهری',
                            style: Theme.of(context).textTheme.titleLarge),
                        Text(
                          'مرحله ${faNum(_step + 1)} از ${faNum(5)} • ${_steps[_step].$1}',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Row(
                children: List.generate(_steps.length, (i) {
                  final done = i < _step;
                  final active = i == _step;
                  return Expanded(
                    child: Container(
                      height: 5,
                      margin:
                          EdgeInsets.only(left: i == _steps.length - 1 ? 0 : 5),
                      decoration: BoxDecoration(
                        gradient: (done || active)
                            ? LinearGradient(colors: [c.primary, c.accentBlue])
                            : null,
                        color: (done || active) ? null : c.surfaceAlt,
                        borderRadius: AppRadius.pillR,
                      ),
                    ),
                  );
                }),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                            begin: const Offset(-0.04, 0), end: Offset.zero)
                        .animate(animation),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey(_step),
                  child: _buildStep(),
                ),
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(
                  18, 12, 18, 12 + MediaQuery.of(context).padding.bottom),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.border)),
              ),
              child: Row(
                children: [
                  if (_step > 0) ...[
                    Expanded(
                      child: SecondaryButton(
                        label: 'مرحله قبل',
                        icon: Icons.arrow_back_rounded,
                        onPressed: _prev,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: _step > 0 ? 1 : 1,
                    child: PrimaryButton(
                      label: _step == 4 ? 'ارسال گزارش' : 'ادامه',
                      icon: _step == 4
                          ? Icons.send_rounded
                          : Icons.arrow_forward_rounded,
                      loading: _submitting,
                      onPressed: _submitting ? null : _next,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case 0:
        return _stepCategory();
      case 1:
        return _stepLocation();
      case 2:
        return _stepImages();
      case 3:
        return _stepDescription();
      default:
        return _stepReview();
    }
  }

  Widget _stepCategory() {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
      children: [
        Text('چه مشکلی در شهرت دیدی؟',
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 5),
        Text(
          'با ثبت گزارش تو، یک قدم به شهری بهتر نزدیک‌تر می‌شیم.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 18),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisExtent: 92,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: AppConstants.reportCategories.length,
          itemBuilder: (context, i) {
            final category = AppConstants.reportCategories[i];
            final active = category == _category;
            final color = AppConstants.reportColor(category);
            return GestureDetector(
              onTap: () => setState(() => _category = category),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: active ? color.withValues(alpha: 0.12) : c.surface,
                  borderRadius: AppRadius.r16,
                  border: Border.all(
                    color: active ? color : c.border,
                    width: active ? 1.6 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        borderRadius: AppRadius.r12,
                      ),
                      child: Icon(AppConstants.reportIcon(category),
                          size: 20, color: color),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        category,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w500,
                          color: active ? color : c.textPrimary,
                          fontFamily: 'Yekan',
                          height: 1.5,
                        ),
                      ),
                    ),
                    if (active)
                      Icon(Icons.check_circle_rounded, size: 16, color: color),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _stepLocation() {
    final c = context.colors;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('موقعیت مکانی گزارش',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'روی نقشه لمس کن یا از موقعیت فعلی استفاده کن.',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(fontSize: 10),
                    ),
                  ],
                ),
              ),
              GradientPillButton(
                label: _locating ? 'در حال دریافت...' : 'موقعیت من',
                icon: Icons.my_location_rounded,
                compact: true,
                onPressed: _locating ? null : _useCurrentLocation,
              ),
            ],
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: AppRadius.r22,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _point ??
                      LatLng(AppConfig.sampleLat, AppConfig.sampleLng),
                  initialZoom: 14,
                  minZoom: 8,
                  maxZoom: 18,
                  onTap: (_, point) => setState(() => _point = point),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'ir.faraz.app',
                  ),
                  if (_point != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _point!,
                          width: 48,
                          height: 48,
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _category == null
                                  ? BrandColors.blue
                                  : AppConstants.reportColor(_category!),
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      BrandColors.blue.withValues(alpha: 0.5),
                                  blurRadius: 14,
                                ),
                              ],
                            ),
                            child: const Icon(Icons.place_rounded,
                                color: Colors.white, size: 24),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppRadius.r16,
              border: Border.all(color: c.border),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Icons.place_outlined, size: 17, color: c.primary),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _point == null
                            ? 'هنوز موقعیتی انتخاب نشده است'
                            : '${faNum(_point!.latitude.toStringAsFixed(5))}, ${faNum(_point!.longitude.toStringAsFixed(5))}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                          fontFamily: 'Yekan',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                AppTextField(
                  controller: _address,
                  hint: 'نشانی یا نشانه نزدیک (اختیاری)',
                  prefixIcon: Icons.signpost_outlined,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _stepImages() {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
      children: [
        Text('افزودن تصویر', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 5),
        Text(
          'یک تصویر واضح از مشکل کمک می‌کند سریع‌تر بررسی شود. (اختیاری)',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 18),
        GestureDetector(
          onTap: _uploading ? null : _pickImages,
          child: Container(
            height: 150,
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppRadius.r22,
              border: Border.all(color: c.border, style: BorderStyle.solid),
            ),
            child: _uploading
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: c.primary.withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.add_a_photo_outlined,
                            color: c.primary, size: 24),
                      ),
                      const SizedBox(height: 9),
                      Text('برای انتخاب تصویر لمس کن',
                          style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 2),
                      Text(
                        'حداکثر ۳ تصویر، هر کدام تا ۵ مگابایت',
                        style: TextStyle(
                            fontSize: 9.5,
                            color: c.textTertiary,
                            fontFamily: 'Yekan'),
                      ),
                    ],
                  ),
          ),
        ),
        if (_images.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: _images
                .map(
                  (img) => Stack(
                    children: [
                      AppImage(url: img, width: 100, height: 100, radius: 16),
                      Positioned(
                        top: 4,
                        left: 4,
                        child: GestureDetector(
                          onTap: () => setState(() => _images.remove(img)),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close_rounded,
                                size: 13, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.warning.withValues(alpha: 0.08),
            borderRadius: AppRadius.r16,
            border: Border.all(color: c.warning.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Icon(Icons.privacy_tip_outlined, size: 17, color: c.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'تصاویر فقط برای بررسی گزارش استفاده می‌شوند. از ثبت چهره افراد بدون اجازه خودداری کن.',
                  style: TextStyle(
                      fontSize: 10,
                      height: 1.8,
                      color: c.textSecondary,
                      fontFamily: 'Yekan'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stepDescription() {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
      children: [
        Text('مشکل رو توضیح بده',
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 5),
        Text(
          'هرچه دقیق‌تر بنویسی، رسیدگی سریع‌تر انجام می‌شود.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 18),
        AppTextField(
          controller: _title,
          label: 'عنوان گزارش (اختیاری)',
          hint: 'مثلاً چاله عمیق در خیابان اصلی',
          validator: null,
        ),
        const SizedBox(height: 14),
        AppTextField(
          controller: _description,
          label: 'توضیح مشکل',
          hint: 'مشکل رو توضیح بده...',
          maxLines: 6,
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'حداقل ۱۰ حرف',
            style: TextStyle(
                fontSize: 9.5, color: c.textTertiary, fontFamily: 'Yekan'),
          ),
        ),
        const SizedBox(height: 18),
        if (_category != null)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppRadius.r16,
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Icon(AppConstants.reportIcon(_category!),
                    size: 18, color: AppConstants.reportColor(_category!)),
                const SizedBox(width: 8),
                Text(
                  'دسته: $_category',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                      fontFamily: 'Yekan'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _stepReview() {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
      children: [
        Text('بازبینی نهایی', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 5),
        Text('اطلاعات گزارش را بررسی کن و ارسال کن.',
            style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: AppRadius.r22,
            border: Border.all(color: c.border),
          ),
          child: Column(
            children: [
              _reviewRow(context, Icons.category_outlined, 'دسته‌بندی',
                  _category ?? '—'),
              Divider(color: c.divider, height: 18),
              _reviewRow(
                context,
                Icons.place_outlined,
                'موقعیت',
                _point == null
                    ? '—'
                    : '${faNum(_point!.latitude.toStringAsFixed(4))}, ${faNum(_point!.longitude.toStringAsFixed(4))}',
              ),
              if (_address.text.trim().isNotEmpty) ...[
                Divider(color: c.divider, height: 18),
                _reviewRow(context, Icons.signpost_outlined, 'نشانی',
                    _address.text.trim()),
              ],
              Divider(color: c.divider, height: 18),
              _reviewRow(context, Icons.title_outlined, 'عنوان',
                  _title.text.trim().isEmpty ? '—' : _title.text.trim()),
              Divider(color: c.divider, height: 18),
              _reviewRow(context, Icons.image_outlined, 'تصاویر',
                  '${faNum(_images.length)} تصویر'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text('توضیحات', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        Text(
          _description.text.trim(),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (_images.isNotEmpty) ...[
          const SizedBox(height: 14),
          SizedBox(
            height: 84,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) =>
                  AppImage(url: _images[i], width: 84, height: 84, radius: 12),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.success.withValues(alpha: 0.08),
            borderRadius: AppRadius.r16,
            border: Border.all(color: c.success.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Icon(Icons.verified_outlined, size: 18, color: c.success),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'پس از ارسال، یک کد پیگیری دریافت می‌کنی و می‌توانی وضعیت گزارش را دنبال کنی.',
                  style: TextStyle(
                      fontSize: 10.5,
                      height: 1.8,
                      color: c.textSecondary,
                      fontFamily: 'Yekan'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reviewRow(
      BuildContext context, IconData icon, String label, String value) {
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
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
              fontFamily: 'Yekan',
            ),
          ),
        ),
      ],
    );
  }
}
