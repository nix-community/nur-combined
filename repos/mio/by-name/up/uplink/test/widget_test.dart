import 'dart:typed_data';
// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:uplink/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("app.uplink/theme"),
          (_) async => null,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('pasteboard'),
          (_) async => Uint8List(5),
        );
  });

  testWidgets('clipboard upload can be cancelled before sending', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    final paste = find.text('Paste Image from Clipboard');
    await tester.ensureVisible(paste);
    await tester.tap(paste);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Upload clipboard image?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('UI elements smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Verify that our title and buttons are present.
    expect(find.text('Uplink Pastebin'), findsOneWidget);
    expect(find.text('Upload Text'), findsOneWidget);
    expect(find.text('Paste Image from Clipboard'), findsOneWidget);
    expect(find.text('Select File to Upload'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });
}
