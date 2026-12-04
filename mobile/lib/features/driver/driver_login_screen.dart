import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/states.dart';
import '../../core/widgets/surfaces.dart';
import 'driver_controller.dart';

class DriverLoginScreen extends StatefulWidget {
  const DriverLoginScreen({super.key, required this.controller});
  final DriverController controller;

  @override
  State<DriverLoginScreen> createState() => _DriverLoginScreenState();
}

class _DriverLoginScreenState extends State<DriverLoginScreen> {
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final ok = await widget.controller.login(_code.text, _password.text);
    if (!ok && mounted) FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: c.isDark
                ? const [
                    Color(0xFF07132F),
                    Color(0xFF000000),
                    Color(0xFF050505)
                  ]
                : const [
                    Color(0xFFEAF1FF),
                    Color(0xFFF6F7FB),
                    Color(0xFFF6F7FB)
                  ],
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: widget.controller,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.fromLTRB(22, 28, 22, 26),
              children: [
                Center(
                  child: Container(
                    width: 154,
                    height: 82,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: AppRadius.r22,
                      border: Border.all(color: c.border),
                      boxShadow: AppShadows.soft(context),
                    ),
                    child: Image.asset('assets/images/logormb.png',
                        fit: BoxFit.contain),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'فراز راننده',
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 5),
                Text(
                  'پنل رسمی رانندگان حمل‌ونقل شهری',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 26),
                AppCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('ورود به حساب راننده',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        'کد راننده و رمز عبوری که شهرداری برایت ساخته را وارد کن.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 18),
                      AppTextField(
                        controller: _code,
                        label: 'کد راننده',
                        hint: 'DRV-XXXXXX',
                        prefixIcon: Icons.badge_outlined,
                        textDirection: TextDirection.ltr,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        controller: _password,
                        label: 'رمز عبور',
                        hint: 'رمز عبور را وارد کن',
                        prefixIcon: Icons.lock_outline_rounded,
                        obscure: _obscure,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submit(),
                        suffix: IconButton(
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                            color: c.textTertiary,
                          ),
                        ),
                      ),
                      if (widget.controller.error != null) ...[
                        const SizedBox(height: 14),
                        InlineMessage(
                          type: InlineMessageType.error,
                          message: widget.controller.error!,
                        ),
                      ],
                      const SizedBox(height: 18),
                      PrimaryButton(
                        label: 'ورود به پنل راننده',
                        icon: Icons.login_rounded,
                        loading: widget.controller.busy,
                        onPressed: widget.controller.busy ? null : _submit,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.surface.withValues(alpha: 0.7),
                    borderRadius: AppRadius.r16,
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded,
                          size: 17, color: c.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'اطلاعات ورود توسط شهرداری صادر می‌شود. اگر کد یا رمز را نداری یا فراموش کرده‌ای، با مسئول ناوگان شهرداری تماس بگیر.',
                          style: TextStyle(
                              fontSize: 11,
                              height: 1.8,
                              color: c.textSecondary,
                              fontFamily: 'Yekan'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    'FARAZ • DRIVER',
                    style: TextStyle(
                      fontSize: 8.5,
                      letterSpacing: 2.4,
                      fontWeight: FontWeight.w700,
                      color: c.textTertiary,
                      fontFamily: 'Yekan',
                    ),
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
