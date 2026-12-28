import 'package:combat_app_frontend/core/constants.dart';
import 'package:combat_app_frontend/widgets/web_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('relative API url resolves against the page origin', () {
    final page = Uri.parse('https://hub.example.com/#/feed');
    expect(ApiConfig.resolveBaseUrl('/api/v1', page),
        'https://hub.example.com/api/v1');
    expect(ApiConfig.resolveBaseUrl('http://10.0.2.2:8000/api/v1', page),
        'http://10.0.2.2:8000/api/v1');
  });

  testWidgets('wide window keeps a phone-width column', (tester) async {
    double? seen;
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => WebFrame(enabled: true, child: child!),
      home: Builder(builder: (context) {
        seen = MediaQuery.sizeOf(context).width;
        return const SizedBox.expand();
      }),
    ));
    expect(seen, WebFrame.maxWidth);
  });
}
