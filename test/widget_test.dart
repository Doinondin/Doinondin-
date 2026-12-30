import 'package:flutter_test/flutter_test.dart';

import 'package:doinondin/main.dart';

void main() {
  testWidgets('Doinondin home page displays its welcome content', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Doinondin'), findsOneWidget);
    expect(find.text('Your Everyday Smart Toolkit'), findsOneWidget);
    expect(
      find.text('A simple home for the tools you use every day.'),
      findsOneWidget,
    );
  });
}
