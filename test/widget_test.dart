import 'package:doinondin/calculations.dart';
import 'package:doinondin/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('splash opens home with all 24 tools', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('Doinondin'), findsOneWidget);
    expect(find.text('Your Everyday Smart Toolkit'), findsOneWidget);
    expect(find.text('PREMIUM'), findsWidgets);
    expect(find.text('Developer by: Lifat-Sumaiya'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to your toolkit'), findsOneWidget);
    expect(toolCatalog, hasLength(24));
    expect(toolCatalog.map((tool) => tool.id).toSet(), hasLength(24));
    expect(toolCatalog.map((tool) => tool.id), [
      'calculator',
      'percentage',
      'age',
      'converter',
      'currency',
      'words',
      'case',
      'qr-generator',
      'qr-scanner',
      'clock',
      'stopwatch',
      'timer',
      'notes',
      'todo',
      'reminders',
      'calendar',
      'shopping',
      'income',
      'expenses',
      'bmi',
      'document-scanner',
      'pdf-tools',
      'passport-photo',
      'fitness',
    ]);
    expect(find.text('Basic Calculator'), findsOneWidget);
    expect(find.text('PREMIUM'), findsWidgets);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Developer by: Lifat-Sumaiya'), findsOneWidget);
  });

  testWidgets('search result opens the matching tool', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Basic Calculator');
    await tester.pumpAndSettle();
    expect(find.text('Basic Calculator'), findsNWidgets(2));

    await tester.tap(find.text('Basic Calculator').last);
    await tester.pumpAndSettle();
    expect(find.text('Calculate'), findsOneWidget);
  });

  test('age calculation and unit conversions are accurate', () {
    final age = calculateAge(DateTime(2000, 6, 15), DateTime(2026, 12, 30));
    expect(age.years, 26);
    expect(age.months, 6);
    expect(age.days, 15);

    expect(
      convertUnit(category: 'Length', from: 'Meter', to: 'Foot', value: 1),
      closeTo(3.280839895, 0.000001),
    );
  });

  test('BMI, text statistics and text case conversion', () {
    expect(calculateBmi(70, 175), closeTo(22.857142857, 0.000001));
    expect(bmiCategory(calculateBmi(70, 175)), 'Normal weight');

    final stats = countText('Hello world.\n\nThis is Doinondin.');
    expect(stats.words, 5);
    expect(stats.characters, 32);
    expect(stats.paragraphs, 2);
    expect(convertTextCase('hello world', 'UPPERCASE'), 'HELLO WORLD');
  });
}
