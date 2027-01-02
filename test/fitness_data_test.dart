import 'package:doinondin/app_database.dart';
import 'package:doinondin/fitness_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime(2026, 12, 30);

  test('summary combines manual activity and sensor data as estimates', () {
    final summary = summarizeFitnessDay(
      day: day,
      activities: [
        FitnessActivity(
          id: 'manual-1',
          name: 'Walking',
          steps: 1200,
          activeMinutes: 20,
          distanceKm: 0.8,
          estimatedCalories: 90,
          source: 'Manual entry',
          recordedAt: DateTime(2026, 12, 30, 9),
        ),
        FitnessActivity(
          id: 'other-day',
          name: 'Running',
          steps: 500,
          activeMinutes: 15,
          distanceKm: 1,
          estimatedCalories: 100,
          source: 'Manual entry',
          recordedAt: DateTime(2026, 12, 29, 9),
        ),
      ],
      sensorSteps: 1000,
      sensorActiveHours: {8, 9},
    );

    expect(summary.steps, 2200);
    expect(summary.activeMinutes, 20);
    expect(summary.distanceKm, closeTo(1.5, 1e-9));
    expect(summary.estimatedCalories, closeTo(130, 1e-9));
    expect(summary.standHours, 2);
  });

  test('empty day summary has no simulated activity', () {
    final summary = summarizeFitnessDay(day: day, activities: const []);
    expect(summary.steps, 0);
    expect(summary.activeMinutes, 0);
    expect(summary.distanceKm, 0);
    expect(summary.estimatedCalories, 0);
    expect(summary.standHours, 0);
  });

  test(
    'health totals take precedence over sensor totals to avoid duplication',
    () {
      final summary = summarizeFitnessDay(
        day: day,
        activities: const [],
        sensorSteps: 1000,
        healthSteps: 2500,
      );
      expect(summary.steps, 2500);
      expect(summary.distanceKm, closeTo(1.75, 1e-9));
    },
  );

  test('saved activities preserve their source and measurements', () {
    final activity = FitnessActivity(
      id: 'manual-2',
      name: 'Running',
      steps: 2500,
      activeMinutes: 25,
      distanceKm: 2,
      estimatedCalories: 125,
      source: 'Manual entry',
      recordedAt: day,
    );
    final restored = FitnessActivity.fromRecord(
      AppRecord(
        id: activity.id,
        collection: 'fitness_activity',
        data: activity.toMap(),
        createdAt: day,
        updatedAt: day,
      ),
    );
    expect(restored.toMap(), activity.toMap());
  });

  test('calories are estimated from recorded activity, never seeded', () {
    expect(estimateFitnessCalories(steps: 1000, minutes: 0), 40);
    expect(estimateFitnessCalories(steps: 0, minutes: 20), 100);
    expect(estimateFitnessCalories(steps: 500, minutes: 20), 100);
  });
}
