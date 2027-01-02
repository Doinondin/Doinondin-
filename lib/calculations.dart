import 'dart:math' as math;

class _Rational {
  const _Rational(this.numerator, this.denominator);

  final BigInt numerator;
  final BigInt denominator;

  static final _zero = BigInt.zero;
  static final _one = BigInt.one;
  static _Rational zero() => _Rational(_zero, _one);

  factory _Rational.fromDecimal(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) throw const FormatException('Expected a number');
    final sign = normalized.startsWith('-');
    final unsigned = normalized.replaceFirst(RegExp(r'^[-+]'), '');
    final parts = unsigned.split('.');
    if (parts.length > 2 ||
        parts.first.isEmpty ||
        (parts.length == 2 && parts.last.isEmpty)) {
      throw const FormatException('Invalid number');
    }
    final digits = parts.join();
    final scale = parts.length == 2 ? parts.last.length : 0;
    var numerator = BigInt.tryParse(digits);
    if (numerator == null) throw const FormatException('Invalid number');
    if (sign) numerator = -numerator;
    var denominator = _one;
    for (var i = 0; i < scale; i++) {
      denominator *= BigInt.from(10);
    }
    return _Rational(numerator, denominator)._reduced();
  }

  bool get isZero => numerator == _zero;

  _Rational _reduced() {
    if (denominator == _zero) throw const FormatException('Division by zero');
    var divisor = numerator.abs().gcd(denominator.abs());
    if (divisor == _zero) divisor = _one;
    var n = numerator ~/ divisor;
    var d = denominator ~/ divisor;
    if (d.isNegative) {
      n = -n;
      d = -d;
    }
    return _Rational(n, d);
  }

  _Rational operator +(_Rational other) => _Rational(
    numerator * other.denominator + other.numerator * denominator,
    denominator * other.denominator,
  )._reduced();

  _Rational operator -(_Rational other) => _Rational(
    numerator * other.denominator - other.numerator * denominator,
    denominator * other.denominator,
  )._reduced();

  _Rational operator *(_Rational other) => _Rational(
    numerator * other.numerator,
    denominator * other.denominator,
  )._reduced();

  _Rational operator /(_Rational other) {
    if (other.isZero) throw const FormatException('Division by zero');
    return _Rational(
      numerator * other.denominator,
      denominator * other.numerator,
    )._reduced();
  }

  _Rational operator -() => _Rational(-numerator, denominator);

  String format() {
    if (denominator == _one) return numerator.toString();

    final decimal = _formatDecimal();
    if (decimal != null) return decimal;

    var a = numerator.abs();
    var q = BigInt.zero;
    var r = a;
    final digits = <int>[];
    for (var i = 0; i < 15; i++) {
      r *= BigInt.from(10);
      q = r ~/ denominator;
      r %= denominator;
      digits.add(q.toInt());
      if (r == BigInt.zero) break;
    }
    while (digits.length > 1 && digits.last == 0) {
      digits.removeLast();
    }
    var whole = (numerator.abs() ~/ denominator).toString();
    var fraction = digits.join();
    if (numerator.isNegative) whole = '-$whole';
    return '$whole.$fraction';
  }

  String? _formatDecimal() {
    var d = denominator;
    var twos = 0;
    var fives = 0;
    while (d % BigInt.from(2) == BigInt.zero) {
      d ~/= BigInt.from(2);
      twos++;
    }
    while (d % BigInt.from(5) == BigInt.zero) {
      d ~/= BigInt.from(5);
      fives++;
    }
    if (d != _one) return null;
    var scale = twos > fives ? twos : fives;
    final denominatorScale = BigInt.from(10).pow(scale);
    final negative = numerator.isNegative;
    var scaled = numerator.abs() * (denominatorScale ~/ denominator);
    var text = scaled.toString().padLeft(scale + 1, '0');
    var whole = text.length <= scale
        ? '0'
        : text.substring(0, text.length - scale);
    var fraction = text.substring(text.length - scale);
    while (fraction.endsWith('0')) {
      fraction = fraction.substring(0, fraction.length - 1);
    }
    if (fraction.isEmpty) return '${negative ? '-' : ''}$whole';
    return '${negative ? '-' : ''}$whole.$fraction';
  }

  double toDouble() => double.parse(format());
}

