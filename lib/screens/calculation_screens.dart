import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../calculations.dart';
import '../currency_rates.dart';

String tr(String english, String bengali, bool isBengali) =>
    isBengali ? bengali : english;

InputDecoration fieldDecoration(String label, {String? hint, Widget? suffix}) =>
    InputDecoration(labelText: label, hintText: hint, suffixIcon: suffix);

void showToolMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<void> copyToClipboard(
  BuildContext context,
  String value,
  bool bengali,
) async {
  await Clipboard.setData(ClipboardData(text: value));
  if (context.mounted) {
    showToolMessage(
      context,
      tr('Copied to clipboard', 'ক্লিপবোর্ডে কপি হয়েছে', bengali),
    );
  }
}

class BasicCalculatorScreen extends StatefulWidget {
  const BasicCalculatorScreen({required this.bengali, super.key});

  final bool bengali;

  @override
  State<BasicCalculatorScreen> createState() => _BasicCalculatorScreenState();
}

class _BasicCalculatorScreenState extends State<BasicCalculatorScreen> {
  String _expression = '';
  String? _result;
  String? _error;

  void _input(String value) {
    setState(() {
      _expression += value;
      _error = null;
    });
  }

  void _evaluate() {
    try {
      final result = CalculatorExpression.evaluateString(_expression);
      setState(() {
        _result = result;
        _expression = result;
        _error = null;
      });
    } on FormatException catch (error) {
      setState(() {
        _result = null;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const keys = [
      ['AC', '+/-', '%', '/'],
      ['7', '8', '9', '*'],
      ['4', '5', '6', '*'],
      ['1', '2', '3', '-'],
      ['(', '0', '.', '+'],
      ['DEL', ')', '', '='],
    ];
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Card(
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 150),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SelectableText(
                    _expression.isEmpty ? '0' : _expression,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    )
                  else
                    Text(
                      _result == null ? '' : '= $_result',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (final row in keys) ...[
            Expanded(
              child: Row(
                children: [
                  for (final key in row)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: _CalculatorKey(
                          label: key,
                          highlighted: key == 'C' || key == 'DEL',
                          onPressed: () {
                            if (key == 'AC' || key == 'C') {
                              setState(() {
                                _expression = '';
                                _result = null;
                                _error = null;
                              });
                            } else if (key == 'DEL') {
                              if (_expression.isNotEmpty) {
                                setState(
                                  () => _expression = _expression.substring(
                                    0,
                                    _expression.length - 1,
                                  ),
                                );
                              }
                            } else if (key == '+/-') {
                              setState(() {
                                if (_expression.startsWith('-')) {
                                  _expression = _expression.substring(1);
                                } else if (_expression.isNotEmpty) {
                                  _expression = '-$_expression';
                                }
                                _error = null;
                              });
                            } else if (key == '=') {
                              _evaluate();
                            } else {
                              if (key.isNotEmpty) _input(key);
                            }
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          SizedBox(
            width: double.infinity,
            height: 58,
            child: FilledButton.icon(
              onPressed: _expression.isEmpty ? null : _evaluate,
              icon: const Icon(Icons.functions_rounded),
              label: Text(tr('Calculate', 'হিসাব করুন', widget.bengali)),
            ),
          ),
        ],
      ),
    );
  }
}

class _CalculatorKey extends StatelessWidget {
  const _CalculatorKey({
    required this.label,
    required this.onPressed,
    required this.highlighted,
  });

  final String label;
  final VoidCallback onPressed;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonal(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        padding: EdgeInsets.zero,
        backgroundColor: highlighted
            ? Theme.of(context).colorScheme.secondaryContainer
            : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Text(label, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}

class PercentageCalculatorScreen extends StatefulWidget {
  const PercentageCalculatorScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<PercentageCalculatorScreen> createState() =>
      _PercentageCalculatorScreenState();
}

class _PercentageCalculatorScreenState
    extends State<PercentageCalculatorScreen> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  int _mode = 0;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  double? get _result {
    final a = double.tryParse(_first.text);
    final b = double.tryParse(_second.text);
    if (a == null || b == null) return null;
    return switch (_mode) {
      0 => a * b / 100,
      1 => a == 0 ? null : (b - a) / a.abs() * 100,
      _ => a == 0 && b == 0 ? null : (b - a) / ((a.abs() + b.abs()) / 2) * 100,
    };
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final label = switch (_mode) {
      0 => tr('What is X% of Y?', 'Y এর X% কত?', widget.bengali),
      1 => tr(
        'Percentage increase / decrease',
        'শতকরা বৃদ্ধি / হ্রাস',
        widget.bengali,
      ),
      _ => tr('Percentage difference', 'শতকরা পার্থক্য', widget.bengali),
    };
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        DropdownButtonFormField<int>(
          initialValue: _mode,
          decoration: fieldDecoration(
            tr('Calculation', 'হিসাবের ধরন', widget.bengali),
          ),
          items: [
            DropdownMenuItem(
              value: 0,
              child: Text(
                tr('Percent of a number', 'সংখ্যার শতকরা', widget.bengali),
              ),
            ),
            DropdownMenuItem(
              value: 1,
              child: Text(
                tr('Increase / decrease', 'বৃদ্ধি / হ্রাস', widget.bengali),
              ),
            ),
            DropdownMenuItem(
              value: 2,
              child: Text(
                tr('Percent difference', 'শতকরা পার্থক্য', widget.bengali),
              ),
            ),
          ],
          onChanged: (value) => setState(() => _mode = value ?? 0),
        ),
        const SizedBox(height: 18),
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        if (_mode == 0) ...[
          _numberField(
            _first,
            tr('Percentage (%)', 'শতকরা (%)', widget.bengali),
          ),
          const SizedBox(height: 12),
          _numberField(_second, tr('Number', 'সংখ্যা', widget.bengali)),
        ] else ...[
          _numberField(
            _first,
            tr('Original value', 'প্রাথমিক মান', widget.bengali),
          ),
          const SizedBox(height: 12),
          _numberField(_second, tr('New value', 'নতুন মান', widget.bengali)),
        ],
        const SizedBox(height: 20),
        _ResultCard(
          title: tr('Result', 'ফলাফল', widget.bengali),
          value: result == null || !result.isFinite
              ? tr('Enter valid values', 'সঠিক মান লিখুন', widget.bengali)
              : '${NumberFormat('#,##0.####').format(result)}${_mode == 0 ? '' : '%'}',
        ),
      ],
    );
  }

  Widget _numberField(TextEditingController controller, String label) =>
      TextField(
        controller: controller,
        onChanged: (_) => setState(() {}),
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        decoration: fieldDecoration(label),
      );
}

class AgeCalculatorScreen extends StatefulWidget {
  const AgeCalculatorScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<AgeCalculatorScreen> createState() => _AgeCalculatorScreenState();
}

class _AgeCalculatorScreenState extends State<AgeCalculatorScreen> {
  DateTime? _birthDate;

  @override
  Widget build(BuildContext context) {
    final age = _birthDate == null
        ? null
        : calculateAge(_birthDate!, DateTime.now());
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        FilledButton.tonalIcon(
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate:
                  _birthDate ??
                  DateTime.now().subtract(const Duration(days: 365 * 25)),
              firstDate: DateTime(1900),
              lastDate: DateTime.now(),
              helpText: tr(
                'Select date of birth',
                'জন্মতারিখ নির্বাচন করুন',
                widget.bengali,
              ),
            );
            if (picked != null) setState(() => _birthDate = picked);
          },
          icon: const Icon(Icons.calendar_today_rounded),
          label: Text(
            _birthDate == null
                ? tr(
                    'Choose date of birth',
                    'জন্মতারিখ নির্বাচন করুন',
                    widget.bengali,
                  )
                : MaterialLocalizations.of(context)
                      .formatMediumDate(_birthDate!),
          ),
        ),
        const SizedBox(height: 18),
        if (age == null)
          _ResultCard(
            title: tr('Your age', 'আপনার বয়স', widget.bengali),
            value: tr(
              'Select your date of birth',
              'আপনার জন্মতারিখ নির্বাচন করুন',
              widget.bengali,
            ),
          )
        else ...[
          _ResultCard(
            title: tr('Your exact age', 'আপনার সঠিক বয়স', widget.bengali),
            value: tr(
              '${age.years} years, ${age.months} months, ${age.days} days',
              '${age.years} বছর, ${age.months} মাস, ${age.days} দিন',
              widget.bengali,
            ),
          ),
          const SizedBox(height: 12),
          _ResultCard(
            title: tr('Next birthday', 'পরবর্তী জন্মদিন', widget.bengali),
            value: tr(
              '${age.daysUntilBirthday} days from today',
              'আজ থেকে ${age.daysUntilBirthday} দিন পরে',
              widget.bengali,
            ),
          ),
        ],
      ],
    );
  }
}

class UnitConverterScreen extends StatefulWidget {
  const UnitConverterScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<UnitConverterScreen> createState() => _UnitConverterScreenState();
}

class _UnitConverterScreenState extends State<UnitConverterScreen> {
  static const _units = <String, List<String>>{
    'Length': [
      'Millimeter',
      'Centimeter',
      'Meter',
      'Kilometer',
      'Inch',
      'Foot',
      'Mile',
    ],
    'Weight': ['Milligram', 'Gram', 'Kilogram', 'Pound', 'Ounce'],
    'Temperature': ['Celsius', 'Fahrenheit', 'Kelvin'],
    'Area': [
      'Square meter',
      'Square kilometer',
      'Square foot',
      'Acre',
      'Hectare',
    ],
    'Volume': ['Milliliter', 'Liter', 'Cubic meter', 'US gallon', 'Cup'],
  };
  final _value = TextEditingController(text: '1');
  String _category = 'Length';
  String _from = 'Meter';
  String _to = 'Foot';

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = double.tryParse(_value.text);
    final units = _units[_category]!;
    final converted = result == null
        ? null
        : convertUnit(category: _category, from: _from, to: _to, value: result);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        DropdownButtonFormField<String>(
          initialValue: _category,
          decoration: fieldDecoration(tr('Category', 'ধরন', widget.bengali)),
          items: _units.keys
              .map(
                (item) => DropdownMenuItem(
                  value: item,
                  child: Text(_localizedUnit(item)),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value == null) return;
            setState(() {
              _category = value;
              _from = _units[value]!.first;
              _to = _units[value]!.last;
            });
          },
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _value,
          onChanged: (_) => setState(() {}),
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          decoration: fieldDecoration(tr('Value', 'মান', widget.bengali)),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _unitDropdown(
                _from,
                units,
                (value) => setState(() => _from = value!),
              ),
            ),
            IconButton(
              tooltip: tr('Swap units', 'একক অদলবদল', widget.bengali),
              onPressed: () => setState(() {
                final previous = _from;
                _from = _to;
                _to = previous;
              }),
              icon: const Icon(Icons.swap_horiz_rounded),
            ),
            Expanded(
              child: _unitDropdown(
                _to,
                units,
                (value) => setState(() => _to = value!),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _ResultCard(
          title: tr('Converted value', 'রূপান্তরিত মান', widget.bengali),
          value: converted == null
              ? tr('Enter a valid number', 'সঠিক সংখ্যা লিখুন', widget.bengali)
              : '${NumberFormat('#,##0.########').format(converted)} ${_localizedUnit(_to)}',
        ),
      ],
    );
  }

  Widget _unitDropdown(
    String value,
    List<String> units,
    ValueChanged<String?> changed,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: fieldDecoration(''),
    items: units
        .map(
          (unit) => DropdownMenuItem(
            value: unit,
            child: Text(_localizedUnit(unit), overflow: TextOverflow.ellipsis),
          ),
        )
        .toList(),
    onChanged: changed,
  );

  String _localizedUnit(String value) {
    if (!widget.bengali) return value;
    const localized = {
      'Length': 'দৈর্ঘ্য',
      'Weight': 'ওজন',
      'Temperature': 'তাপমাত্রা',
      'Area': 'ক্ষেত্রফল',
      'Volume': 'আয়তন',
      'Meter': 'মিটার',
      'Kilometer': 'কিলোমিটার',
      'Centimeter': 'সেন্টিমিটার',
      'Millimeter': 'মিলিমিটার',
      'Foot': 'ফুট',
      'Inch': 'ইঞ্চি',
      'Mile': 'মাইল',
      'Gram': 'গ্রাম',
      'Kilogram': 'কিলোগ্রাম',
      'Pound': 'পাউন্ড',
      'Ounce': 'আউন্স',
      'Milligram': 'মিলিগ্রাম',
      'Celsius': 'সেলসিয়াস',
      'Fahrenheit': 'ফারেনহাইট',
      'Kelvin': 'কেলভিন',
      'Square meter': 'বর্গমিটার',
      'Square kilometer': 'বর্গকিলোমিটার',
      'Square foot': 'বর্গফুট',
      'Acre': 'একর',
      'Hectare': 'হেক্টর',
      'Milliliter': 'মিলিলিটার',
      'Liter': 'লিটার',
      'Cubic meter': 'ঘনমিটার',
      'US gallon': 'গ্যালন',
      'Cup': 'কাপ',
    };
    return localized[value] ?? value;
  }
}

class CurrencyConverterScreen extends StatefulWidget {
  const CurrencyConverterScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<CurrencyConverterScreen> createState() =>
      _CurrencyConverterScreenState();
}

class _CurrencyConverterScreenState extends State<CurrencyConverterScreen>
    with WidgetsBindingObserver {
  static const _currencies = [
    'USD',
    'EUR',
    'GBP',
    'BDT',
    'INR',
    'JPY',
    'CAD',
    'AUD',
  ];
  static const _cacheKey = 'currency_rates_snapshot';
  final _amount = TextEditingController(text: '1');
  final _manualRate = TextEditingController();
  final _connectivity = Connectivity();
  Timer? _refreshTimer;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  String _from = 'USD';
  String _to = 'BDT';
  CurrencyRatesSnapshot? _snapshot;
  DateTime? _lastFetchedAt;
  String _rateSource = 'none';
  String? _status;
  bool _isUpdating = false;
  bool _manualMode = false;

  bool get _needsAutomaticRefresh {
    final snapshot = _snapshot;
    final lastFetchedAt = _lastFetchedAt;
    return snapshot == null ||
        _rateSource != 'live' ||
        lastFetchedAt == null ||
        DateTime.now().difference(lastFetchedAt) > const Duration(hours: 6);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadCachedRates());
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      (results) {
        if (results.contains(ConnectivityResult.none)) {
          if (mounted && _snapshot != null) {
            setState(() {
              _rateSource = 'cached';
              _status = null;
            });
          }
        } else {
          unawaited(_updateRates());
        }
      },
      onError: (Object error) {
        if (mounted) {
          setState(
            () => _status =
                '${tr('Could not monitor network status.', 'নেটওয়ার্ক অবস্থা পর্যবেক্ষণ করা যায়নি।', widget.bengali)} $error',
          );
        }
      },
    );
    _refreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_needsAutomaticRefresh) unawaited(_updateRates());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _connectivitySubscription?.cancel();
    _amount.dispose();
    _manualRate.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _needsAutomaticRefresh) {
      unawaited(_updateRates());
    }
  }

  double? get _result {
    final amount = double.tryParse(_amount.text);
    if (amount == null || !amount.isFinite) return null;
    if (_manualMode) {
      final rate = double.tryParse(_manualRate.text);
      if (rate == null) return null;
      return convertCurrencyAtManualRate(amount: amount, rate: rate);
    }
    final snapshot = _snapshot;
    if (snapshot == null) return null;
    return convertCurrency(
      amount: amount,
      from: _from,
      to: _to,
      rates: snapshot.rates,
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          controller: _amount,
          onChanged: (_) => setState(() {}),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: fieldDecoration(tr('Amount', 'পরিমাণ', widget.bengali)),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _currencyDropdown(_from, (value) => _changeFrom(value)),
            ),
            IconButton(
              tooltip: tr('Swap currencies', 'মুদ্রা অদলবদল', widget.bengali),
              onPressed: () => setState(() {
                final old = _from;
                _from = _to;
                _to = old;
                if (_manualMode) _manualRate.clear();
              }),
              icon: const Icon(Icons.swap_horiz_rounded),
            ),
            Expanded(
              child: _currencyDropdown(_to, (value) => _changeTo(value)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            tr('Enter a manual rate', 'নিজে বিনিময় হার লিখুন', widget.bengali),
          ),
          subtitle: Text(
            tr(
              'Useful when offline or using a quoted rate',
              'অফলাইনে বা নির্দিষ্ট হার ব্যবহারে কাজে লাগে',
              widget.bengali,
            ),
          ),
          value: _manualMode,
          onChanged: (value) => setState(() {
            _manualMode = value;
            final snapshot = _snapshot;
            if (value && _manualRate.text.isEmpty && snapshot != null) {
              final from = snapshot.rates[_from];
              final to = snapshot.rates[_to];
              if (from != null && to != null) {
                _manualRate.text = (to / from).toStringAsPrecision(8);
              }
            }
          }),
        ),
        if (_manualMode) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _manualRate,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: fieldDecoration('1 $_from = ? $_to'),
          ),
          if (_manualRate.text.isNotEmpty &&
              (double.tryParse(_manualRate.text) == null ||
                  !double.parse(_manualRate.text).isFinite ||
                  double.parse(_manualRate.text) <= 0))
            Text(
              tr(
                'Enter a positive, finite rate.',
                'ধনাত্মক এবং সঠিক বিনিময় হার লিখুন।',
                widget.bengali,
              ),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
        const SizedBox(height: 18),
        _ResultCard(
          title: tr('Converted amount', 'রূপান্তরিত পরিমাণ', widget.bengali),
          value: result == null
              ? tr(
                  'Enter valid amount and rate',
                  'সঠিক পরিমাণ ও হার লিখুন',
                  widget.bengali,
                )
              : '${NumberFormat('#,##0.00####').format(result)} $_to',
        ),
        const SizedBox(height: 14),
        _buildRateStatus(),
        if (_status != null) ...[
          const SizedBox(height: 8),
          Text(
            _status!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _isUpdating ? null : _updateRates,
          icon: _isUpdating
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.sync_rounded),
          label: Text(
            tr('Update rates online', 'অনলাইনে হার আপডেট', widget.bengali),
          ),
        ),
      ],
    );
  }

  Widget _currencyDropdown(String value, ValueChanged<String?> onChanged) =>
      DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: fieldDecoration(tr('Currency', 'মুদ্রা', widget.bengali)),
        items: _currencies
            .map((code) => DropdownMenuItem(value: code, child: Text(code)))
            .toList(),
        onChanged: onChanged,
      );

  void _changeFrom(String? value) {
    if (value == null || value == _from) return;
    setState(() {
      _from = value;
      if (_manualMode) _manualRate.clear();
    });
  }

  void _changeTo(String? value) {
    if (value == null || value == _to) return;
    setState(() {
      _to = value;
      if (_manualMode) _manualRate.clear();
    });
  }

  Widget _buildRateStatus() {
    final snapshot = _snapshot;
    final message = switch (_rateSource) {
      'live' => tr('Live rates', 'সরাসরি হালনাগাদ হার', widget.bengali),
      'cached' => tr(
        'Offline — using last updated rates',
        'অফলাইন — সর্বশেষ হালনাগাদ হার ব্যবহার করা হচ্ছে',
        widget.bengali,
      ),
      _ => tr(
        'No rates available yet. Connect to the internet to download rates.',
        'এখনও কোনো হার নেই। হার ডাউনলোড করতে ইন্টারনেটে সংযোগ দিন।',
        widget.bengali,
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _manualMode
              ? '${tr('Manual rate override', 'নিজে দেওয়া হার', widget.bengali)} · $message'
              : message,
        ),
        if (snapshot != null) ...[
          const SizedBox(height: 4),
          Text(
            '${tr('Last updated', 'সর্বশেষ হালনাগাদ', widget.bengali)}: '
            '${DateFormat.yMd().add_jm().format(snapshot.updatedAt)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }

  Future<void> _loadCachedRates() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final json = preferences.getString(_cacheKey);
      if (json != null) {
        try {
          final cacheData = jsonDecode(json);
          final snapshot = CurrencyRatesSnapshot.fromCacheJson(
            cacheData,
            _currencies,
          );
          if (mounted) {
            setState(() {
              _snapshot = snapshot;
              final fetchedAt = cacheData is Map<String, dynamic>
                  ? cacheData['fetchedAt']
                  : null;
              _lastFetchedAt = fetchedAt is String
                  ? DateTime.tryParse(fetchedAt) ?? snapshot.updatedAt
                  : snapshot.updatedAt;
              _rateSource = 'cached';
            });
          }
        } on FormatException {
          await preferences.remove(_cacheKey);
          if (mounted) {
            setState(() {
              _rateSource = 'none';
              _status = tr(
                'The saved rates were invalid and have been discarded.',
                'সংরক্ষিত হার সঠিক ছিল না, তাই মুছে ফেলা হয়েছে।',
                widget.bengali,
              );
            });
          }
        }
      }
      await _updateRates();
    } catch (error) {
      if (mounted) {
        setState(
          () => _status =
              '${tr('Could not load saved rates.', 'সংরক্ষিত হার লোড করা যায়নি।', widget.bengali)} $error',
        );
      }
    }
  }

  Future<void> _updateRates() async {
    if (_isUpdating) return;
    setState(() {
      _isUpdating = true;
      _status = null;
    });
    try {
      final snapshot = await fetchCurrencyRates(_currencies);
      if (!mounted) return;
      final fetchedAt = DateTime.now();
      setState(() {
        _snapshot = snapshot;
        _lastFetchedAt = fetchedAt;
        _rateSource = 'live';
      });
      try {
        final preferences = await SharedPreferences.getInstance();
        final saved = await preferences.setString(
          _cacheKey,
          jsonEncode({
            ...snapshot.toCacheJson(),
            'fetchedAt': fetchedAt.toIso8601String(),
          }),
        );
        if (!saved) throw StateError('Could not save the exchange-rate cache');
      } catch (error) {
        if (mounted) {
          setState(
            () => _status =
                '${tr('Rates are live, but could not be cached for offline use.', 'হার সরাসরি হালনাগাদ, তবে অফলাইনের জন্য সংরক্ষণ করা যায়নি।', widget.bengali)} $error',
          );
        }
      }
    } on SocketException {
      if (!mounted) return;
      setState(() {
        if (_snapshot != null) _rateSource = 'cached';
        _status = null;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        if (_snapshot != null) _rateSource = 'cached';
        _status = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        if (_snapshot != null) _rateSource = 'cached';
        _status =
            '${tr('Could not update rates; saved rates remain available.', 'হার হালনাগাদ করা যায়নি; সংরক্ষিত হার ব্যবহার করা হচ্ছে।', widget.bengali)} $error';
      });
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }
}

class WordCounterScreen extends StatefulWidget {
  const WordCounterScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<WordCounterScreen> createState() => _WordCounterScreenState();
}

class _WordCounterScreenState extends State<WordCounterScreen> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stats = countText(_text.text);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          controller: _text,
          onChanged: (_) => setState(() {}),
          minLines: 8,
          maxLines: 14,
          decoration: fieldDecoration(
            tr(
              'Write or paste text',
              'লিখুন বা লেখা পেস্ট করুন',
              widget.bengali,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: _text.text.isEmpty
                  ? null
                  : () => copyToClipboard(context, _text.text, widget.bengali),
              icon: const Icon(Icons.copy_rounded),
              label: Text(tr('Copy', 'কপি', widget.bengali)),
            ),
            TextButton.icon(
              onPressed: _text.text.isEmpty
                  ? null
                  : () {
                      _text.clear();
                      setState(() {});
                    },
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text(tr('Clear', 'মুছুন', widget.bengali)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _StatGrid(
          stats: [
            (tr('Words', 'শব্দ', widget.bengali), stats.words),
            (tr('Characters', 'অক্ষর', widget.bengali), stats.characters),
            (tr('Sentences', 'বাক্য', widget.bengali), stats.sentences),
            (tr('Paragraphs', 'অনুচ্ছেদ', widget.bengali), stats.paragraphs),
          ],
        ),
      ],
    );
  }
}

class TextCaseScreen extends StatefulWidget {
  const TextCaseScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<TextCaseScreen> createState() => _TextCaseScreenState();
}

class _TextCaseScreenState extends State<TextCaseScreen> {
  final _text = TextEditingController();
  String? _style;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final output = _style == null ? '' : convertTextCase(_text.text, _style!);
    const styles = ['UPPERCASE', 'lowercase', 'Title Case', 'Sentence case'];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          controller: _text,
          onChanged: (_) => setState(() {}),
          minLines: 5,
          maxLines: 9,
          decoration: fieldDecoration(
            tr('Text to convert', 'রূপান্তরের লেখা', widget.bengali),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final style in styles)
              ChoiceChip(
                label: Text(style),
                selected: style == _style,
                onSelected: (_) => setState(() => _style = style),
              ),
          ],
        ),
        const SizedBox(height: 18),
        _ResultCard(
          title: tr('Converted text', 'রূপান্তরিত লেখা', widget.bengali),
          value: output.isEmpty
              ? tr('Choose a style', 'একটি ধরন নির্বাচন করুন', widget.bengali)
              : output,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: output.isEmpty
              ? null
              : () => copyToClipboard(context, output, widget.bengali),
          icon: const Icon(Icons.copy_rounded),
          label: Text(tr('Copy result', 'ফলাফল কপি করুন', widget.bengali)),
        ),
      ],
    );
  }
}

