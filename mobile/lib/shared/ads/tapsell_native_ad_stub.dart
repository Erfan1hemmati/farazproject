import 'package:flutter/widgets.dart';

/// Tapsell's native ad plugin is Android-only. On web (and other platforms)
/// this renders nothing rather than showing fake sponsored content.
class TapsellNativeAdBanner extends StatelessWidget {
  const TapsellNativeAdBanner({super.key, this.compact = false, this.onClose});

  final bool compact;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
