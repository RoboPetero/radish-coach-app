import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:google_fonts/google_fonts.dart';

class MarkdownMessage extends StatelessWidget {
  final String data;
  final Color textColor;
  final double fontSize;
  final double lineHeight;
  final FontWeight fontWeight;
  final Color? linkColor;
  final Color? codeBackgroundColor;
  final Color? quoteStripeColor;
  final EdgeInsets blockquotePadding;

  const MarkdownMessage({
    super.key,
    required this.data,
    required this.textColor,
    this.fontSize = 14,
    this.lineHeight = 1.42,
    this.fontWeight = FontWeight.w500,
    this.linkColor,
    this.codeBackgroundColor,
    this.quoteStripeColor,
    this.blockquotePadding =
        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  });

  @override
  Widget build(BuildContext context) {
    final String normalizedData = data.replaceAll('\r\n', '\n').trim();
    final TextStyle baseTextStyle = GoogleFonts.dmSans(
      color: textColor,
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: lineHeight,
      letterSpacing: 0.1,
    );
    final Color resolvedLinkColor = linkColor ?? textColor;
    final Color resolvedCodeBackgroundColor =
        codeBackgroundColor ?? textColor.withValues(alpha: 0.12);
    final Color resolvedQuoteStripeColor =
        quoteStripeColor ?? textColor.withValues(alpha: 0.22);

    if (normalizedData.isEmpty) {
      return const SizedBox.shrink();
    }

    return MarkdownBody(
      data: normalizedData,
      selectable: true,
      shrinkWrap: true,
      softLineBreak: true,
      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: baseTextStyle,
        pPadding: EdgeInsets.zero,
        a: baseTextStyle.copyWith(
          color: resolvedLinkColor,
          decoration: TextDecoration.underline,
          decorationColor: resolvedLinkColor,
        ),
        strong: baseTextStyle.copyWith(fontWeight: FontWeight.w700),
        em: baseTextStyle.copyWith(fontStyle: FontStyle.italic),
        del: baseTextStyle.copyWith(
          decoration: TextDecoration.lineThrough,
        ),
        code: baseTextStyle.copyWith(
          fontFamily: 'monospace',
          backgroundColor: resolvedCodeBackgroundColor,
        ),
        codeblockDecoration: BoxDecoration(
          color: resolvedCodeBackgroundColor,
          borderRadius: BorderRadius.circular(10),
        ),
        codeblockPadding: const EdgeInsets.all(12),
        blockquote: baseTextStyle.copyWith(
          color: textColor.withValues(alpha: 0.92),
        ),
        blockquotePadding: blockquotePadding,
        blockquoteDecoration: BoxDecoration(
          color: resolvedCodeBackgroundColor.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(10),
          border: Border(
            left: BorderSide(color: resolvedQuoteStripeColor, width: 3),
          ),
        ),
        listBullet: baseTextStyle,
        h1: baseTextStyle.copyWith(
            fontSize: fontSize + 8, fontWeight: FontWeight.w700),
        h2: baseTextStyle.copyWith(
            fontSize: fontSize + 6, fontWeight: FontWeight.w700),
        h3: baseTextStyle.copyWith(
            fontSize: fontSize + 4, fontWeight: FontWeight.w700),
        h4: baseTextStyle.copyWith(
            fontSize: fontSize + 2, fontWeight: FontWeight.w700),
        h5: baseTextStyle.copyWith(
            fontSize: fontSize + 1, fontWeight: FontWeight.w700),
        h6: baseTextStyle.copyWith(
            fontSize: fontSize, fontWeight: FontWeight.w700),
        horizontalRuleDecoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: textColor.withValues(alpha: 0.18),
            ),
          ),
        ),
      ),
    );
  }
}
