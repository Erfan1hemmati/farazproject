import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:tapsell_plus/NativeAdData.dart';
import 'package:tapsell_plus/NativeAdPayload.dart';
import 'package:tapsell_plus/tapsell_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

const _tapsellAppKey =
    'peolobfaiertabomclgcnprrdtldbknosschrgnghcaspnpmmfpabjcmiipoccfjmbfaok';
const _tapsellNativeZoneId = '6b11dbcc27124e4eb3a34583';

Future<bool>? _tapsellInit;

Future<bool> _ensureTapsell() {
  return _tapsellInit ??= TapsellPlus.instance.initialize(_tapsellAppKey);
}

/// A Tapsell native/standard (همسان) ad rendered with FARAZ's own card design.
///
/// Ads are only requested on Android. The widget stays invisible until native
/// ad data arrives, so it never reserves a blank/empty ad slot.
class TapsellNativeAdBanner extends StatefulWidget {
  const TapsellNativeAdBanner({super.key, this.compact = false, this.onClose});

  final bool compact;
  final VoidCallback? onClose;

  @override
  State<TapsellNativeAdBanner> createState() => _TapsellNativeAdBannerState();
}

class _TapsellNativeAdBannerState extends State<TapsellNativeAdBanner> {
  String? _responseId;
  NativeAdData? _data;
  bool _failed = false;
  bool _dismissed = false;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get _hasContent {
    final data = _data;
    if (data == null) return false;
    return (data.title ?? '').trim().isNotEmpty ||
        (data.description ?? '').trim().isNotEmpty ||
        (data.landscapeImageUrl ?? '').trim().isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    if (_supported) unawaited(_loadAd());
  }

  Future<void> _loadAd() async {
    try {
      final initialized = await _ensureTapsell();
      if (!mounted) return;
      if (!initialized) {
        setState(() => _failed = true);
        return;
      }
      await TapsellPlus.instance.requestNativeAd(
        _tapsellNativeZoneId,
        onResponse: (map) {
          final responseId = map['response_id'];
          if (!mounted || responseId == null || responseId.isEmpty) {
            if (mounted) setState(() => _failed = true);
            return;
          }
          _responseId = responseId;
          unawaited(
            TapsellPlus.instance.showNativeAd(
              responseId,
              onOpened: _onPayload,
              onLoaded: _onPayload,
              onError: (error) {
                debugPrint('Tapsell native show error: $error');
                if (mounted) setState(() => _failed = true);
              },
            ),
          );
        },
        onError: (error) {
          debugPrint('Tapsell native request error: $error');
          if (mounted) setState(() => _failed = true);
        },
      );
    } catch (error) {
      debugPrint('Tapsell native ad request failed: $error');
      if (mounted) setState(() => _failed = true);
    }
  }

  void _onPayload(NativeAdPayload payload) {
    if (!mounted) return;
    if (payload is GeneralNativeAdPayload) {
      setState(() => _data = payload.ad);
    }
  }

  Future<void> _click() async {
    final responseId = _responseId;
    if (responseId == null) return;
    await TapsellPlus.instance.nativeBannerAdClicked(responseId);
  }

  void _dismiss() {
    setState(() {
      _dismissed = true;
      _data = null;
    });
    widget.onClose?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (!_supported || _failed || _dismissed || _responseId == null) {
      return const SizedBox.shrink();
    }
    if (!_hasContent) return const SizedBox.shrink();
    return _AdCard(
      data: _data!,
      compact: widget.compact,
      onTap: _click,
      onClose: _dismiss,
    );
  }
}

class _AdCard extends StatelessWidget {
  const _AdCard({
    required this.data,
    required this.compact,
    required this.onTap,
    required this.onClose,
  });

  final NativeAdData data;
  final bool compact;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = (data.title ?? '').trim();
    final description = (data.description ?? '').trim();
    final cta = (data.callToActionText ?? '').trim();
    final logo = (data.iconUrl ?? '').trim();
    final banner =
        (data.landscapeImageUrl ?? data.portraitImageUrl ?? '').trim();
    final logoSize = compact ? 38.0 : 46.0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppRadius.r16,
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: AppRadius.r16,
            border: Border.all(color: c.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: c.isDark ? 0.35 : 0.06),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(12, 10, 8, compact ? 10 : 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _AdLogo(url: logo, size: logoSize),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: c.primary.withValues(alpha: 0.10),
                                  borderRadius: AppRadius.pillR,
                                ),
                                child: Text(
                                  'تبلیغ',
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    color: c.primary,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'Yekan',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  title.isEmpty ? 'محتوای تبلیغاتی' : title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: compact ? 11.5 : 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                    fontFamily: 'Yekan',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            description.isEmpty
                                ? 'برای مشاهده جزئیات بیشتر ضربه بزن.'
                                : description,
                            maxLines: compact ? 1 : 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              height: 1.6,
                              color: c.textSecondary,
                              fontFamily: 'Yekan',
                            ),
                          ),
                          if (cta.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                    colors: [c.primary, c.accentBlue]),
                                borderRadius: AppRadius.pillR,
                              ),
                              child: Text(
                                cta,
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'Yekan',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    InkWell(
                      borderRadius: AppRadius.pillR,
                      onTap: onClose,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(Icons.close_rounded,
                            size: 16, color: c.textTertiary),
                      ),
                    ),
                  ],
                ),
              ),
              if (!compact && banner.isNotEmpty)
                Image.network(
                  banner,
                  height: 96,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdLogo extends StatelessWidget {
  const _AdLogo({required this.url, required this.size});
  final String url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (url.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(colors: [c.primary, c.accentBlue]),
        ),
        child:
            const Icon(Icons.campaign_rounded, color: Colors.white, size: 22),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          width: size,
          height: size,
          color: c.surfaceAlt,
          child: Icon(Icons.campaign_outlined, color: c.textTertiary),
        ),
      ),
    );
  }
}