class CalculatorExpression {
  CalculatorExpression._(this.source);

  final String source;
  var _index = 0;

  static double evaluate(String expression) =>
      _evaluateExact(expression).toDouble();

  static _Rational _evaluateExact(String expression) {
    final parser = CalculatorExpression._(expression.replaceAll(' ', ''));
    final value = parser._additive();
    if (parser._index != parser.source.length) {
      throw const FormatException('Invalid expression');
    }
    return value;
  }

  static String evaluateString(String expression) =>
      _evaluateExact(expression).format();

  _Rational _additive() {
    var value = _multiplicative();
    while (_take('+') || _take('-')) {
      final operator = source[_index - 1];
      final right = _multiplicative(value, operator);
      value = operator == '+' ? value + right : value - right;
    }
    return value;
  }

  _Rational _multiplicative([_Rational? leftOperand, String? leadingOperator]) {
    var value = _unary(leftOperand ?? _Rational.zero(), leadingOperator);
    while (_take('*') || _take('/')) {
      final operator = source[_index - 1];
      final right = _unary(value, operator);
      if (operator == '*') {
        value = value * right;
      } else {
        value = value / right;
      }
    }
    return value;
  }

  _Rational _unary(_Rational left, [String? operator]) {
    if (_take('+')) return _unary(left, operator);
    if (_take('-')) return -_unary(left, operator);
    return _primary(left, operator);
  }

  _Rational _primary(_Rational left, [String? operator]) {
    _Rational value;
    if (_take('(')) {
      value = _additive();
      if (!_take(')')) {
        throw const FormatException('Missing closing parenthesis');
      }
    } else {
      final start = _index;
      var hasDigit = false;
      while (_index < source.length &&
          ((source.codeUnitAt(_index) >= 48 &&
                  source.codeUnitAt(_index) <= 57) ||
              source[_index] == '.')) {
        if (source[_index] != '.') hasDigit = true;
        _index++;
      }
      if (!hasDigit) throw const FormatException('Expected a number');
      value = _Rational.fromDecimal(source.substring(start, _index));
    }
    if (_take('%')) {
      if (operator == '+' || operator == '-') {
        value = left * value / _Rational.fromDecimal('100');
      } else {
        value = value / _Rational.fromDecimal('100');
      }
    }
    return value;
  }

  bool _take(String character) {
    if (_index < source.length && source[_index] == character) {
      _index++;
      return true;
    }
    return false;
  }
}

class AgeResult {
  const AgeResult({
    required this.years,
    required this.months,
    required this.days,
    required this.daysUntilBirthday,
  });

  final int years;
  final int months;
  final int days;
  final int daysUntilBirthday;
}

AgeResult calculateAge(DateTime birthDate, DateTime today) {
  final birth = DateTime(birthDate.year, birthDate.month, birthDate.day);
  final current = DateTime(today.year, today.month, today.day);
  if (birth.isAfter(current)) throw ArgumentError.value(birthDate, 'birthDate');

  var years = current.year - birth.year;
  var months = current.month - birth.month;
  var days = current.day - birth.day;
  if (days < 0) {
    months--;
    final previousMonth = DateTime(current.year, current.month, 0);
    days += previousMonth.day;
  }
  if (months < 0) {
    years--;
    months += 12;
  }

  var nextBirthday = DateTime(current.year, birth.month, birth.day);
  if (!nextBirthday.isAfter(current)) {
    nextBirthday = DateTime(current.year + 1, birth.month, birth.day);
  }
  return AgeResult(
    years: years,
    months: months,
    days: days,
    daysUntilBirthday: nextBirthday.difference(current).inDays,
  );
}

