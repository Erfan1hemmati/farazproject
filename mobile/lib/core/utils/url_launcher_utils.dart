import 'package:url_launcher/url_launcher.dart';

/// Opens external links robustly, including Persian/Unicode URLs.
///
/// Android 11+ needs VIEW intents in AndroidManifest (configured); we still try
/// both the parsed URI and a fully percent-encoded fallback because some
/// publishers expose unencoded Persian slugs.
Future<bool> openExternalUrl(String raw) async {
  final url = raw.trim().replaceAll('\n', '').replaceAll('\r', '');
  if (url.isEmpty) return false;
  final candidates = <Uri>[];
  final parsed = Uri.tryParse(url);
  if (parsed != null) candidates.add(parsed);
  try {
    final encoded = Uri.parse(Uri.encodeFull(url));
    if (!candidates.any((u) => u.toString() == encoded.toString())) {
      candidates.add(encoded);
    }
  } catch (_) {}
  for (final uri in candidates) {
    try {
      final launched =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (launched) return true;
    } catch (_) {}
  }
  return false;
}
