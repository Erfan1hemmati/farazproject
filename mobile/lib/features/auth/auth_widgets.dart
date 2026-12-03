import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/persian.dart';
import '../../core/widgets/backgrounds.dart';

/// Shared, card-free shell for the dark authentication flow.
///
/// The [body] builder is invoked inside the dark theme, so every field and
/// label receives the dark palette even when the app is in light mode.
class AuthPageShell extends StatelessWidget {
  const AuthPageShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.body,
    this.footerBuilder,
    this.showBack = true,
    this.showBadge = true,
    this.badgeColors,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final WidgetBuilder body;
  final WidgetBuilder? footerBuilder;
  final bool showBack;
  final bool showBadge;
  final List<Color>? badgeColors;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.dark(),
      child: Builder(
        builder: (context) {
          final canPop = context.canPop();
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: Scaffold(
              backgroundColor: Colors.black,
              body: ImmersiveBackground(
                child: SafeArea(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 10, 24, 28),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                              minHeight: constraints.maxHeight - 38),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (showBack && canPop) ...[
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: IconButton(
                                    onPressed: () => context.pop(),
                                    icon: const Icon(Icons.arrow_back_rounded,
                                        color: Colors.white),
                                    style: IconButton.styleFrom(
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.08),
                                      side: BorderSide(
                                          color: Colors.white
                                              .withValues(alpha: 0.14)),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                              ] else
                                const SizedBox(height: 6),
                              if (showBadge) ...[
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Container(
                                    width: 58,
                                    height: 58,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(19),
                                      gradient: LinearGradient(
                                        begin: Alignment.topRight,
                                        end: Alignment.bottomLeft,
                                        colors: badgeColors ??
                                            const [
                                              BrandColors.electric,
                                              BrandColors.blue,
                                              BrandColors.accentBlue,
                                            ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: BrandColors.blue
                                              .withValues(alpha: 0.42),
                                          blurRadius: 28,
                                          offset: const Offset(0, 12),
                                        ),
                                      ],
                                    ),
                                    child: Icon(icon,
                                        color: Colors.white, size: 29),
                                  ),
                                ),
                                const SizedBox(height: 20),
                              ],
                              Text(
                                title,
                                style: const TextStyle(
                                  fontFamily: 'Yekan',
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  height: 1.45,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Text(
                                subtitle,
                                style: TextStyle(
                                  fontFamily: 'Yekan',
                                  fontSize: 13,
                                  height: 1.9,
                                  color: Colors.white.withValues(alpha: 0.62),
                                ),
                              ),
                              const SizedBox(height: 26),
                              body(context),
                              if (footerBuilder != null) ...[
                                const SizedBox(height: 18),
                                footerBuilder!(context),
                              ],
                              const SizedBox(height: 20),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Six accessible OTP boxes backed by real text controllers.
class OtpInput extends StatefulWidget {
  const OtpInput({super.key, required this.onCompleted, this.enabled = true});
  final ValueChanged<String> onCompleted;
  final bool enabled;

  @override
  State<OtpInput> createState() => OtpInputState();
}

class OtpInputState extends State<OtpInput> {
  final _controllers = List.generate(6, (_) => TextEditingController());
  final _focusNodes = List.generate(6, (_) => FocusNode());

  String get value => _controllers.map((e) => e.text).join();

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _onChanged(int index, String text) {
    final digits = enNum(text).replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 1) {
      for (var i = 0; i < 6; i++) {
        _controllers[i].text = i < digits.length ? digits[i] : '';
      }
      final next = digits.length.clamp(0, 5);
      _focusNodes[next].requestFocus();
    } else {
      _controllers[index].text = digits;
      if (digits.isNotEmpty && index < 5) _focusNodes[index + 1].requestFocus();
      if (digits.isEmpty && index > 0) _focusNodes[index - 1].requestFocus();
    }
    final v = value;
    if (v.length == 6) {
      FocusScope.of(context).unfocus();
      widget.onCompleted(v);
    }
  }

  void clear() {
    for (final c in _controllers) {
      c.text = '';
    }
    _focusNodes.first.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 8.0;
          final boxWidth =
              ((constraints.maxWidth - gap * 5) / 6).clamp(36.0, 52.0);
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(6, (i) {
              final filled = _controllers[i].text.isNotEmpty;
              return SizedBox(
                width: boxWidth,
                height: 56,
                child: TextField(
                  controller: _controllers[i],
                  focusNode: _focusNodes[i],
                  enabled: widget.enabled,
                  autofocus: i == 0,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 6,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩]')),
                  ],
                  style: TextStyle(
                    fontFamily: 'Yekan',
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    filled: true,
                    fillColor: filled
                        ? c.primary.withValues(alpha: 0.14)
                        : c.surfaceAlt,
                    contentPadding: EdgeInsets.zero,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadius.r12,
                      borderSide: BorderSide(
                        color: filled
                            ? c.primary.withValues(alpha: 0.55)
                            : c.border,
                        width: filled ? 1.5 : 1,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: AppRadius.r12,
                      borderSide: BorderSide(color: c.primary, width: 1.8),
                    ),
                  ),
                  onChanged: (v) => _onChanged(i, v),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

class AuthLinkText extends StatelessWidget {
  const AuthLinkText(
      {super.key,
      required this.prefix,
      required this.action,
      required this.onTap});
  final String prefix;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        children: [
          Text(prefix, style: Theme.of(context).textTheme.bodySmall),
          TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              action,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: c.primary,
                fontFamily: 'Yekan',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
