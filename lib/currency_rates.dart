import 'dart:convert';
import 'dart:io';

class CurrencyRatesSnapshot {
  CurrencyRatesSnapshot({
    required Map<String, double> rates,
    required this.updatedAt,
  }) : rates = Map.unmodifiable(rates);

  final Map<String, double> rates;
  final DateTime updatedAt;

  factory CurrencyRatesSnapshot.fromApiJson(
    Object? json,
    Iterable<String> supportedCurrencies,
  ) {
    if (json is! Map<String, dynamic> ||
        json['result'] != 'success' ||
        json['base_code'] != 'USD' ||
        json['rates'] is! Map ||
        json['time_last_update_unix'] is! num) {
      throw const FormatException('Invalid exchange-rate response');
    }
    final timestamp = (json['time_last_update_unix'] as num).toInt();
    if (timestamp <= 0) {
      throw const FormatException('Invalid exchange-rate timestamp');
    }
    final DateTime updatedAt;
    try {
      updatedAt = DateTime.fromMillisecondsSinceEpoch(
        timestamp * 1000,
        isUtc: true,
      ).toLocal();
    } on RangeError {
      throw const FormatException('Invalid exchange-rate timestamp');
    }
    return CurrencyRatesSnapshot(
      rates: _validateRates(json['rates'] as Map, supportedCurrencies),
      updatedAt: updatedAt,
    );
  }

  factory CurrencyRatesSnapshot.fromCacheJson(
    Object? json,
    Iterable<String> supportedCurrencies,
  ) {
    if (json is! Map<String, dynamic> ||
        json['rates'] is! Map ||
        json['updatedAt'] is! String) {
      throw const FormatException('Invalid cached exchange rates');
    }
    final updatedAt = DateTime.tryParse(json['updatedAt'] as String);
    if (updatedAt == null) {
      throw const FormatException('Invalid cached exchange-rate timestamp');
    }
    return CurrencyRatesSnapshot(
      rates: _validateRates(json['rates'] as Map, supportedCurrencies),
      updatedAt: updatedAt,
    );
  }

  Map<String, Object> toCacheJson() => {
    'rates': rates,
    'updatedAt': updatedAt.toIso8601String(),
  };

  static Map<String, double> _validateRates(
    Map<dynamic, dynamic> rawRates,
    Iterable<String> supportedCurrencies,
  ) {
    final rates = <String, double>{};
    for (final currency in supportedCurrencies) {
      final value = rawRates[currency];
      if (value is! num || !value.isFinite || value <= 0) {
        throw FormatException('Missing or invalid $currency exchange rate');
      }
      rates[currency] = value.toDouble();
    }
    if (rates['USD'] != 1) {
      throw const FormatException('USD base rate must equal 1');
    }
    return rates;
  }
}

double? convertCurrency({
  required double amount,
  required String from,
  required String to,
  required Map<String, double> rates,
}) {
  if (!amount.isFinite) return null;
  final fromRate = rates[from];
  final toRate = rates[to];
  if (fromRate == null ||
      toRate == null ||
      !fromRate.isFinite ||
      !toRate.isFinite ||
      fromRate <= 0 ||
      toRate <= 0) {
    return null;
  }
  final result = amount / fromRate * toRate;
  return result.isFinite ? result : null;
}

double? convertCurrencyAtManualRate({
  required double amount,
  required double rate,
}) {
  if (!amount.isFinite || !rate.isFinite || rate <= 0) return null;
  final result = amount * rate;
  return result.isFinite ? result : null;
}

Future<CurrencyRatesSnapshot> fetchCurrencyRates(
  Iterable<String> supportedCurrencies,
) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final request = await client
        .getUrl(Uri.https('open.er-api.com', '/v6/latest/USD'))
        .timeout(const Duration(seconds: 15));
    final response = await request.close().timeout(const Duration(seconds: 15));
    final body = await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'Exchange-rate service returned ${response.statusCode}',
      );
    }
    return CurrencyRatesSnapshot.fromApiJson(
      jsonDecode(body),
      supportedCurrencies,
    );
  } finally {
    client.close(force: true);
  }
}
