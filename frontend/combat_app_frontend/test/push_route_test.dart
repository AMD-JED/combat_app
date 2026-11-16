import 'package:combat_app_frontend/services/push_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pushRouteFor maps notification types to screens', () {
    expect(pushRouteFor({'type': 'sparring_request'}), '/sparring');
    expect(pushRouteFor({'type': 'sparring_response'}), '/sparring');
    expect(pushRouteFor({'type': 'session_reminder'}), '/training');
    expect(pushRouteFor({'type': 'message'}), '/notifications');
    expect(pushRouteFor({'type': 'reaction'}), '/notifications');
    expect(pushRouteFor({'type': 'comment'}), '/notifications');
    expect(pushRouteFor({}), isNull);
  });

  test('PushService is a safe no-op before init', () async {
    expect(PushService.instance.isReady, isFalse);
    await PushService.instance.register();
    await PushService.instance.unregister();
  });
}
