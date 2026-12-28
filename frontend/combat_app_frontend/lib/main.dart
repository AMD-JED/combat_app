import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme.dart';
import 'l10n/app_localizations.dart';
import 'providers/auth_provider.dart';
import 'providers/locale_provider.dart';
import 'providers/notifications_provider.dart';
import 'providers/sports_provider.dart';
import 'providers/theme_mode_provider.dart';
import 'router.dart';
import 'services/push_service.dart';
import 'widgets/web_frame.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PushService.instance.init();
  runApp(const ProviderScope(child: CombatSportsApp()));
}

class CombatSportsApp extends ConsumerStatefulWidget {
  const CombatSportsApp({super.key});

  @override
  ConsumerState<CombatSportsApp> createState() => _CombatSportsAppState();
}

class _CombatSportsAppState extends ConsumerState<CombatSportsApp> {
  final _subs = <StreamSubscription<dynamic>>[];
  String? _pendingRoute;

  @override
  void initState() {
    super.initState();
    _subs.add(PushService.instance.routeTaps.listen((route) {
      _pendingRoute = route;
      _openPendingRoute();
    }));
    _subs.add(PushService.instance.foregroundMessages.listen((_) {
      if (ref.read(authProvider).status == AuthStatus.authenticated) {
        ref.read(notificationsProvider.notifier).refreshCount();
      }
    }));
  }

  /// A tap can arrive while still on the splash/login screen (cold start):
  /// keep it until the session is ready, then open it.
  void _openPendingRoute() {
    final route = _pendingRoute;
    if (route == null) return;
    if (ref.read(authProvider).status != AuthStatus.authenticated) return;
    _pendingRoute = null;
    Future.microtask(() => ref.read(routerProvider).push(route));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authProvider, (_, next) {
      if (next.status == AuthStatus.authenticated) _openPendingRoute();
    });
    final router = ref.watch(routerProvider);
    final accent = ref.watch(currentSportAccentProvider);
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);

    return MaterialApp.router(
      title: 'Athletes Hub',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.themeFor(accent, brightness: Brightness.light),
      darkTheme: AppTheme.themeFor(accent, brightness: Brightness.dark),
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) => WebFrame(child: child!),
      // Language + theme are user preferences now (Settings screen), not
      // fixed decisions — see locale_provider.dart / theme_mode_provider.dart.
      // Flutter derives text direction from the active locale automatically
      // (Arabic -> RTL, French/English -> LTR), so no manual Directionality
      // wrapper is needed here anymore.
      locale: locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
