import 'package:doinondin/calculations.dart';
import 'package:doinondin/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('splash opens home with all 23 tools', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('Doinondin'), findsOneWidget);
    expect(find.text('Your Everyday Smart Toolkit'), findsOneWidget);
    expect(find.text('PREMIUM'), findsOneWidget);
    expect(find.text('Developer by: Lifat-Sumaiya'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to your toolkit'), findsOneWidget);
    expect(toolCatalog, hasLength(23));
    expect(find.text('Basic Calculator'), findsOneWidget);
    expect(find.text('PREMIUM'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Developer by: Lifat-Sumaiya'), findsOneWidget);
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

  test(
    'calculator expression handles decimals, parentheses and percentage',
    () {
      expect(CalculatorExpression.evaluate('(2 + 3) * 4'), 20);
      expect(CalculatorExpression.evaluate('10 / 4'), 2.5);
      expect(CalculatorExpression.evaluate('50% * 200'), 100);
    },
  );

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
