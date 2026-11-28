import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _prefsKey = 'welcome_accepted_v1';

/// `null` while the saved choice is still loading, then true/false.
/// Until it is true the router keeps a signed-in person on /welcome (the
/// intro + terms/privacy acceptance shown once per device).
class WelcomeNotifier extends StateNotifier<bool?> {
  WelcomeNotifier() : super(null) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      state = prefs.getBool(_prefsKey) ?? false;
    } catch (_) {
      state = false;
    }
  }

  Future<void> accept() async {
    state = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, true);
    } catch (_) {
      // Still accepted for this run; the screen just shows again next launch.
    }
  }
}

final welcomeAcceptedProvider =
    StateNotifierProvider<WelcomeNotifier, bool?>((ref) => WelcomeNotifier());
