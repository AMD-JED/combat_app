import 'package:flutter/material.dart';

/// Minimal Markdown for the coach's replies (Gemini answers with `**bold**`,
/// `### headings`, `* bullets` and `---` rules). Anything else is shown as
/// plain text, so no extra package is needed.
TextSpan coachMarkdown(String text, TextStyle base) {
  final spans = <InlineSpan>[];
  final lines = text.replaceAll('\r\n', '\n').split('\n');

  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];
    var style = base;
    final trimmed = line.trim();

    if (RegExp(r'^[-*_]{3,}$').hasMatch(trimmed)) {
      // Horizontal rule: just a blank separation.
      if (i < lines.length - 1) spans.add(const TextSpan(text: '\n'));
      continue;
    }

    final heading = RegExp(r'^#{1,6}\s+(.*)$').firstMatch(trimmed);
    if (heading != null) {
      line = heading.group(1)!;
      style = base.copyWith(fontWeight: FontWeight.w800, fontSize: (base.fontSize ?? 14) + 1);
    } else {
      final bullet = RegExp(r'^[*\-+]\s+(.*)$').firstMatch(trimmed);
      if (bullet != null) line = '•  ${bullet.group(1)}';
    }

    spans.addAll(_inline(line, style));
    if (i < lines.length - 1) spans.add(const TextSpan(text: '\n'));
  }
  return TextSpan(style: base, children: spans);
}

/// `**bold**` segments of one line.
List<InlineSpan> _inline(String line, TextStyle style) {
  final result = <InlineSpan>[];
  final bold = RegExp(r'\*\*(.+?)\*\*');
  var cursor = 0;
  for (final m in bold.allMatches(line)) {
    if (m.start > cursor) result.add(TextSpan(text: line.substring(cursor, m.start), style: style));
    result.add(TextSpan(text: m.group(1), style: style.copyWith(fontWeight: FontWeight.w800)));
    cursor = m.end;
  }
  if (cursor < line.length) result.add(TextSpan(text: line.substring(cursor), style: style));
  return result;
}