double convertUnit({
  required String category,
  required String from,
  required String to,
  required double value,
}) {
  if (category == 'Temperature') {
    final celsius = switch (from) {
      'Celsius' => value,
      'Fahrenheit' => (value - 32) * 5 / 9,
      'Kelvin' => value - 273.15,
      _ => throw ArgumentError.value(from, 'from'),
    };
    return switch (to) {
      'Celsius' => celsius,
      'Fahrenheit' => celsius * 9 / 5 + 32,
      'Kelvin' => celsius + 273.15,
      _ => throw ArgumentError.value(to, 'to'),
    };
  }

  final factors = switch (category) {
    'Length' => const {
      'Millimeter': 0.001,
      'Centimeter': 0.01,
      'Meter': 1.0,
      'Kilometer': 1000.0,
      'Inch': 0.0254,
      'Foot': 0.3048,
      'Mile': 1609.344,
    },
    'Weight' => const {
      'Milligram': 0.000001,
      'Gram': 0.001,
      'Kilogram': 1.0,
      'Pound': 0.45359237,
      'Ounce': 0.028349523125,
    },
    'Area' => const {
      'Square meter': 1.0,
      'Square kilometer': 1000000.0,
      'Square foot': 0.09290304,
      'Acre': 4046.8564224,
      'Hectare': 10000.0,
    },
    'Volume' => const {
      'Milliliter': 0.001,
      'Liter': 1.0,
      'Cubic meter': 1000.0,
      'US gallon': 3.785411784,
      'Cup': 0.2365882365,
    },
    _ => throw ArgumentError.value(category, 'category'),
  };
  final fromFactor = factors[from];
  final toFactor = factors[to];
  if (fromFactor == null || toFactor == null) {
    throw ArgumentError('Unit is not part of $category');
  }
  return value * fromFactor / toFactor;
}

double calculateBmi(double weightKg, double heightCm) {
  if (!weightKg.isFinite ||
      !heightCm.isFinite ||
      weightKg <= 0 ||
      heightCm <= 0) {
    throw ArgumentError('Weight and height must be positive finite values');
  }
  final heightMeters = heightCm / 100;
  return weightKg / math.pow(heightMeters, 2);
}

String bmiCategory(double bmi) {
  if (!bmi.isFinite || bmi <= 0) throw ArgumentError.value(bmi, 'bmi');
  if (bmi < 18.5) return 'Underweight';
  if (bmi < 25) return 'Normal weight';
  if (bmi < 30) return 'Overweight';
  return 'Obesity';
}

class TextStatistics {
  const TextStatistics({
    required this.words,
    required this.characters,
    required this.sentences,
    required this.paragraphs,
  });

  final int words;
  final int characters;
  final int sentences;
  final int paragraphs;
}

TextStatistics countText(String text) {
  final trimmed = text.trim();
  return TextStatistics(
    words: trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length,
    characters: text.length,
    sentences: RegExp(r'[.!?।]+').allMatches(text).length,
    paragraphs: trimmed.isEmpty
        ? 0
        : trimmed
              .split(RegExp(r'\n\s*\n'))
              .where((part) => part.trim().isNotEmpty)
              .length,
  );
}

String convertTextCase(String text, String style) {
  switch (style) {
    case 'UPPERCASE':
      return text.toUpperCase();
    case 'lowercase':
      return text.toLowerCase();
    case 'Title Case':
      return text
          .split(RegExp(r'(\s+)'))
          .map(
            (word) => word.isEmpty
                ? word
                : '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
          )
          .join();
    case 'Sentence case':
      final lower = text.toLowerCase();
      return lower.replaceAllMapped(
        RegExp(r'(^|[.!?]\s+)([a-z])'),
        (match) => '${match[1]}${match[2]!.toUpperCase()}',
      );
    default:
      throw ArgumentError.value(style, 'style');
  }
}
