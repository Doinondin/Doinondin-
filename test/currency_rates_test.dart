import 'package:doinondin/currency_rates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const currencies = ['USD', 'BDT', 'EUR'];
  final updatedAt = DateTime.utc(2026, 12, 30, 12);
  final response = {
    'result': 'success',
    'base_code': 'USD',
    'time_last_update_unix': updatedAt.millisecondsSinceEpoch ~/ 1000,
    'rates': {'USD': 1, 'BDT': 120.5, 'EUR': 0.9},
  };

  test('valid live rates are parsed and converted from a shared USD base', () {
    final snapshot = CurrencyRatesSnapshot.fromApiJson(response, currencies);
    expect(snapshot.updatedAt.isAtSameMomentAs(updatedAt), isTrue);
    expect(
      convertCurrency(
        amount: 10,
        from: 'USD',
        to: 'BDT',
        rates: snapshot.rates,
      ),
      1205,
    );
  });

  test('invalid or incomplete live rates are rejected', () {
    expect(
      () => CurrencyRatesSnapshot.fromApiJson({
        ...response,
        'rates': {'USD': 1, 'BDT': 0, 'EUR': 0.9},
      }, currencies),
      throwsFormatException,
    );
    expect(
      () => CurrencyRatesSnapshot.fromApiJson({
        ...response,
        'result': 'error',
      }, currencies),
      throwsFormatException,
    );
    expect(
      () => CurrencyRatesSnapshot.fromApiJson({
        ...response,
        'rates': {'USD': 1, 'BDT': 120.5},
      }, currencies),
      throwsFormatException,
    );
    expect(
      () => CurrencyRatesSnapshot.fromApiJson({
        ...response,
        'time_last_update_unix': 9000000000000,
      }, currencies),
      throwsFormatException,
    );
  });

  test(
    'cached rates retain their timestamp and conversion remains available',
    () {
      final snapshot = CurrencyRatesSnapshot.fromApiJson(response, currencies);
      final restored = CurrencyRatesSnapshot.fromCacheJson(
        snapshot.toCacheJson(),
        currencies,
      );
      expect(restored.updatedAt.isAtSameMomentAs(updatedAt), isTrue);
      expect(
        convertCurrency(
          amount: 2,
          from: 'EUR',
          to: 'BDT',
          rates: restored.rates,
        ),
        closeTo(267.7777778, 0.000001),
      );
    },
  );

  test('manual rates convert valid values and reject invalid rates', () {
    expect(convertCurrencyAtManualRate(amount: 12, rate: 2.5), 30);
    expect(convertCurrencyAtManualRate(amount: 12, rate: 0), isNull);
    expect(
      convertCurrencyAtManualRate(amount: double.infinity, rate: 2),
      isNull,
    );
  });
}
