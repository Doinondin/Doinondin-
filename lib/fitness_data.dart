import 'app_database.dart';

import 'dart:math' as math;

class FitnessActivity {
  const FitnessActivity({
    required this.id,
    required this.name,
    required this.steps,
    required this.activeMinutes,
    required this.distanceKm,
    required this.estimatedCalories,
    required this.source,
    required this.recordedAt,
  });

  final String id;
  final String name;
  final int steps;
  final int activeMinutes;
  final double distanceKm;
  final double estimatedCalories;
  final String source;
  final DateTime recordedAt;

  factory FitnessActivity.fromRecord(AppRecord record) {
    final data = record.data;
    return FitnessActivity(
      id: record.id,
      name: data['name'] as String,
      steps: (data['steps'] as num).toInt(),
      activeMinutes: (data['activeMinutes'] as num).toInt(),
      distanceKm: (data['distanceKm'] as num).toDouble(),
      estimatedCalories: (data['estimatedCalories'] as num).toDouble(),
      source: data['source'] as String,
      recordedAt: DateTime.fromMillisecondsSinceEpoch(
        (data['recordedAt'] as num).toInt(),
      ),
    );
  }

  Map<String, Object> toMap() => {
    'name': name,
    'steps': steps,
    'activeMinutes': activeMinutes,
    'distanceKm': distanceKm,
    'estimatedCalories': estimatedCalories,
    'source': source,
    'recordedAt': recordedAt.millisecondsSinceEpoch,
  };
}

class FitnessDaySummary {
  const FitnessDaySummary({
    required this.steps,
    required this.activeMinutes,
    required this.distanceKm,
    required this.estimatedCalories,
    required this.activeHours,
  });

  final int steps;
  final int activeMinutes;
  final double distanceKm;
  final double estimatedCalories;
  final Set<int> activeHours;

  int get standHours => activeHours.length;
}

FitnessDaySummary summarizeFitnessDay({
  required DateTime day,
  required Iterable<FitnessActivity> activities,
  int sensorSteps = 0,
  int? healthSteps,
  Set<int> sensorActiveHours = const {},
}) {
  final daily = activities
      .where(
        (activity) =>
            activity.recordedAt.year == day.year &&
            activity.recordedAt.month == day.month &&
            activity.recordedAt.day == day.day,
      )
      .toList(growable: false);
  final hours = <int>{...sensorActiveHours};
  for (final activity in daily) {
    hours.add(activity.recordedAt.hour);
  }
  final deviceSteps = healthSteps ?? sensorSteps;
  return FitnessDaySummary(
    steps: deviceSteps + daily.fold(0, (sum, activity) => sum + activity.steps),
    activeMinutes: daily.fold(
      0,
      (sum, activity) => sum + activity.activeMinutes,
    ),
    distanceKm:
        deviceSteps * 0.0007 +
        daily.fold(0.0, (sum, activity) => sum + activity.distanceKm),
    estimatedCalories:
        deviceSteps * 0.04 +
        daily.fold(0.0, (sum, activity) => sum + activity.estimatedCalories),
    activeHours: hours,
  );
}

String fitnessDateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

double estimateFitnessCalories({required int steps, required int minutes}) =>
    math.max(steps * 0.04, minutes * 5).toDouble();
