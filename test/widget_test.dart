import 'package:flutter_test/flutter_test.dart';

import 'package:my_courses_notebook/main.dart';

void main() {
  testWidgets('App starts on the login page', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
  });
}