class BmiCalculatorScreen extends StatefulWidget {
  const BmiCalculatorScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<BmiCalculatorScreen> createState() => _BmiCalculatorScreenState();
}

class _BmiCalculatorScreenState extends State<BmiCalculatorScreen> {
  final _weight = TextEditingController();
  final _height = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _weight.dispose();
    _height.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final weight = double.tryParse(_weight.text);
    final height = double.tryParse(_height.text);
    final bmi = weight == null || height == null
        ? null
        : _tryBmi(weight, height);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          controller: _weight,
          onChanged: (_) => setState(() => _error = null),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: fieldDecoration(
            tr('Weight (kg)', 'ওজন (কেজি)', widget.bengali),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _height,
          onChanged: (_) => setState(() => _error = null),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: fieldDecoration(
            tr('Height (cm)', 'উচ্চতা (সেমি)', widget.bengali),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () {
            if (weight == null ||
                height == null ||
                weight <= 0 ||
                height <= 0) {
              setState(
                () => _error = tr(
                  'Enter positive weight and height.',
                  'ধনাত্মক ওজন ও উচ্চতা লিখুন।',
                  widget.bengali,
                ),
              );
              return;
            }
            setState(() => _error = null);
          },
          child: Text(tr('Calculate BMI', 'BMI হিসাব করুন', widget.bengali)),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 16),
        _ResultCard(
          title: tr('Body mass index', 'বডি মাস ইনডেক্স', widget.bengali),
          value: bmi == null
              ? tr(
                  'Enter height and weight',
                  'উচ্চতা ও ওজন লিখুন',
                  widget.bengali,
                )
              : '${bmi.toStringAsFixed(1)}  •  ${_localizedBmi(bmi, widget.bengali)}',
        ),
        const SizedBox(height: 12),
        Text(
          tr(
            'BMI is a screening measure and is not a medical diagnosis.',
            'BMI একটি প্রাথমিক পরিমাপ, এটি চিকিৎসাগত রোগনির্ণয় নয়।',
            widget.bengali,
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  double? _tryBmi(double weight, double height) {
    try {
      return calculateBmi(weight, height);
    } on ArgumentError {
      return null;
    }
  }

  String _localizedBmi(double value, bool bengali) =>
      switch (bmiCategory(value)) {
        'Underweight' => tr('Underweight', 'কম ওজন', bengali),
        'Normal weight' => tr('Normal weight', 'স্বাভাবিক ওজন', bengali),
        'Overweight' => tr('Overweight', 'অতিরিক্ত ওজন', bengali),
        _ => tr('Obesity', 'স্থূলতা', bengali),
      };
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 9),
            SelectableText(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.stats});
  final List<(String, int)> stats;

  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: 2,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    childAspectRatio: 2.2,
    children: [
      for (final stat in stats)
        Card(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${stat.$2}',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(stat.$1, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
    ],
  );
}
