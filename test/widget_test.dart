import 'package:flutter_test/flutter_test.dart';

import 'package:doinondin/main.dart';

void main() {
  testWidgets('splash screen automatically opens the Doinondin home page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Your Everyday Smart Toolkit'), findsOneWidget);
    expect(
      find.text('A simple home for the tools you use every day.'),
      findsOneWidget,
    );
    expect(find.text('Welcome to Doinondin'), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('Your Everyday Smart Toolkit'), findsNothing);
    expect(find.text('Doinondin'), findsOneWidget);
    expect(find.text('Welcome to Doinondin'), findsOneWidget);
    expect(
      find.text('Your tools and useful features will be available here.'),
      findsOneWidget,
    );
  });
}
