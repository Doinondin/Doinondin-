import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../notification_service.dart';
import 'calculation_screens.dart';

class DigitalClockScreen extends StatefulWidget {
  const DigitalClockScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<DigitalClockScreen> createState() => _DigitalClockScreenState();
}

class _DigitalClockScreenState extends State<DigitalClockScreen> {
  late DateTime _now;
  late final Timer _ticker;
  bool _use24Hour = true;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(_now),
      alwaysUse24HourFormat: _use24Hour,
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.schedule_rounded,
              size: 52,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 20),
            FittedBox(
              child: Text(
                time,
                style: Theme.of(context).textTheme.displayLarge
                    ?.copyWith(fontWeight: FontWeight.w300),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              localizations.formatFullDate(_now),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(tr('12-hour', '১২ ঘণ্টা', widget.bengali)),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(tr('24-hour', '২৪ ঘণ্টা', widget.bengali)),
                ),
              ],
              selected: {_use24Hour},
              onSelectionChanged: (value) =>
                  setState(() => _use24Hour = value.first),
            ),
          ],
        ),
      ),
    );
  }
}

class StopwatchScreen extends StatefulWidget {
  const StopwatchScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<StopwatchScreen> createState() => _StopwatchScreenState();
}

class _StopwatchScreenState extends State<StopwatchScreen> {
  final Stopwatch _stopwatch = Stopwatch();
  final List<Duration> _laps = [];
  Timer? _ticker;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _start() {
    _stopwatch.start();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 35), (_) {
      if (mounted) setState(() {});
    });
    setState(() {});
  }

  void _pause() {
    _stopwatch.stop();
    _ticker?.cancel();
    setState(() {});
  }

  void _reset() {
    _stopwatch
      ..stop()
      ..reset();
    _ticker?.cancel();
    setState(() => _laps.clear());
  }

  @override
  Widget build(BuildContext context) {
    final running = _stopwatch.isRunning;
    return Column(
      children: [
        Expanded(
          flex: 2,
          child: Center(
            child: Text(
              _formatDuration(_stopwatch.elapsed, centiseconds: true),
              style: Theme.of(context).textTheme.displayMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
                fontWeight: FontWeight.w300,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: running
                      ? () => setState(() => _laps.add(_stopwatch.elapsed))
                      : null,
                  child: Text(tr('Lap', 'ল্যাপ', widget.bengali)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: running ? _pause : _start,
                  child: Text(
                    running
                        ? tr('Pause', 'বিরতি', widget.bengali)
                        : _stopwatch.elapsed == Duration.zero
                        ? tr('Start', 'শুরু', widget.bengali)
                        : tr('Resume', 'চালু করুন', widget.bengali),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: _stopwatch.elapsed == Duration.zero
                      ? null
                      : _reset,
                  child: Text(tr('Reset', 'রিসেট', widget.bengali)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          flex: 3,
          child: _laps.isEmpty
              ? Center(
                  child: Text(
                    tr(
                      'Record laps while the stopwatch runs',
                      'স্টপওয়াচ চলার সময় ল্যাপ রেকর্ড করুন',
                      widget.bengali,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: _laps.length,
                  itemBuilder: (context, index) {
                    final lap = _laps.length - index;
                    final previous = index == _laps.length - 1
                        ? Duration.zero
                        : _laps[_laps.length - index - 2];
                    final value = _laps[_laps.length - index - 1];
                    return ListTile(
                      leading: CircleAvatar(child: Text('$lap')),
                      title: Text('${tr('Lap', 'ল্যাপ', widget.bengali)} $lap'),
                      trailing: Text(
                        _formatDuration(value - previous, centiseconds: true),
                      ),
                      subtitle: Text(
                        '${tr('Total', 'মোট', widget.bengali)} ${_formatDuration(value, centiseconds: true)}',
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class CountdownTimerScreen extends StatefulWidget {
  const CountdownTimerScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<CountdownTimerScreen> createState() => _CountdownTimerScreenState();
}

class _CountdownTimerScreenState extends State<CountdownTimerScreen> {
  final _hours = TextEditingController(text: '0');
  final _minutes = TextEditingController();
  final _seconds = TextEditingController();
  Timer? _ticker;
  DateTime? _deadline;
  Duration _remaining = Duration.zero;
  bool _running = false;

  @override
  void dispose() {
    _ticker?.cancel();
    _hours.dispose();
    _minutes.dispose();
    _seconds.dispose();
    super.dispose();
  }

  void _start() {
    final h = int.tryParse(_hours.text) ?? 0;
    final m = int.tryParse(_minutes.text) ?? 0;
    final s = int.tryParse(_seconds.text) ?? 0;
    final duration = Duration(hours: h, minutes: m, seconds: s);
    if (h < 0 ||
        m < 0 ||
        m > 59 ||
        s < 0 ||
        s > 59 ||
        duration == Duration.zero) {
      showToolMessage(
        context,
        tr(
          'Enter a duration greater than zero; minutes and seconds must be 0–59.',
          'শূন্যের বেশি সময় দিন; মিনিট ও সেকেন্ড ০–৫৯ হতে হবে।',
          widget.bengali,
        ),
      );
      return;
    }
    _begin(duration);
  }

  void _begin(Duration duration) {
    _deadline = DateTime.now().add(duration);
    setState(() {
      _remaining = duration;
      _running = true;
    });
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
    unawaited(
      NotificationService.schedule(
        key: 'countdown-timer',
        title: tr('Timer finished', 'টাইমার শেষ', widget.bengali),
        body: tr(
          'Your countdown has ended.',
          'আপনার কাউন্টডাউন শেষ হয়েছে।',
          widget.bengali,
        ),
        at: _deadline!,
      ).catchError((Object error) {
        if (mounted) {
          showToolMessage(
            context,
            '${tr('Timer is running, but notification could not be scheduled', 'টাইমার চলছে, তবে নোটিফিকেশন নির্ধারণ করা যায়নি', widget.bengali)}: $error',
          );
        }
      }),
    );
  }

  void _tick() {
    final deadline = _deadline;
    if (deadline == null) return;
    final remaining = deadline.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      _ticker?.cancel();
      unawaited(NotificationService.cancel('countdown-timer'));
      setState(() {
        _remaining = Duration.zero;
        _running = false;
        _deadline = null;
      });
      showToolMessage(
        context,
        tr('Countdown finished!', 'কাউন্টডাউন শেষ!', widget.bengali),
      );
      return;
    }
    setState(() => _remaining = remaining);
  }

  void _pause() {
    _ticker?.cancel();
    unawaited(NotificationService.cancel('countdown-timer'));
    setState(() {
      _running = false;
      _deadline = null;
    });
  }

  void _reset() {
    _ticker?.cancel();
    unawaited(NotificationService.cancel('countdown-timer'));
    setState(() {
      _running = false;
      _deadline = null;
      _remaining = Duration.zero;
      _hours.text = '0';
      _minutes.clear();
      _seconds.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final active = _running || _remaining > Duration.zero;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Text(
              _formatDuration(_remaining),
              style: Theme.of(context).textTheme.displayLarge
                  ?.copyWith(fontWeight: FontWeight.w300),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _durationInput(
                _hours,
                tr('Hours', 'ঘণ্টা', widget.bengali),
                locked: _running,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _durationInput(
                _minutes,
                tr('Minutes', 'মিনিট', widget.bengali),
                locked: _running,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _durationInput(
                _seconds,
                tr('Seconds', 'সেকেন্ড', widget.bengali),
                locked: _running,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: _running
                    ? _pause
                    : active
                    ? () => _begin(_remaining)
                    : _start,
                child: Text(
                  _running
                      ? tr('Pause', 'বিরতি', widget.bengali)
                      : active
                      ? tr('Resume', 'চালু করুন', widget.bengali)
                      : tr('Start', 'শুরু', widget.bengali),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: active ? _reset : null,
                child: Text(tr('Reset', 'রিসেট', widget.bengali)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _durationInput(
    TextEditingController controller,
    String label, {
    required bool locked,
  }) => TextField(
    controller: controller,
    enabled: !locked,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: fieldDecoration(label),
  );
}

String _formatDuration(Duration duration, {bool centiseconds = false}) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final seconds = duration.inSeconds.remainder(60);
  final prefix = hours > 0 ? '${hours.toString().padLeft(2, '0')}:' : '';
  final main =
      '$prefix${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  return centiseconds
      ? '$main.${(duration.inMilliseconds.remainder(1000) ~/ 10).toString().padLeft(2, '0')}'
      : main;
}
