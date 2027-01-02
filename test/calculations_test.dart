import 'package:doinondin/calculations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('calculator percentage semantics are correct for each operator', () {
    expect(CalculatorExpression.evaluateString('1000 - 50%'), '500');
    expect(CalculatorExpression.evaluateString('1000 + 50%'), '1500');
    expect(CalculatorExpression.evaluateString('1000 * 50%'), '500');
    expect(CalculatorExpression.evaluateString('1000 / 50%'), '2000');
  });

  test('calculator preserves decimal and large-number precision', () {
    expect(CalculatorExpression.evaluateString('0.1 + 0.2'), '0.3');
    expect(CalculatorExpression.evaluateString('999999999 + 1'), '1000000000');
    expect(
      CalculatorExpression.evaluateString('1000000000 * 1000000'),
      '1000000000000000',
    );
  });

  test('calculator handles negatives, precedence, and chained expressions', () {
    expect(CalculatorExpression.evaluateString('-25 + 5'), '-20');
    expect(CalculatorExpression.evaluateString('(2 + 3) * 4'), '20');
    expect(CalculatorExpression.evaluateString('10 / 4'), '2.5');
    expect(
      CalculatorExpression.evaluateString('((1000 - 50%) + 2) * 3'),
      '1506',
    );
  });

  test('calculator rejects division by zero', () {
    expect(
      () => CalculatorExpression.evaluate('10 / 0'),
      throwsFormatException,
    );
  });
}
