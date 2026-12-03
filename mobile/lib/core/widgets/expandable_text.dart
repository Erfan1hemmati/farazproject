import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Normalizes whitespace and line breaks so long body text reads cleanly.
///
/// Scraped job descriptions often arrive as one long run of text with inline
/// section headings and `*` markers. This adds light structure so the expanded
/// view stays readable without changing the wording.
String tidyBodyText(String input) {
  var text = input.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  text = text.replaceAll(RegExp(r'[ \t]+'), ' ');
  text = text.replaceAll(RegExp(r' *\n *'), '\n');

  // Turn inline asterisk markers into proper bullet lines.
  text = text.replaceAll(RegExp(r'[ \t]\*+[ \t]*'), '\n• ');
  text = text.replaceAllMapped(
    RegExp(r'(^|\n)\*+[ \t]*'),
    (match) => '${match.group(1) ?? ''}• ',
  );

  // Add paragraph breaks before common section headings, but keep bullet
  // lines intact so headings that are themselves bullets stay bullets.
  final lines = text.split('\n');
  final structured = <String>[];
  for (final raw in lines) {
    final line = raw.trim();
    if (line.isEmpty) {
      structured.add('');
      continue;
    }
    if (line.startsWith('•') || line.startsWith('-')) {
      structured.add(line);
      continue;
    }
    var current = line;
    for (final marker in _sectionMarkers) {
      current = current.replaceAllMapped(
        RegExp('([^\n])${RegExp.escape(marker)}'),
        (match) => '${match.group(1)}\n\n$marker',
      );
    }
    structured.add(current);
  }
  text = structured.join('\n');

  text = text.replaceAll(RegExp(r' *\n *'), '\n');
  text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  text = text.replaceAllMapped(
    RegExp(r'(^|\n)[•*\-]\s*'),
    (match) => '${match.group(1) ?? ''}• ',
  );
  return text.trim();
}

const _sectionMarkers = <String>[
  'شرح وظایف و مسئولیت‌ها',
  'شرایط احراز و مهارت‌های موردنیاز',
  'شرایط و مهارت‌های موردنیاز',
  'مهارت‌های کلیدی تخصصی',
  'مهارت‌های کلیدی (پایه)',
  'شرایط کاری و نحوه همکاری',
  'مزایای همکاری',
  'مزیت‌های رقابتی',
  'شرایط همکاری',
  'ویژگی‌های شخصیتی',
  'مسئولیت‌ها:',
];

/// A readable body of text that clamps long content and lets the user expand
/// or collapse it in place with a «بیشتر / کمتر» action.
class ExpandableText extends StatefulWidget {
  const ExpandableText(
    this.text, {
    super.key,
    this.collapsedLines = 6,
    this.style,
    this.textAlign = TextAlign.justify,
    this.expandLabel = 'بیشتر',
    this.collapseLabel = 'کمتر',
  });

  final String text;
  final int collapsedLines;
  final TextStyle? style;
  final TextAlign textAlign;
  final String expandLabel;
  final String collapseLabel;

  @override
  State<ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<ExpandableText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final base = widget.style ?? Theme.of(context).textTheme.bodyMedium;
    final style = base?.copyWith(height: base.height ?? 1.9) ??
        const TextStyle(fontFamily: 'Yekan', fontSize: 13, height: 1.9);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: widget.collapsedLines,
          textDirection: Directionality.of(context),
          textAlign: widget.textAlign,
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.maybeLocaleOf(context),
        )..layout(maxWidth: maxWidth);
        final overflows = painter.didExceedMaxLines;
        painter.dispose();

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeInOutCubic,
              alignment: Alignment.topCenter,
              child: Text(
                widget.text,
                style: style,
                textAlign: widget.textAlign,
                maxLines: _expanded ? null : widget.collapsedLines,
                overflow:
                    _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
              ),
            ),
            if (overflows) ...[
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Material(
                  color: c.primary.withValues(alpha: 0.09),
                  borderRadius: AppRadius.pillR,
                  child: InkWell(
                    borderRadius: AppRadius.pillR,
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _expanded
                                ? widget.collapseLabel
                                : widget.expandLabel,
                            style: TextStyle(
                              fontFamily: 'Yekan',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: c.primary,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            _expanded
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            size: 17,
                            color: c.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
