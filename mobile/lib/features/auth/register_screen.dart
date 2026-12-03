import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/inputs.dart';
import '../../shared/providers/app_providers.dart';
import 'auth_widgets.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _mobile = TextEditingController();
  String _city = 'کرج';
  final Set<String> _interests = {};
  bool _loading = false;
  String? _error;
  bool _prefilled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_prefilled) {
      _prefilled = true;
      final q = GoRouterState.of(context).uri.queryParameters['mobile'];
      if (q != null && q.isNotEmpty) _mobile.text = q;
    }
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _mobile.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_interests.isEmpty) {
      setState(() => _error = 'حداقل یک زمینه علاقه‌مندی انتخاب کن.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final profile = {
      'first_name': _first.text.trim(),
      'last_name': _last.text.trim(),
      'mobile': normalizeMobile(_mobile.text),
      'city': _city,
      'interests': _interests.toList(),
    };
    try {
      final challenge =
          await ref.read(authRepositoryProvider).startRegistration(
                firstName: profile['first_name'] as String,
                lastName: profile['last_name'] as String,
                mobile: profile['mobile'] as String,
                city: _city,
                interests: _interests.toList(),
              );
      if (!mounted) return;
      context.push('/otp', extra: {
        'mobile': profile['mobile'],
        'purpose': 'register',
        'profile': profile,
        'devCode': challenge.devCode,
        'expiresIn': challenge.expiresIn,
      });
    } catch (e) {
      setState(
          () => _error = e is ApiException ? e.message : 'ثبت‌نام ناموفق بود.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPageShell(
      title: 'ساخت حساب کاربری',
      subtitle: 'اطلاعاتت رو وارد کن تا حساب کاربری‌ات ساخته شود.',
      icon: Icons.person_add_alt_1_rounded,
      showBadge: false,
      body: (context) {
        final c = context.colors;
        return Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SectionLabel(
                  title: 'اطلاعات شخصی', icon: Icons.person_outline_rounded),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: _first,
                      label: 'نام',
                      hint: 'نام تو',
                      validator: Validators.name,
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppTextField(
                      controller: _last,
                      label: 'نام خانوادگی',
                      hint: 'نام خانوادگی',
                      validator: Validators.name,
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _mobile,
                label: 'شماره موبایل',
                hint: '۰۹۱۲۳۴۵۶۷۸۹',
                prefixIcon: Icons.phone_android_rounded,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.right,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩]')),
                  LengthLimitingTextInputFormatter(11),
                ],
                validator: Validators.mobile,
              ),
              const SizedBox(height: 14),
              AppDropdownField<String>(
                label: 'شهر محل سکونت',
                value: _city,
                items: AppConstants.alborzCities
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                    .toList(),
                onChanged: (v) => setState(() => _city = v ?? _city),
              ),
              const SizedBox(height: 20),
              _SectionLabel(
                  title: 'علاقه‌مندی‌ها', icon: Icons.interests_outlined),
              const SizedBox(height: 9),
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
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: active
                            ? LinearGradient(colors: [c.primary, c.accentBlue])
                            : null,
                        color: active ? null : c.surfaceAlt,
                        borderRadius: AppRadius.pillR,
                        border: Border.all(
                            color: active ? Colors.transparent : c.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (active) ...[
                            const Icon(Icons.check_rounded,
                                size: 13, color: Colors.white),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            interest,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight:
                                  active ? FontWeight.w700 : FontWeight.w500,
                              color: active ? Colors.white : c.textSecondary,
                              fontFamily: 'Yekan',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(
                      color: c.error, fontSize: 11.5, fontFamily: 'Yekan'),
                ),
              ],
              const SizedBox(height: 20),
              PrimaryButton(
                label: 'ساخت حساب کاربری',
                loading: _loading,
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [BrandColors.accentBlue, BrandColors.blue],
                ),
                onPressed: _loading ? null : _submit,
              ),
            ],
          ),
        );
      },
      footerBuilder: (context) => AuthLinkText(
        prefix: 'قبلاً ثبت‌نام کردی؟',
        action: 'وارد شو',
        onTap: () => context.go('/login'),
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
        Icon(icon, size: 16, color: c.primary),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: c.textSecondary,
            fontFamily: 'Yekan',
          ),
        ),
      ],
    );
  }
}
