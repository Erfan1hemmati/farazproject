import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/misc.dart';
import '../../shared/providers/app_providers.dart';
import 'auth_widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mobile = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _mobile.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final mobile = normalizeMobile(_mobile.text);
    try {
      final challenge = await ref
          .read(authRepositoryProvider)
          .sendOtp(mobile, purpose: 'login');
      if (!mounted) return;
      if (challenge.isNewUser) {
        showAppSnack(context, 'حسابی با این شماره پیدا نشد. بیا ثبت‌نام کنیم.');
        context.push('/register?mobile=$mobile');
      } else {
        context.push('/otp', extra: {
          'mobile': mobile,
          'purpose': 'login',
          'devCode': challenge.devCode,
          'expiresIn': challenge.expiresIn,
        });
      }
    } catch (e) {
      setState(() => _error =
          e is ApiException ? e.message : 'ارسال کد تأیید ناموفق بود.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPageShell(
      title: 'به فراز خوش اومدی',
      subtitle: 'برای ادامه، شماره موبایلت رو وارد کن.',
      icon: Icons.phone_iphone_rounded,
      body: (context) {
        final c = context.colors;
        return Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: _mobile,
                label: 'شماره موبایل',
                hint: '۰۹۱۲۳۴۵۶۷۸۹',
                prefixIcon: Icons.phone_android_rounded,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.right,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.telephoneNumber],
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩]')),
                  LengthLimitingTextInputFormatter(11),
                ],
                validator: Validators.mobile,
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(
                    color: c.error,
                    fontSize: 11.5,
                    fontFamily: 'Yekan',
                  ),
                ),
              ],
              const SizedBox(height: 18),
              PrimaryButton(
                label: 'ادامه',
                icon: Icons.arrow_forward_rounded,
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
        prefix: 'حساب کاربری نداری؟',
        action: 'ثبت‌نام کن',
        onTap: () => context.push('/register'),
      ),
    );
  }
}
