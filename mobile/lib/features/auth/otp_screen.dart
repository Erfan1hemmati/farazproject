import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/misc.dart';
import '../../shared/providers/app_providers.dart';
import 'auth_widgets.dart';

class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, required this.data});
  final Map<String, dynamic> data;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _otpKey = GlobalKey<OtpInputState>();
  String _code = '';
  String? _devCode;
  String? _error;
  bool _loading = false;
  bool _resending = false;
  int _seconds = 120;
  Timer? _timer;

  String get _mobile => (widget.data['mobile'] ?? '').toString();
  String get _purpose => (widget.data['purpose'] ?? 'login').toString();
  Map<String, dynamic>? get _profile {
    final p = widget.data['profile'];
    return p is Map ? Map<String, dynamic>.from(p) : null;
  }

  @override
  void initState() {
    super.initState();
    _devCode = widget.data['devCode']?.toString();
    _seconds = (widget.data['expiresIn'] as num?)?.toInt() ?? 120;
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_seconds <= 1) {
        t.cancel();
        setState(() => _seconds = 0);
      } else {
        setState(() => _seconds--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _verify([String? value]) async {
    final code = value ?? _code;
    if (code.length != 6) {
      setState(() => _error = 'کد ۶ رقمی را کامل وارد کن.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = await ref.read(authRepositoryProvider).verifyOtp(
            _mobile,
            code,
            purpose: _purpose,
            profile: _purpose == 'register' ? _profile : null,
          );
      if (!mounted) return;
      ref.read(authControllerProvider.notifier).setSession(session.user);
      context.go('/home');
    } catch (e) {
      if (!mounted) return;
      final api = e is ApiException ? e : null;
      if (api?.code == 'user_not_found') {
        showAppSnack(context, 'حسابی پیدا نشد. لطفاً ثبت‌نام کن.');
        context.go('/register?mobile=$_mobile');
        return;
      }
      setState(() {
        _error = api?.message ?? 'تأیید کد ناموفق بود.';
        _code = '';
      });
      _otpKey.currentState?.clear();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      if (_purpose == 'register' && _profile != null) {
        final challenge = await ref
            .read(authRepositoryProvider)
            .startRegistration(
              firstName: _profile!['first_name'],
              lastName: _profile!['last_name'],
              mobile: _mobile,
              city: _profile!['city'],
              interests: List<String>.from(_profile!['interests'] ?? const []),
            );
        _devCode = challenge.devCode;
      } else {
        final challenge = await ref
            .read(authRepositoryProvider)
            .sendOtp(_mobile, purpose: _purpose);
        _devCode = challenge.devCode;
      }
      if (!mounted) return;
      setState(() {
        _seconds = 120;
        _code = '';
      });
      _otpKey.currentState?.clear();
      _startTimer();
      showAppSnack(context, 'کد تأیید دوباره ارسال شد.', success: true);
    } catch (e) {
      setState(() => _error =
          e is ApiException ? e.message : 'ارسال دوباره کد ناموفق بود.');
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPageShell(
      title: 'تأیید شماره موبایل',
      subtitle: 'کد ۶ رقمی ارسال‌شده به ${faNum(_mobile)} را وارد کن.',
      icon: Icons.mark_email_read_rounded,
      body: (context) {
        final c = context.colors;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OtpInput(
              key: _otpKey,
              enabled: !_loading,
              onCompleted: (v) {
                _code = v;
                _verify(v);
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: c.error, fontSize: 11.5, fontFamily: 'Yekan'),
              ),
            ],
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'تأیید و ورود',
              loading: _loading,
              onPressed: _loading ? null : () => _verify(),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                TextButton(
                  onPressed: () => context.pop(),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'ویرایش شماره',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: c.textSecondary,
                      fontFamily: 'Yekan',
                    ),
                  ),
                ),
                const Spacer(),
                if (_seconds > 0)
                  Text(
                    'ارسال دوباره در ${faNum(_seconds ~/ 60)}:${faNum((_seconds % 60).toString().padLeft(2, '0'))}',
                    style: TextStyle(
                        fontSize: 10.5,
                        color: c.textTertiary,
                        fontFamily: 'Yekan'),
                  )
                else
                  TextButton(
                    onPressed: _resending ? null : _resend,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: _resending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('ارسال دوباره کد',
                            style: TextStyle(fontSize: 11.5)),
                  ),
              ],
            ),
            if (_devCode != null && _devCode!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.warning.withValues(alpha: 0.10),
                  borderRadius: AppRadius.r12,
                  border: Border.all(color: c.warning.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.science_outlined, size: 18, color: c.warning),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'حالت توسعه — کد آزمایشی: ${faNum(_devCode)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                          fontFamily: 'Yekan',
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: _devCode!));
                        showAppSnack(context, 'کد کپی شد.', success: true);
                      },
                      child:
                          Icon(Icons.copy_rounded, size: 16, color: c.warning),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
