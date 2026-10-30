import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:combat_app_frontend/screens/coach/coach_markdown.dart';

void main() {
  const base = TextStyle(fontSize: 14);

  String plain(TextSpan s) => s.toPlainText();

  test('removes ** markers and keeps the words', () {
    final span = coachMarkdown('A **strong** word', base);
    expect(plain(span), 'A strong word');
  });

  test('bold segments get a heavier weight', () {
    final span = coachMarkdown('x **y**', base);
    final bold = span.children!.whereType<TextSpan>().firstWhere((s) => s.text == 'y');
    expect(bold.style!.fontWeight, FontWeight.w800);
  });

  test('turns bullets into dots and drops ### and ---', () {
    final span = coachMarkdown('### Title\n* one\n- two\n---\nend', base);
    final text = plain(span);
    expect(text.contains('#'), isFalse);
    expect(text.contains('---'), isFalse);
    expect(text, contains('•  one'));
    expect(text, contains('•  two'));
    expect(text, contains('Title'));
    expect(text, contains('end'));
  });

  test('plain text is untouched', () {
    expect(plain(coachMarkdown('Hello there', base)), 'Hello there');
  });
}
