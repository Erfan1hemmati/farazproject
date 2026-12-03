import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_image.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/surfaces.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/providers/ideas_providers.dart';

class SubmitIdeaScreen extends ConsumerStatefulWidget {
  const SubmitIdeaScreen({super.key});

  @override
  ConsumerState<SubmitIdeaScreen> createState() => _SubmitIdeaScreenState();
}

class _SubmitIdeaScreenState extends ConsumerState<SubmitIdeaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _summary = TextEditingController();
  final _problem = TextEditingController();
  final _solution = TextEditingController();
  final _impact = TextEditingController();
  final _resources = TextEditingController();
  late final _city =
      TextEditingController(text: ref.read(selectedCityProvider));
  String _category = 'فناوری';
  final List<String> _images = [];
  bool _uploading = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(localStoreProvider).ideaDraft;
    if (draft != null) {
      _title.text = draft['title']?.toString() ?? '';
      _summary.text = draft['summary']?.toString() ?? '';
      _problem.text = draft['problem']?.toString() ?? '';
      _solution.text = draft['solution']?.toString() ?? '';
      _impact.text = draft['impact']?.toString() ?? '';
      _resources.text = draft['resources']?.toString() ?? '';
      _city.text = draft['city']?.toString() ?? _city.text;
      _category = draft['category']?.toString() ?? _category;
      final imgs = draft['images'];
      if (imgs is List) _images.addAll(imgs.map((e) => e.toString()));
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    _problem.dispose();
    _solution.dispose();
    _impact.dispose();
    _resources.dispose();
    _city.dispose();
    super.dispose();
  }

  Map<String, dynamic> _draft() => {
        'title': _title.text,
        'summary': _summary.text,
        'problem': _problem.text,
        'solution': _solution.text,
        'impact': _impact.text,
        'resources': _resources.text,
        'city': _city.text,
        'category': _category,
        'images': _images,
        'saved_at': DateTime.now().toIso8601String(),
      };

  Future<void> _saveDraft() async {
    await ref.read(localStoreProvider).saveIdeaDraft(_draft());
    if (mounted) {
      showAppSnack(context, 'پیش‌نویس ایده ذخیره شد.', success: true);
    }
  }

  Future<void> _pickImages() async {
    if (_images.length >= 3) {
      showAppSnack(context, 'حداکثر ۳ تصویر می‌توانی اضافه کنی.', error: true);
      return;
    }
    try {
      final picker = ImagePicker();
      final picked = await picker.pickMultiImage(imageQuality: 82);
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
        if (url.isNotEmpty) {
          setState(() => _images.add(url));
        }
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
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final idea = await ref.read(catalogRepositoryProvider).createIdea({
        'title': _title.text.trim(),
        'summary': _summary.text.trim(),
        'description': _summary.text.trim(),
        'problem': _problem.text.trim(),
        'solution': _solution.text.trim(),
        'impact': _impact.text.trim(),
        'resources': _resources.text.trim(),
        'category': _category,
        'city': _city.text.trim(),
        'cover_image_url': _images.isEmpty ? null : _images.first,
        'image_urls': _images,
        'collaboration_open': true,
      });
      await ref.read(localStoreProvider).clearIdeaDraft();
      ref.invalidate(ideasControllerProvider);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('ایده ثبت شد'),
          content: const Text(
              'ایده تو با موفقیت منتشر شد. حالا می‌تونی آن را با دیگران به اشتراک بگذاری.'),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('عالی'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      context.pushReplacement('/ideas/${idea.id}');
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
          context, e is ApiException ? e.message : 'ثبت ایده ناموفق بود.',
          error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SimplePageScaffold(
      title: 'ثبت ایده جدید',
      subtitle:
          'ایده‌ات را کامل توضیح بده تا بتوانیم مسیر رشدش را همراهی کنیم.',
      actions: [
        IconButton(
          onPressed: _saveDraft,
          tooltip: 'ذخیره پیش‌نویس',
          icon: const Icon(Icons.save_outlined),
        ),
      ],
      bottomBar: PrimaryButton(
        label: 'ثبت و انتشار ایده',
        icon: Icons.publish_rounded,
        loading: _submitting,
        onPressed: _submitting ? null : _submit,
      ),
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 20),
          children: [
            _SectionLabel(
                title: '۱. اطلاعات اصلی', icon: Icons.info_outline_rounded),
            const SizedBox(height: 10),
            AppTextField(
              controller: _title,
              label: 'عنوان ایده',
              hint: 'یک عنوان کوتاه و روشن',
              validator: (v) => Validators.minLength(v, 5, 'عنوان ایده'),
            ),
            const SizedBox(height: 13),
            Text(
              'دسته‌بندی',
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: c.textSecondary,
                  fontFamily: 'Yekan'),
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: AppConstants.ideaCategories
                  .where((e) => e != 'همه')
                  .map((cat) {
                final active = cat == _category;
                return GestureDetector(
                  onTap: () => setState(() => _category = cat),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      gradient: active
                          ? LinearGradient(colors: [c.primary, c.accentBlue])
                          : null,
                      color: active ? null : c.surfaceAlt,
                      borderRadius: AppRadius.pillR,
                      border: Border.all(
                          color: active ? Colors.transparent : c.border),
                    ),
                    child: Text(
                      cat,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? Colors.white : c.textSecondary,
                        fontFamily: 'Yekan',
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 13),
            AppTextField(
              controller: _summary,
              label: 'خلاصه ایده',
              hint: 'در یک یا دو جمله ایده را معرفی کن',
              maxLines: 2,
            ),
            const SizedBox(height: 18),
            _SectionLabel(
                title: '۲. صورت مسئله و راهکار',
                icon: Icons.lightbulb_outline_rounded),
            const SizedBox(height: 10),
            AppTextField(
              controller: _problem,
              label: 'شرح مسئله',
              hint: 'چه مشکلی وجود دارد و چه کسانی را تحت تأثیر قرار می‌دهد؟',
              maxLines: 4,
              validator: (v) => Validators.minLength(v, 15, 'شرح مسئله'),
            ),
            const SizedBox(height: 13),
            AppTextField(
              controller: _solution,
              label: 'راهکار پیشنهادی',
              hint: 'ایده تو چگونه این مسئله را حل می‌کند؟',
              maxLines: 4,
              validator: (v) => Validators.minLength(v, 15, 'راهکار پیشنهادی'),
            ),
            const SizedBox(height: 18),
            _SectionLabel(
                title: '۳. تأثیر و منابع', icon: Icons.trending_up_rounded),
            const SizedBox(height: 10),
            AppTextField(
              controller: _impact,
              label: 'تأثیر و مزایای ایده',
              hint: 'این ایده چه تغییری ایجاد می‌کند؟',
              maxLines: 3,
              validator: (v) => Validators.minLength(v, 10, 'تأثیر ایده'),
            ),
            const SizedBox(height: 13),
            AppTextField(
              controller: _resources,
              label: 'منابع مورد نیاز (اختیاری)',
              hint: 'تیم، تجهیزات یا بودجه مورد نیاز',
              maxLines: 2,
            ),
            const SizedBox(height: 13),
            AppTextField(
              controller: _city,
              label: 'شهر یا محدوده مرتبط',
              hint: 'مثلاً تهران، منطقه ۶',
            ),
            const SizedBox(height: 18),
            _SectionLabel(
                title: '۴. تصاویر (اختیاری)', icon: Icons.image_outlined),
            const SizedBox(height: 10),
            Wrap(
              spacing: 9,
              runSpacing: 9,
              children: [
                for (final img in _images)
                  Stack(
                    children: [
                      AppImage(url: img, width: 86, height: 86, radius: 14),
                      Positioned(
                        top: 3,
                        left: 3,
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
                if (_images.length < 3)
                  GestureDetector(
                    onTap: _uploading ? null : _pickImages,
                    child: Container(
                      width: 86,
                      height: 86,
                      decoration: BoxDecoration(
                        color: c.surfaceAlt,
                        borderRadius: AppRadius.r16,
                        border: Border.all(color: c.border),
                      ),
                      child: _uploading
                          ? const Center(
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.add_photo_alternate_outlined,
                                    color: c.primary, size: 22),
                                const SizedBox(height: 3),
                                Text(
                                  'افزودن تصویر',
                                  style: TextStyle(
                                      fontSize: 9,
                                      color: c.textSecondary,
                                      fontFamily: 'Yekan'),
                                ),
                              ],
                            ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.primary.withValues(alpha: 0.06),
                borderRadius: AppRadius.r16,
                border: Border.all(color: c.primary.withValues(alpha: 0.15)),
              ),
              child: Row(
                children: [
                  Icon(Icons.verified_user_outlined,
                      size: 18, color: c.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'با انتشار ایده، مالکیت معنوی آن برای تو حفظ می‌شود و اطلاعات تماس تو عمومی نمایش داده نمی‌شود.',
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
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, required this.icon});
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        GradientIcon(
            icon: icon,
            colors: [c.primary, c.accentBlue],
            size: 30,
            iconSize: 15,
            radius: 9),
        const SizedBox(width: 8),
        Text(title, style: Theme.of(context).textTheme.titleSmall),
      ],
    );
  }
}
