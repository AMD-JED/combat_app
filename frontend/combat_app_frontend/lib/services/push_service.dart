import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/constants.dart';

/// Screen to open when the user taps a push, from its `data` payload
/// (the backend sends `type` + `notification_id`, see
/// notification_service.create_and_push). Pure so it can be unit tested.
String? pushRouteFor(Map<String, dynamic> data) {
  final type = data['type']?.toString();
  switch (type) {
    case 'sparring_request':
    case 'sparring_response':
      return '/sparring';
    case 'session_reminder':
      return '/training';
    case null:
      return null;
    default:
      // message / reaction / comment: the list knows who the actor is and
      // opens the right chat or profile on tap.
      return '/notifications';
  }
}

/// Background / terminated handler. The OS already shows the notification
/// (the backend sends a `notification` block), so nothing to do here; it
/// only has to exist and be a top-level function.
@pragma('vm:entry-point')
Future<void> pushBackgroundHandler(RemoteMessage message) async {}

/// The ONE place that knows about Firebase on the app side (same isolation
/// idea as fcm_service.py on the backend). Everything is best-effort and a
/// silent no-op when Firebase is not configured, so the app runs exactly as
/// before until the Firebase setup is done.
///
/// Web needs the public Firebase web config + VAPID key through
/// `--dart-define` (see PUSH_SETUP.md). Android/iOS read the native files
/// (google-services.json / GoogleService-Info.plist).
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _vapidKey = String.fromEnvironment('FIREBASE_VAPID_KEY');

  bool _ready = false;
  String? _token;
  StreamSubscription<String>? _refreshSub;

  final _taps = StreamController<String>.broadcast();
  final _foreground = StreamController<void>.broadcast();

  /// Routes to open (user tapped a push).
  Stream<String> get routeTaps => _taps.stream;

  /// Fires when a push arrives while the app is open (refresh the badge).
  Stream<void> get foregroundMessages => _foreground.stream;

  bool get isReady => _ready;

  /// Call once from main(), before runApp. Never throws.
  Future<void> init() async {
    try {
      if (Firebase.apps.isEmpty) {
        if (_apiKey.isNotEmpty) {
          await Firebase.initializeApp(
            options: const FirebaseOptions(
              apiKey: _apiKey,
              appId: _appId,
              messagingSenderId: _senderId,
              projectId: _projectId,
            ),
          );
        } else if (!kIsWeb) {
          await Firebase.initializeApp(); // native config files
        } else {
          return; // web without config: push stays off
        }
      }
      FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);
      FirebaseMessaging.onMessage.listen((_) => _foreground.add(null));
      FirebaseMessaging.onMessageOpenedApp.listen(_emitTap);
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        // Delay so listeners (attached after runApp) receive it.
        Future.delayed(const Duration(milliseconds: 500), () => _emitTap(initial));
      }
      _ready = true;
    } catch (e) {
      debugPrint('Push disabled (Firebase not configured): $e');
    }
  }

  void _emitTap(RemoteMessage m) {
    final route = pushRouteFor(m.data);
    if (route != null) _taps.add(route);
  }

  /// Asks permission and registers this device for the signed-in account.
  Future<void> register() async {
    if (!_ready) return;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await messaging.getToken(
        vapidKey: kIsWeb && _vapidKey.isNotEmpty ? _vapidKey : null,
      );
      if (token == null) return;
      await _send(token);
      _refreshSub ??= messaging.onTokenRefresh.listen(_send);
    } catch (e) {
      debugPrint('Push register failed: $e');
    }
  }

  Future<void> _send(String token) async {
    _token = token;
    await ApiClient.instance.dio.post(
      ApiConfig.notificationDeviceTokens,
      data: {'fcm_token': token, 'platform': _platform()},
    );
  }

  /// Call BEFORE clearing the session so this device stops receiving the
  /// signed-out account's pushes.
  Future<void> unregister() async {
    final token = _token;
    if (!_ready || token == null) return;
    try {
      await ApiClient.instance.dio
          .delete(ApiConfig.notificationDeviceTokens, data: {'fcm_token': token})
          .timeout(const Duration(seconds: 4));
    } on DioException catch (e) {
      debugPrint('Push unregister failed: $e');
    } catch (_) {}
    _token = null;
  }

  static String _platform() {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  }
}
