// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';

import 'package:student_card/main.dart';

void main() {
  testWidgets('Student card creator screen loads', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Create Student Card'), findsOneWidget);
    expect(find.text('Step 1 — Pick front side'), findsOneWidget);
    expect(find.text('Step 2 — Pick back side'), findsOneWidget);
    expect(find.text('Generate & Save PDF'), findsOneWidget);
    expect(find.text('WIDE'), findsNWidgets(2));
  });
}
