import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/buttons.dart';
import '../../shared/providers/app_providers.dart';

class PaymentSheet extends ConsumerStatefulWidget {
  const PaymentSheet({
    super.key,
    required this.paymentId,
    required this.courseTitle,
    required this.amountToman,
    required this.onPaid,
  });

  final String paymentId;
  final String courseTitle;
  final int amountToman;
  final VoidCallback onPaid;

  @override
  ConsumerState<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<PaymentSheet> {
  Timer? _timer;
  bool _checking = false;
  String _status = 'pending';
  String? _message;
  String? _refId;

  bool get _paid => _status == 'paid';
  bool get _failed => _status == 'failed';

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _check());
    _check();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    if (_checking) return;
    _checking = true;
    try {
      final result = await ref
          .read(catalogRepositoryProvider)
          .paymentStatus(widget.paymentId);
      if (!mounted) return;
      setState(() {
        _status = result.enrolled ? 'paid' : result.status;
        _refId = result.refId;
      });
      if (result.enrolled || result.status == 'paid') {
        _timer?.cancel();
        _timer = null;
        widget.onPaid();
      } else if (result.status == 'failed') {
        _timer?.cancel();
        _timer = null;
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _message = error.toString());
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: c.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: c.border,
              borderRadius: AppRadius.pillR,
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: _paid
                  ? LinearGradient(colors: [c.success, const Color(0xFF34D399)])
                  : _failed
                      ? LinearGradient(
                          colors: [c.error, const Color(0xFFFF8A5C)])
                      : LinearGradient(colors: [c.primary, c.accentBlue]),
              boxShadow: [
                BoxShadow(
                  color: (_paid
                          ? c.success
                          : _failed
                              ? c.error
                              : c.primary)
                      .withValues(alpha: 0.30),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              _paid
                  ? Icons.check_rounded
                  : _failed
                      ? Icons.close_rounded
                      : Icons.lock_outline_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            _paid
                ? 'پرداخت با موفقیت انجام شد'
                : _failed
                    ? 'پرداخت انجام نشد'
                    : 'پرداخت دوره',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 5),
          Text(
            widget.courseTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: c.surfaceAlt,
              borderRadius: AppRadius.r16,
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Icon(Icons.payments_outlined, size: 18, color: c.primary),
                const SizedBox(width: 8),
                Text(
                  'مبلغ قابل پرداخت',
                  style: TextStyle(
                      fontSize: 11,
                      color: c.textSecondary,
                      fontFamily: 'Yekan'),
                ),
                const Spacer(),
                Text(
                  '${faNum(widget.amountToman)} تومان',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                    fontFamily: 'Yekan',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_paid) ...[
            Text(
              'دوره برای حساب تو فعال شد و از همین حالا می‌تونی یادگیری رو شروع کنی.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if ((_refId ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'کد پیگیری: ${_refId!}',
                style: TextStyle(
                    fontSize: 10, color: c.textTertiary, fontFamily: 'Yekan'),
              ),
            ],
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'شروع یادگیری',
              icon: Icons.play_arrow_rounded,
              onPressed: () => Navigator.pop(context),
            ),
          ] else if (_failed) ...[
            Text(
              _message ??
                  'پرداخت تأیید نشد. اگر مبلغ کسر شده، چند لحظه دیگر دوباره بررسی کن.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: 'بررسی دوباره',
              icon: Icons.refresh_rounded,
              loading: _checking,
              onPressed: _checking
                  ? null
                  : () {
                      setState(() {
                        _status = 'pending';
                        _message = null;
                      });
                      _timer ??= Timer.periodic(
                          const Duration(seconds: 3), (_) => _check());
                      _check();
                    },
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('بستن'),
            ),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(
                  'در حال بررسی پرداخت...',
                  style: TextStyle(
                      fontSize: 11,
                      color: c.textSecondary,
                      fontFamily: 'Yekan'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'پرداخت را در مرورگر زرین‌پال کامل کن؛ بعد از پرداخت، همین صفحه خودکار به‌روزرسانی می‌شود.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: 'بررسی وضعیت پرداخت',
              icon: Icons.refresh_rounded,
              loading: _checking,
              onPressed: _checking ? null : _check,
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('بستن'),
            ),
          ],
        ],
      ),
    );
  }
}
