import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:health/health.dart';
import 'package:intl/intl.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_database.dart';
import '../fitness_data.dart';

class FitnessTrackerScreen extends StatefulWidget {
  const FitnessTrackerScreen({required this.bengali, super.key});

  final bool bengali;

  @override
  State<FitnessTrackerScreen> createState() => _FitnessTrackerScreenState();
}

class _FitnessTrackerScreenState extends State<FitnessTrackerScreen>
    with WidgetsBindingObserver {
  static const _goalsKey = 'fitness_goals';
  DateTime _selectedDay = DateUtils.dateOnly(DateTime.now());
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  List<FitnessActivity> _activities = [];
  Map<String, Map<String, dynamic>> _sensorDays = {};
  Map<String, Map<String, dynamic>> _healthDays = {};
  Map<String, dynamic>? _workout;
  StreamSubscription<StepCount>? _sensorSubscription;
  Future<void> _sensorWrites = Future<void>.value();
  Timer? _workoutTimer;
  DateTime? _lastWorkoutSave;
  int _stepGoal = 8000;
  int _calorieGoal = 400;
  int _exerciseGoal = 30;
  int _standGoal = 8;
  bool _loading = true;
  bool _sensorEnabled = false;
  String? _error;
  String? _sensorError;
  String? _healthError;
  String _workoutName = 'Walking';
  bool _monthlyChart = false;

  bool get _bengali => widget.bengali;

  String _tr(String english, String bengali) => _bengali ? bengali : english;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sensorSubscription?.cancel();
    _workoutTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (_isWorkoutRunning) unawaited(_pauseWorkout());
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final records = await AppDatabase.instance.list('fitness_activity');
      final sensorRecords = await AppDatabase.instance.list('fitness_sensor');
      final healthRecords = await AppDatabase.instance.list('fitness_health');
      final workout = await AppDatabase.instance.get('fitness-workout-active');
      final preferences = await SharedPreferences.getInstance();
      final savedGoals = preferences.getString(_goalsKey);
      final sensorOptedIn =
          preferences.getBool('fitness_sensor_enabled') ?? false;
      if (!mounted) return;
      setState(() {
        _activities = records.map(FitnessActivity.fromRecord).toList();
        _sensorDays = {
          for (final record in sensorRecords)
            record.data['dateKey'] as String: Map<String, dynamic>.from(
              record.data,
            ),
        };
        _healthDays = {
          for (final record in healthRecords)
            record.data['dateKey'] as String: Map<String, dynamic>.from(
              record.data,
            ),
        };
        if (savedGoals != null) _loadGoals(savedGoals);
        _workout = workout?.data;
        _loading = false;
      });
      if (sensorOptedIn) unawaited(_resumeSensorIfPermitted());
      if (_workout?['running'] == true) {
        _workout!['running'] = false;
        _workout!.remove('resumedAt');
        await _saveWorkout();
      }
      _startWorkoutTicker();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  void _loadGoals(String json) {
    final decoded = Map<String, dynamic>.from(
      (jsonDecode(json) as Map).cast<String, dynamic>(),
    );
    _stepGoal = _validGoal(decoded['steps'], _stepGoal);
    _calorieGoal = _validGoal(decoded['calories'], _calorieGoal);
    _exerciseGoal = _validGoal(decoded['exercise'], _exerciseGoal);
    _standGoal = _validGoal(decoded['stand'], _standGoal);
  }

  int _validGoal(Object? value, int fallback) {
    if (value is! num || value <= 0 || !value.isFinite) return fallback;
    return value.toInt();
  }

  Future<void> _saveGoals() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _goalsKey,
      jsonEncode({
        'steps': _stepGoal,
        'calories': _calorieGoal,
        'exercise': _exerciseGoal,
        'stand': _standGoal,
      }),
    );
    if (!saved) throw StateError('Could not save fitness goals');
  }

  FitnessDaySummary _summary(DateTime day) {
    final sensor = _sensorDays[fitnessDateKey(day)];
    final rawHours = sensor?['hours'];
    final hours = rawHours is List
        ? rawHours.whereType<num>().map((value) => value.toInt()).toSet()
        : <int>{};
    return summarizeFitnessDay(
      day: day,
      activities: _activities,
      sensorSteps: (sensor?['steps'] as num?)?.toInt() ?? 0,
      healthSteps: (_healthDays[fitnessDateKey(day)]?['steps'] as num?)
          ?.toInt(),
      sensorActiveHours: hours,
    );
  }

  bool get _isWorkoutRunning => _workout?['running'] == true;

  Duration get _elapsed {
    final workout = _workout;
    if (workout == null) return Duration.zero;
    final base = (workout['elapsedMs'] as num?)?.toInt() ?? 0;
    if (!_isWorkoutRunning) return Duration(milliseconds: base);
    final resumedAt = DateTime.tryParse(workout['resumedAt'] as String? ?? '');
    if (resumedAt == null) return Duration(milliseconds: base);
    return Duration(
      milliseconds: base + DateTime.now().difference(resumedAt).inMilliseconds,
    );
  }

  void _startWorkoutTicker() {
    _workoutTimer?.cancel();
    if (_workout == null || !_isWorkoutRunning) return;
    _workoutTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (_isWorkoutRunning &&
          (_lastWorkoutSave == null ||
              DateTime.now().difference(_lastWorkoutSave!) >=
                  const Duration(seconds: 5))) {
        _lastWorkoutSave = DateTime.now();
        unawaited(_saveWorkout());
      }
    });
  }

  Future<void> _saveWorkout() async {
    final workout = _workout;
    if (workout == null) return;
    try {
      await AppDatabase.instance.save(
        id: 'fitness-workout-active',
        collection: 'fitness_workout',
        data: Map<String, dynamic>.from(workout),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = '$error');
      }
    }
  }

  Future<void> _startWorkout() async {
    setState(() {
      _workout = {
        'name': _workoutName,
        'elapsedMs': 0,
        'running': true,
        'resumedAt': DateTime.now().toIso8601String(),
        'steps': 0,
      };
    });
    await _saveWorkout();
    _startWorkoutTicker();
  }

  Future<void> _pauseWorkout() async {
    if (!_isWorkoutRunning) return;
    setState(() {
      _workout!['elapsedMs'] = _elapsed.inMilliseconds;
      _workout!['running'] = false;
      _workout!.remove('resumedAt');
    });
    _workoutTimer?.cancel();
    await _saveWorkout();
  }

  Future<void> _resumeWorkout() async {
    if (_workout == null || _isWorkoutRunning) return;
    setState(() {
      _workout!['running'] = true;
      _workout!['resumedAt'] = DateTime.now().toIso8601String();
    });
    await _saveWorkout();
    _startWorkoutTicker();
  }

  Future<void> _finishWorkout() async {
    final workout = _workout;
    if (workout == null) return;
    final elapsed = _elapsed;
    final steps = (workout['steps'] as num?)?.toInt() ?? 0;
    final minutes = elapsed.inMinutes;
    final activity = FitnessActivity(
      id: 'fitness-${DateTime.now().microsecondsSinceEpoch}',
      name: workout['name'] as String? ?? 'Walking',
      steps: steps,
      activeMinutes: minutes,
      distanceKm: steps * 0.0007,
      estimatedCalories: estimateFitnessCalories(
        steps: steps,
        minutes: minutes,
      ),
      source: steps > 0 ? 'Pedometer sensor + timed workout' : 'Timed workout',
      recordedAt: DateTime.now(),
    );
    try {
      await AppDatabase.instance.save(
        id: activity.id,
        collection: 'fitness_activity',
        data: activity.toMap(),
      );
      await AppDatabase.instance.delete('fitness-workout-active');
      if (!mounted) return;
      setState(() {
        _activities.insert(0, activity);
        _workout = null;
      });
      _workoutTimer?.cancel();
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  Future<void> _enableSensor() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('Enable step sensor', 'ধাপ সেন্সর চালু করুন')),
        content: Text(
          _tr(
            'Doinondin uses your device pedometer to record steps while this screen is active. Step data is saved locally on this device. Sensor availability depends on your phone.',
            'এই স্ক্রিন চালু থাকা অবস্থায় ধাপ রেকর্ড করতে Doinondin আপনার ডিভাইসের পেডোমিটার ব্যবহার করবে। ধাপের তথ্য এই ডিভাইসেই সংরক্ষিত থাকবে। সেন্সর ফোনভেদে ভিন্ন হতে পারে।',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_tr('Cancel', 'বাতিল')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_tr('Continue', 'চালিয়ে যান')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (Platform.isAndroid) {
      final permission = await Permission.activityRecognition.request();
      if (!permission.isGranted) {
        if (mounted) {
          setState(
            () => _sensorError = _tr(
              'Activity recognition permission was not granted. You can still add activities manually.',
              'শারীরিক কার্যকলাপ শনাক্ত করার অনুমতি দেওয়া হয়নি। আপনি হাতে কার্যকলাপ যোগ করতে পারবেন।',
            ),
          );
        }
        return;
      }
    }
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setBool('fitness_sensor_enabled', true);
      if (!saved) throw StateError('Could not save the sensor preference');
    } catch (error) {
      if (mounted) {
        setState(
          () => _sensorError =
              '${_tr('Could not save the sensor preference.', 'সেন্সরের পছন্দ সংরক্ষণ করা যায়নি।')} $error',
        );
      }
      return;
    }
    if (!mounted) return;
    await _startSensorStream();
  }

  Future<void> _resumeSensorIfPermitted() async {
    try {
      if (Platform.isAndroid &&
          !(await Permission.activityRecognition.status).isGranted) {
        if (mounted) {
          setState(
            () => _sensorError = _tr(
              'Activity recognition permission is no longer granted. Enable the sensor to request it again.',
              'শারীরিক কার্যকলাপ শনাক্ত করার অনুমতি নেই। আবার চাইতে সেন্সর চালু করুন।',
            ),
          );
        }
        return;
      }
      await _startSensorStream();
    } catch (error) {
      if (mounted) setState(() => _sensorError = '$error');
    }
  }

  Future<void> _startSensorStream() async {
    try {
      await _sensorSubscription?.cancel();
      _sensorSubscription = Pedometer.stepCountStream.listen(
        _queueSensorSteps,
        onError: (Object error) {
          if (mounted) {
            setState(() {
              _sensorEnabled = false;
              _sensorError =
                  '${_tr('Step sensor unavailable. Manual activity entry remains available.', 'ধাপ সেন্সর পাওয়া যায়নি। হাতে কার্যকলাপ যোগ করা যাবে।')} $error';
            });
          }
        },
      );
      setState(() {
        _sensorEnabled = true;
        _sensorError = null;
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _sensorError =
              '${_tr('Could not start the step sensor.', 'ধাপ সেন্সর চালু করা যায়নি।')} $error',
        );
      }
    }
  }

  void _queueSensorSteps(StepCount event) {
    _sensorWrites = _sensorWrites.then((_) => _recordSensorSteps(event));
  }

  Future<void> _disableSensor() async {
    try {
      await _sensorSubscription?.cancel();
      _sensorSubscription = null;
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setBool('fitness_sensor_enabled', false);
      if (!saved) throw StateError('Could not save the sensor preference');
      if (mounted) {
        setState(() {
          _sensorEnabled = false;
          _sensorError = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _sensorError = '$error');
    }
  }

  Future<void> _recordSensorSteps(StepCount event) async {
    final date = DateUtils.dateOnly(event.timeStamp);
    final key = fitnessDateKey(date);
    final recordId = 'fitness-sensor-$key';
    try {
      final existing = await AppDatabase.instance.get(recordId);
      final previousData = existing?.data ?? <String, dynamic>{};
      final previousRaw = (previousData['lastRaw'] as num?)?.toInt();
      final previousAt = DateTime.tryParse(
        previousData['lastTimestamp'] as String? ?? '',
      );
      final sameSensorWindow =
          previousAt != null &&
          event.timeStamp.difference(previousAt).abs() <
              const Duration(hours: 24);
      final delta = previousRaw == null
          ? 0
          : !sameSensorWindow
          ? 0
          : event.steps >= previousRaw
          ? event.steps - previousRaw
          : event.steps;
      final steps = ((previousData['steps'] as num?)?.toInt() ?? 0) + delta;
      final hours = ((previousData['hours'] as List?) ?? const [])
          .whereType<num>()
          .map((value) => value.toInt())
          .toSet();
      if (delta > 0) hours.add(event.timeStamp.hour);
      final data = <String, dynamic>{
        'dateKey': key,
        'steps': steps,
        'hours': hours.toList()..sort(),
        'lastRaw': event.steps,
        'lastTimestamp': event.timeStamp.toIso8601String(),
      };
      await AppDatabase.instance.save(
        id: recordId,
        collection: 'fitness_sensor',
        data: data,
      );
      final workout = _workout;
      if (delta > 0 && workout != null && _isWorkoutRunning) {
        workout['steps'] = ((workout['steps'] as num?)?.toInt() ?? 0) + delta;
        await _saveWorkout();
      }
      if (!mounted) return;
      setState(() {
        _sensorDays[key] = data;
        _sensorError = null;
      });
    } catch (error) {
      if (mounted) setState(() => _sensorError = '$error');
    }
  }

  Future<void> _importHealthSteps() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('Read health steps', 'স্বাস্থ্য থেকে ধাপ পড়ুন')),
        content: Text(
          _tr(
            'Doinondin requests read-only access to your step total for the selected day from Health Connect (Android) or Apple Health (iOS). Imported totals are stored locally. Apple does not reveal whether read access was denied, so an iOS total of zero may mean no visible data.',
            'Doinondin নির্বাচিত দিনের ধাপের মোট সংখ্যা Health Connect (Android) বা Apple Health (iOS) থেকে পড়ার অনুমতি চাইবে। আমদানি করা তথ্য ডিভাইসে সংরক্ষিত হবে। Apple পড়ার অনুমতি অস্বীকার করা হয়েছে কি না জানায় না; তাই iOS-এ শূন্য মানে কোনো দৃশ্যমান তথ্য নেইও হতে পারে।',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_tr('Cancel', 'বাতিল')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_tr('Continue', 'চালিয়ে যান')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      if (Platform.isAndroid) {
        final activityPermission = await Permission.activityRecognition
            .request();
        if (!activityPermission.isGranted) {
          if (mounted) {
            setState(
              () => _healthError = _tr(
                'Activity recognition permission was not granted.',
                'শারীরিক কার্যকলাপ শনাক্ত করার অনুমতি দেওয়া হয়নি।',
              ),
            );
          }
          return;
        }
      }
      final health = Health();
      await health.configure();
      const types = [HealthDataType.STEPS];
      const permissions = [HealthDataAccess.READ];
      var authorized = await health.hasPermissions(
        types,
        permissions: permissions,
      );
      if (authorized != true) {
        authorized = await health.requestAuthorization(
          types,
          permissions: permissions,
        );
      }
      if (authorized != true) {
        if (mounted) {
          setState(
            () => _healthError = _tr(
              'Health data access was not granted. You can use the device sensor or enter activities manually.',
              'স্বাস্থ্য তথ্য পড়ার অনুমতি দেওয়া হয়নি। ডিভাইস সেন্সর ব্যবহার করুন অথবা হাতে কার্যকলাপ যোগ করুন।',
            ),
          );
        }
        return;
      }
      if (!mounted) return;
      final start = DateTime(
        _selectedDay.year,
        _selectedDay.month,
        _selectedDay.day,
      );
      final totalSteps = await health.getTotalStepsInInterval(
        start,
        DateTime(start.year, start.month, start.day + 1),
        includeManualEntry: false,
      );
      if (totalSteps == null || totalSteps < 0) {
        throw StateError('Health platform did not return a valid step total');
      }
      if (!mounted) return;
      final dateKey = fitnessDateKey(_selectedDay);
      final data = <String, dynamic>{
        'dateKey': dateKey,
        'steps': totalSteps,
        'source': Platform.isIOS ? 'Apple Health' : 'Health Connect',
        'importedAt': DateTime.now().millisecondsSinceEpoch,
      };
      await AppDatabase.instance.save(
        id: 'fitness-health-$dateKey',
        collection: 'fitness_health',
        data: data,
      );
      if (!mounted) return;
      setState(() {
        _healthDays[dateKey] = data;
        _healthError = null;
      });
    } on UnsupportedError catch (error) {
      if (mounted) {
        setState(
          () => _healthError =
              '${_tr('Health Connect/HealthKit is unavailable on this device.', 'এই ডিভাইসে Health Connect/HealthKit পাওয়া যায়নি।')} $error',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _healthError = '$error');
    }
  }

  Future<void> _addManualActivity() async {
    final name = TextEditingController(text: 'Walking');
    final minutes = TextEditingController();
    final steps = TextEditingController();
    final distance = TextEditingController();
    final activity = await showDialog<FitnessActivity>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('Add activity manually', 'হাতে কার্যকলাপ যোগ করুন')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: InputDecoration(
                  labelText: _tr('Activity', 'কার্যকলাপ'),
                ),
              ),
              TextField(
                controller: minutes,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _tr('Active minutes', 'সক্রিয় মিনিট'),
                ),
              ),
              TextField(
                controller: steps,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: _tr('Steps', 'ধাপ')),
              ),
              TextField(
                controller: distance,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: _tr(
                    'Distance in km (optional)',
                    'দূরত্ব কিমি (ঐচ্ছিক)',
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _tr(
                  'Manual values are labeled as manual. Calories and step-based distance are estimates.',
                  'হাতে দেওয়া মান ম্যানুয়াল হিসেবে দেখানো হবে। ক্যালরি ও ধাপ-ভিত্তিক দূরত্ব আনুমানিক।',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_tr('Cancel', 'বাতিল')),
          ),
          FilledButton(
            onPressed: () {
              final count = int.tryParse(steps.text) ?? 0;
              final duration = int.tryParse(minutes.text) ?? 0;
              final enteredDistance = double.tryParse(distance.text);
              if (name.text.trim().isEmpty ||
                  (steps.text.isNotEmpty && int.tryParse(steps.text) == null) ||
                  (minutes.text.isNotEmpty &&
                      int.tryParse(minutes.text) == null) ||
                  count < 0 ||
                  duration < 0 ||
                  (distance.text.isNotEmpty &&
                      (enteredDistance == null ||
                          !enteredDistance.isFinite ||
                          enteredDistance < 0)) ||
                  (count == 0 &&
                      duration == 0 &&
                      (enteredDistance == null || enteredDistance == 0))) {
                _showMessage(
                  _tr(
                    'Enter a name and at least one valid activity value.',
                    'নাম এবং অন্তত একটি সঠিক কার্যকলাপের মান লিখুন।',
                  ),
                );
                return;
              }
              Navigator.pop(
                context,
                FitnessActivity(
                  id: 'fitness-${DateTime.now().microsecondsSinceEpoch}',
                  name: name.text.trim(),
                  steps: count,
                  activeMinutes: duration,
                  distanceKm: enteredDistance ?? count * 0.0007,
                  estimatedCalories: estimateFitnessCalories(
                    steps: count,
                    minutes: duration,
                  ),
                  source: 'Manual entry',
                  recordedAt: DateUtils.isSameDay(_selectedDay, DateTime.now())
                      ? DateTime.now()
                      : DateTime(
                          _selectedDay.year,
                          _selectedDay.month,
                          _selectedDay.day,
                          12,
                        ),
                ),
              );
            },
            child: Text(_tr('Save', 'সংরক্ষণ')),
          ),
        ],
      ),
    );
    name.dispose();
    minutes.dispose();
    steps.dispose();
    distance.dispose();
    if (activity == null) return;
    try {
      await AppDatabase.instance.save(
        id: activity.id,
        collection: 'fitness_activity',
        data: activity.toMap(),
      );
      if (!mounted) return;
      setState(() => _activities.insert(0, activity));
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  Future<void> _editGoals() async {
    final steps = TextEditingController(text: '$_stepGoal');
    final calories = TextEditingController(text: '$_calorieGoal');
    final exercise = TextEditingController(text: '$_exerciseGoal');
    final stand = TextEditingController(text: '$_standGoal');
    final result = await showDialog<List<int>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('Daily goals', 'দৈনিক লক্ষ্য')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _goalField(steps, _tr('Steps', 'ধাপ')),
            _goalField(calories, _tr('Move calories', 'মুভ ক্যালরি')),
            _goalField(exercise, _tr('Exercise minutes', 'ব্যায়ামের মিনিট')),
            _goalField(stand, _tr('Active hours', 'সক্রিয় ঘণ্টা')),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_tr('Cancel', 'বাতিল')),
          ),
          FilledButton(
            onPressed: () {
              final values = [
                steps.text,
                calories.text,
                exercise.text,
                stand.text,
              ].map(int.tryParse).toList();
              if (values.any((value) => value == null || value <= 0)) {
                _showMessage(
                  _tr(
                    'All goals must be positive whole numbers.',
                    'সব লক্ষ্য ধনাত্মক পূর্ণসংখ্যা হতে হবে।',
                  ),
                );
                return;
              }
              Navigator.pop(context, values.cast<int>());
            },
            child: Text(_tr('Save goals', 'লক্ষ্য সংরক্ষণ')),
          ),
        ],
      ),
    );
    steps.dispose();
    calories.dispose();
    exercise.dispose();
    stand.dispose();
    if (result == null) return;
    setState(() {
      _stepGoal = result[0];
      _calorieGoal = result[1];
      _exerciseGoal = result[2];
      _standGoal = result[3];
    });
    try {
      await _saveGoals();
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  Widget _goalField(TextEditingController controller, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label),
    ),
  );

  void _changeMonth(int amount) {
    setState(() {
      _month = DateTime(_month.year, _month.month + amount);
      _selectedDay = DateTime(_month.year, _month.month, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null &&
        _activities.isEmpty &&
        _sensorDays.isEmpty &&
        _healthDays.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _load,
                child: Text(_tr('Retry', 'আবার চেষ্টা করুন')),
              ),
            ],
          ),
        ),
      );
    }
    final today = DateUtils.dateOnly(DateTime.now());
    final todaySummary = _summary(today);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _tr('Today', 'আজ'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              tooltip: _tr('Edit daily goals', 'দৈনিক লক্ষ্য সম্পাদনা'),
              onPressed: _editGoals,
              icon: const Icon(Icons.flag_outlined),
            ),
          ],
        ),
        Text(DateFormat.yMMMMEEEEd().format(DateTime.now())),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            '${_tr('Fitness data warning', 'ফিটনেস তথ্য সতর্কতা')}: $_error',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              alignment: WrapAlignment.spaceAround,
              runAlignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 14,
              children: [
                _FitnessRing(
                  label: _tr('Move', 'মুভ'),
                  value: todaySummary.estimatedCalories,
                  goal: _calorieGoal,
                  unit: _tr('kcal', 'কিলোক্যালরি'),
                  color: Colors.deepOrange,
                ),
                _FitnessRing(
                  label: _tr('Exercise', 'ব্যায়াম'),
                  value: todaySummary.activeMinutes.toDouble(),
                  goal: _exerciseGoal,
                  unit: _tr('min', 'মিনিট'),
                  color: Colors.green,
                ),
                _FitnessRing(
                  label: _tr('Stand', 'সক্রিয় ঘণ্টা'),
                  value: todaySummary.standHours.toDouble(),
                  goal: _standGoal,
                  unit: _tr('hours', 'ঘণ্টা'),
                  color: Colors.lightBlue,
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            _tr(
              'Stand hours count only hours with recorded sensor steps or manual activities.',
              'সেন্সরের ধাপ বা হাতে যোগ করা কার্যকলাপ থাকা ঘণ্টাগুলোই সক্রিয় ঘণ্টা হিসেবে গণনা হয়।',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _metricRow(
                  _tr('Steps', 'ধাপ'),
                  NumberFormat.decimalPattern().format(todaySummary.steps),
                  _stepsSource(today),
                  Icons.directions_walk_rounded,
                ),
                const Divider(height: 22),
                _metricRow(
                  _tr('Estimated calories', 'আনুমানিক ক্যালরি'),
                  todaySummary.estimatedCalories.toStringAsFixed(0),
                  _tr('Calculated estimate', 'হিসাব করা অনুমান'),
                  Icons.local_fire_department_outlined,
                ),
                const Divider(height: 22),
                _metricRow(
                  _tr('Distance', 'দূরত্ব'),
                  '${todaySummary.distanceKm.toStringAsFixed(2)} km',
                  _tr('Sensor/manual estimate', 'সেন্সর/ম্যানুয়াল অনুমান'),
                  Icons.route_outlined,
                ),
                const Divider(height: 22),
                _metricRow(
                  _tr('Active minutes', 'সক্রিয় মিনিট'),
                  '${todaySummary.activeMinutes}',
                  _tr('Recorded activity', 'রেকর্ড করা কার্যকলাপ'),
                  Icons.timer_outlined,
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _tr('Step sensor', 'ধাপ সেন্সর'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  _sensorEnabled
                      ? _tr(
                          'Device pedometer active. Counts start from the first sensor reading after enabling.',
                          'ডিভাইস পেডোমিটার চালু। চালুর পর প্রথম সেন্সর রিডিং থেকে গণনা শুরু হয়েছে।',
                        )
                      : _tr(
                          'Sensor steps are recorded only after you enable them. The sensor is a separate source from Health Connect or Apple Health.',
                          'আপনি চালু না করা পর্যন্ত সেন্সরের ধাপ রেকর্ড হবে না। সেন্সর Health Connect বা Apple Health থেকে আলাদা উৎস।',
                        ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _sensorEnabled ? null : _enableSensor,
                      icon: const Icon(Icons.sensors_rounded),
                      label: Text(_tr('Enable sensor', 'সেন্সর চালু')),
                    ),
                    if (_sensorEnabled)
                      OutlinedButton.icon(
                        onPressed: _disableSensor,
                        icon: const Icon(Icons.sensors_off_rounded),
                        label: Text(_tr('Disable sensor', 'সেন্সর বন্ধ')),
                      ),
                    OutlinedButton.icon(
                      onPressed: _addManualActivity,
                      icon: const Icon(Icons.add_rounded),
                      label: Text(_tr('Manual entry', 'ম্যানুয়াল এন্ট্রি')),
                    ),
                    OutlinedButton.icon(
                      onPressed: _importHealthSteps,
                      icon: const Icon(Icons.health_and_safety_outlined),
                      label: Text(
                        _tr('Import health steps', 'স্বাস্থ্য থেকে ধাপ আনুন'),
                      ),
                    ),
                  ],
                ),
                if (_sensorError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _sensorError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (_healthError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _healthError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        _buildWorkoutCard(),
        _buildChart(),
        _buildCalendar(),
        _buildSelectedDay(),
        _buildRecordsAndAchievements(),
        const SizedBox(height: 12),
        Text(
          _tr(
            'Activity history is stored locally. Estimated distance uses 0.7 m per step; calorie values are estimates, not medical measurements.',
            'কার্যকলাপের ইতিহাস ডিভাইসে সংরক্ষিত থাকে। প্রতি ধাপে ০.৭ মিটার ধরে দূরত্ব এবং ক্যালরি অনুমান করা হয়; এগুলো চিকিৎসাগত মাপ নয়।',
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _metricRow(String title, String value, String source, IconData icon) =>
      Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                Text(source, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
        ],
      );

  String _stepsSource(DateTime day) {
    final key = fitnessDateKey(day);
    final hasManualSteps = _activities.any(
      (activity) =>
          activity.steps > 0 && fitnessDateKey(activity.recordedAt) == key,
    );
    final health = _healthDays[key];
    if (health != null) {
      return hasManualSteps
          ? '${health['source']} + ${_tr('manual entries', 'ম্যানুয়াল এন্ট্রি')}'
          : '${health['source']}';
    }
    if (_sensorDays.containsKey(key)) {
      return hasManualSteps
          ? _tr(
              'Device sensor + manual entries',
              'ডিভাইস সেন্সর + ম্যানুয়াল এন্ট্রি',
            )
          : _tr('Device pedometer sensor', 'ডিভাইস পেডোমিটার সেন্সর');
    }
    return hasManualSteps
        ? _tr('Manual entries only', 'শুধু ম্যানুয়াল এন্ট্রি')
        : _tr('No step data', 'কোনো ধাপের তথ্য নেই');
  }

  Widget _buildWorkoutCard() {
    final workout = _workout;
    final elapsed = _elapsed;
    final seconds = elapsed.inSeconds;
    final time =
        '${(seconds ~/ 3600).toString().padLeft(2, '0')}:'
        '${((seconds % 3600) ~/ 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}';
    final steps = (workout?['steps'] as num?)?.toInt() ?? 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _tr('Workout tracker', 'ওয়ার্কআউট ট্র্যাকার'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (workout == null) ...[
              DropdownButtonFormField<String>(
                initialValue: _workoutName,
                decoration: InputDecoration(
                  labelText: _tr('Activity', 'কার্যকলাপ'),
                ),
                items: ['Walking', 'Running']
                    .map(
                      (name) =>
                          DropdownMenuItem(value: name, child: Text(name)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _workoutName = value);
                },
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _startWorkout,
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(_tr('Start workout', 'ওয়ার্কআউট শুরু')),
              ),
            ] else ...[
              const SizedBox(height: 8),
              Text(
                '${workout['name']} · $time',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(
                '$steps ${_tr('sensor steps', 'সেন্সরের ধাপ')} · '
                '${(steps * 0.0007).toStringAsFixed(2)} km '
                '${_tr('estimated', 'আনুমানিক')}',
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  if (_isWorkoutRunning)
                    OutlinedButton.icon(
                      onPressed: _pauseWorkout,
                      icon: const Icon(Icons.pause_rounded),
                      label: Text(_tr('Pause', 'বিরতি')),
                    )
                  else
                    FilledButton.icon(
                      onPressed: _resumeWorkout,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(_tr('Resume', 'চালিয়ে যান')),
                    ),
                  FilledButton.tonalIcon(
                    onPressed: _finishWorkout,
                    icon: const Icon(Icons.stop_rounded),
                    label: Text(_tr('Finish', 'শেষ')),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChart() {
    final count = _monthlyChart ? 30 : 7;
    final end = DateUtils.dateOnly(DateTime.now());
    final start = end.subtract(Duration(days: count - 1));
    final days = List.generate(
      count,
      (index) => DateTime(start.year, start.month, start.day + index),
    );
    final values = days.map((day) => _summary(day).steps.toDouble()).toList();
    final maximum = values.fold(0.0, (value, day) => value > day ? value : day);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _tr('Activity report', 'কার্যকলাপ প্রতিবেদন'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(_tr('Week', 'সপ্তাহ')),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text(_tr('Month', 'মাস')),
                    ),
                  ],
                  selected: {_monthlyChart},
                  onSelectionChanged: (value) =>
                      setState(() => _monthlyChart = value.first),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (maximum == 0)
              Text(
                _tr(
                  'No activity recorded in this period.',
                  'এই সময়ে কোনো কার্যকলাপ রেকর্ড হয়নি।',
                ),
              )
            else
              SizedBox(
                height: 180,
                child: BarChart(
                  BarChartData(
                    maxY: maximum * 1.15,
                    barGroups: [
                      for (var index = 0; index < days.length; index++)
                        BarChartGroupData(
                          x: index,
                          barRods: [
                            BarChartRodData(
                              toY: values[index],
                              color: Theme.of(context).colorScheme.primary,
                              width: _monthlyChart ? 6 : 18,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ],
                        ),
                    ],
                    titlesData: FlTitlesData(
                      leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          getTitlesWidget: (value, meta) {
                            final index = value.toInt();
                            if (index < 0 ||
                                index >= days.length ||
                                (_monthlyChart && index % 5 != 0)) {
                              return const SizedBox.shrink();
                            }
                            return SideTitleWidget(
                              meta: meta,
                              child: Text(
                                _monthlyChart
                                    ? '${days[index].day}'
                                    : DateFormat.E().format(days[index]),
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendar() {
    final localizations = MaterialLocalizations.of(context);
    final firstWeekday = localizations.firstDayOfWeekIndex;
    final offset =
        (DateTime(_month.year, _month.month, 1).weekday % 7 -
            firstWeekday +
            7) %
        7;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final cellCount = ((offset + daysInMonth + 6) ~/ 7) * 7;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => _changeMonth(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    localizations.formatMonthYear(_month),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: () => _changeMonth(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cellCount,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisExtent: 42,
              ),
              itemBuilder: (context, index) {
                final day = index - offset + 1;
                if (day < 1 || day > daysInMonth) {
                  return const SizedBox.shrink();
                }
                final date = DateTime(_month.year, _month.month, day);
                final selected = DateUtils.isSameDay(date, _selectedDay);
                final hasActivity =
                    _summary(date).steps > 0 ||
                    _summary(date).activeMinutes > 0;
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _selectedDay = date),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? Theme.of(context).colorScheme.primary
                              : null,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$day',
                          style: TextStyle(
                            color: selected
                                ? Theme.of(context).colorScheme.onPrimary
                                : null,
                          ),
                        ),
                      ),
                      if (hasActivity)
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.tertiary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedDay() {
    final summary = _summary(_selectedDay);
    final activities = _activities
        .where(
          (activity) => DateUtils.isSameDay(activity.recordedAt, _selectedDay),
        )
        .toList();
    final sensor = _sensorDays[fitnessDateKey(_selectedDay)];
    final health = _healthDays[fitnessDateKey(_selectedDay)];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DateFormat.yMMMMd().format(_selectedDay),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              '${summary.steps} ${_tr('steps', 'ধাপ')} · '
              '${summary.activeMinutes} ${_tr('active min', 'সক্রিয় মিনিট')} · '
              '${summary.distanceKm.toStringAsFixed(2)} km',
            ),
            if (sensor != null)
              Text(
                '${_tr('Device sensor steps', 'ডিভাইস সেন্সরের ধাপ')}: '
                '${sensor['steps']}',
              ),
            if (health != null)
              Text(
                '${health['source']}: ${health['steps']} '
                '${_tr('steps', 'ধাপ')}',
              ),
            if (health?['importedAt'] is num)
              Text(
                '${_tr('Imported', 'আমদানি করা হয়েছে')}: '
                '${DateFormat.yMd().add_jm().format(DateTime.fromMillisecondsSinceEpoch((health!['importedAt'] as num).toInt()))}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (activities.isEmpty && sensor == null && health == null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _tr(
                    'No saved activity for this day.',
                    'এই দিনে কোনো কার্যকলাপ সংরক্ষিত নেই।',
                  ),
                ),
              ),
            for (final activity in activities)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(activity.name),
                subtitle: Text(
                  '${activity.source} · ${activity.steps} ${_tr('steps', 'ধাপ')} · '
                  '${activity.activeMinutes} ${_tr('min', 'মিনিট')} · '
                  '${activity.estimatedCalories.toStringAsFixed(0)} ${_tr('estimated kcal', 'আনুমানিক কিলোক্যালরি')}',
                ),
                trailing: IconButton(
                  tooltip: _tr('Delete activity', 'কার্যকলাপ মুছুন'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _deleteActivity(activity),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteActivity(FitnessActivity activity) async {
    try {
      await AppDatabase.instance.delete(activity.id);
      if (mounted) {
        setState(
          () => _activities.removeWhere((item) => item.id == activity.id),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  Widget _buildRecordsAndAchievements() {
    final keys = <String>{..._sensorDays.keys, ..._healthDays.keys};
    for (final activity in _activities) {
      keys.add(fitnessDateKey(activity.recordedAt));
    }
    final summaries = keys
        .map((key) {
          final date = DateTime.tryParse(key);
          return date == null ? null : _summary(date);
        })
        .whereType<FitnessDaySummary>()
        .toList();
    final stepRecord = summaries.fold<int>(
      0,
      (highest, summary) => summary.steps > highest ? summary.steps : highest,
    );
    final minuteRecord = _activities.fold<int>(
      0,
      (highest, activity) =>
          activity.activeMinutes > highest ? activity.activeMinutes : highest,
    );
    final today = _summary(DateTime.now());
    final achievements = <String>[
      if (today.steps >= _stepGoal)
        _tr('Step goal reached', 'ধাপের লক্ষ্য পূরণ'),
      if (today.activeMinutes >= _exerciseGoal)
        _tr('Exercise goal reached', 'ব্যায়ামের লক্ষ্য পূরণ'),
      if (today.estimatedCalories >= _calorieGoal)
        _tr('Move goal reached', 'মুভ লক্ষ্য পূরণ'),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _tr('Personal records', 'ব্যক্তিগত রেকর্ড'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              '${_tr('Highest recorded daily steps', 'সর্বোচ্চ দৈনিক রেকর্ড ধাপ')}: '
              '${NumberFormat.decimalPattern().format(stepRecord)}',
            ),
            Text(
              '${_tr('Longest saved activity', 'দীর্ঘতম সংরক্ষিত কার্যকলাপ')}: $minuteRecord ${_tr('min', 'মিনিট')}',
            ),
            const SizedBox(height: 10),
            Text(
              _tr('Achievements', 'অর্জন'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            if (achievements.isEmpty)
              Text(
                _tr(
                  'No goals reached today yet.',
                  'আজ এখনো কোনো লক্ষ্য পূরণ হয়নি।',
                ),
              )
            else
              Wrap(
                spacing: 6,
                children: [
                  for (final achievement in achievements)
                    Chip(
                      avatar: const Icon(Icons.emoji_events_outlined, size: 18),
                      label: Text(achievement),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _FitnessRing extends StatelessWidget {
  const _FitnessRing({
    required this.label,
    required this.value,
    required this.goal,
    required this.unit,
    required this.color,
  });

  final String label;
  final double value;
  final int goal;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final progress = (value / goal).clamp(0.0, 1.0);
    return SizedBox(
      width: 84,
      child: Column(
        children: [
          SizedBox(
            width: 66,
            height: 66,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 7,
                  backgroundColor: color.withValues(alpha: 0.15),
                  color: color,
                ),
                Text(
                  '${(progress * 100).round()}%',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(label, textAlign: TextAlign.center),
          Text(
            '${value.toStringAsFixed(0)} / $goal $unit',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}
