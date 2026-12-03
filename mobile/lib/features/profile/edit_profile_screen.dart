import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/misc.dart';
import '../../core/widgets/page_scaffold.dart';
import '../../core/widgets/pills.dart';
import '../../core/widgets/surfaces.dart';
import '../../shared/providers/app_providers.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final user = ref.read(currentUserProvider);
  late final _first = TextEditingController(text: user?.firstName ?? '');
  late final _last = TextEditingController(text: user?.lastName ?? '');
  late final _bio = TextEditingController(text: user?.bio ?? '');
  late String _city =
      AppConstants.alborzCities.contains(user?.city) ? user!.city : 'کرج';
  late final Set<String> _interests = {...?user?.interests};
  String? _avatarUrl;
  bool _saving = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _avatarUrl = user?.avatarUrl;
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    try {
      final file = await ImagePicker()
          .pickImage(source: ImageSource.gallery, imageQuality: 80);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 4 * 1024 * 1024) {
        if (mounted) {
          showAppSnack(context, 'حجم تصویر باید کمتر از ۴ مگابایت باشد.',
              error: true);
        }
        return;
      }
      setState(() => _uploading = true);
      final url = await ref
          .read(catalogRepositoryProvider)
          .uploadImage(bytes, file.name);
      if (url.isEmpty) throw ApiException('بارگذاری تصویر ناموفق بود.');
      final updated =
          await ref.read(authRepositoryProvider).updateMe(avatarUrl: url);
      ref.read(authControllerProvider.notifier).setSession(updated);
      if (mounted) setState(() => _avatarUrl = url);
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
          context, e is ApiException ? e.message : 'بارگذاری تصویر ناموفق بود.',
          error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final updated = await ref.read(authRepositoryProvider).updateMe(
            firstName: _first.text.trim(),
            lastName: _last.text.trim(),
            city: _city,
            interests: _interests.toList(),
            bio: _bio.text.trim(),
          );
      ref.read(authControllerProvider.notifier).setSession(updated);
      if (!mounted) return;
      showAppSnack(context, 'پروفایل با موفقیت ذخیره شد.', success: true);
      context.pop();
    } catch (e) {
      if (!mounted) return;
      showAppSnack(
          context, e is ApiException ? e.message : 'ذخیره پروفایل ناموفق بود.',
          error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SimplePageScaffold(
      title: 'ویرایش پروفایل',
      subtitle: 'اطلاعاتت را به‌روز نگه دار.',
      bottomBar: PrimaryButton(
        label: 'ذخیره تغییرات',
        icon: Icons.check_rounded,
        loading: _saving,
        onPressed: _saving ? null : _save,
      ),
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 20),
          children: [
            Center(
              child: GestureDetector(
                onTap: _uploading ? null : _pickAvatar,
                child: Stack(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient:
                            LinearGradient(colors: [c.electric, c.accentBlue]),
                      ),
                      child: AppAvatar(
                          url: _avatarUrl,
                          name: user?.fullName ?? '',
                          size: 96),
                    ),
                    Positioned(
                      bottom: 2,
                      left: 2,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: c.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: c.background, width: 2),
                        ),
                        child: _uploading
                            ? const Padding(
                                padding: EdgeInsets.all(7),
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.camera_alt_rounded,
                                size: 15, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                'برای تغییر تصویر پروفایل لمس کن',
                style: TextStyle(
                    fontSize: 10, color: c.textTertiary, fontFamily: 'Yekan'),
              ),
            ),
            const SizedBox(height: 20),
            AppTextField(
                controller: _first, label: 'نام', validator: Validators.name),
            const SizedBox(height: 14),
            AppTextField(
                controller: _last,
                label: 'نام خانوادگی',
                validator: Validators.name),
            const SizedBox(height: 14),
            AppDropdownField<String>(
              label: 'شهر محل سکونت',
              value: _city,
              items: AppConstants.cities
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (v) => setState(() => _city = v ?? _city),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _bio,
              label: 'درباره من (اختیاری)',
              hint: 'کوتاه از خودت و مسیرت بنویس',
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            Text(
              'زمینه‌های علاقه‌مندی',
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: c.textSecondary,
                  fontFamily: 'Yekan'),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: AppConstants.interests.map((interest) {
                final active = _interests.contains(interest);
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      if (active) {
                        _interests.remove(interest);
                      } else {
                        _interests.add(interest);
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                      interest,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? Colors.white : c.textSecondary,
                        fontFamily: 'Yekan',
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            AppCard(
              child: Row(
                children: [
                  Icon(Icons.phone_android_rounded,
                      size: 18, color: c.textTertiary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'شماره موبایل: ${user?.mobile ?? '—'}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const TagPill(
                      label: 'تأیید‌شده',
                      color: BrandColors.success,
                      compact: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
