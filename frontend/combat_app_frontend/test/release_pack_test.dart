import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:combat_app_frontend/core/error_text.dart';
import 'package:combat_app_frontend/l10n/app_localizations.dart';
import 'package:combat_app_frontend/screens/moderation/report_sheet.dart';
import 'package:combat_app_frontend/screens/onboarding/welcome_screen.dart';
import 'package:combat_app_frontend/screens/quick_create_sheet.dart';

Widget _app(Widget home) => ProviderScope(
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );

void main() {
  testWidgets('friendlyError translates known backend messages', (tester) async {
    late AppLocalizations l10n;
    await tester.pumpWidget(_app(Builder(builder: (context) {
      l10n = AppLocalizations.of(context)!;
      return const SizedBox();
    })));

    expect(
      friendlyError(l10n, 'An active sparring request already exists between you two (status: accepted)'),
      l10n.errSparringActive,
    );
    expect(friendlyError(l10n, 'You cannot message this user'), l10n.errBlockedAction);
    expect(friendlyError(l10n, 'Something unexpected'), 'Something unexpected');
  });

  testWidgets('welcome: terms must be accepted on the last slide', (tester) async {
    await tester.pumpWidget(_app(const WelcomeScreen()));

    expect(find.text('Skip'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Next'));
    await tester.pumpAndSettle();

    final start = find.widgetWithText(FilledButton, 'Get started');
    expect(start, findsOneWidget);
    expect(tester.widget<FilledButton>(start).onPressed, isNull);

    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
  });

  testWidgets('quick create sheet lists the create actions', (tester) async {
    await tester.pumpWidget(_app(Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => showQuickCreateSheet(context),
            child: const Text('open'),
          ),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    for (final label in ['Sparring call', 'Log a workout', 'Post', 'Reel', 'Story']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('report sheet offers the five reasons', (tester) async {
    await tester.pumpWidget(_app(Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => showReportSheet(context, targetType: 'post', targetId: 1),
            child: const Text('open'),
          ),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    for (final label in ['Spam', 'Harassment or abuse', 'Inappropriate content', 'Fake account or content', 'Other']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('Send report'), findsOneWidget);
  });
}
