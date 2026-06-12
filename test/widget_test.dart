import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dungen/main.dart';

void main() {
  testWidgets('Dashboard UI render smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Verify that the portal labels are rendered
    expect(find.text('FAVORITES'), findsOneWidget);
    expect(find.text('SETTINGS'), findsOneWidget);
    expect(find.text('MEDIA VAULT'), findsOneWidget);

    // Verify that the capsule buttons are rendered
    expect(find.text('VIDEO'), findsOneWidget);
    expect(find.text('AUDIO'), findsOneWidget);
  });
}
