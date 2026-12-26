import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:greenhouse_monitor/models/reading.dart';
import 'package:greenhouse_monitor/services/greenhouse_service.dart';
import 'package:greenhouse_monitor/services/sensor_feed.dart';

SensorFeed makeFeed({double failureRate = 0}) => SensorFeed(
      sensors: GreenhouseService.defaultSensors,
      thresholds: GreenhouseService.defaultThresholds,
      random: Random(3),
      failureRate: failureRate,
    );

void main() {
  testWidgets('кожен датчик оновлюється з періодом 1-2 с', (tester) async {
    final feed = makeFeed()..start();
    var count = 0;
    final sub = feed.stream('hum').listen((_) => count++);

    await tester.pump(const Duration(seconds: 10));
    // За 10 с при періоді 1-2 с - від 5 до 10 подій.
    expect(count, inInclusiveRange(5, 10));

    await sub.cancel();
    feed.dispose();
  });

  testWidgets('пауза зупиняє ДЖЕРЕЛО: таймерів немає, подій немає',
      (tester) async {
    final feed = makeFeed()..start();
    var events = 0;
    final sub = feed.stream('temp').listen((_) => events++);

    await tester.pump(const Duration(seconds: 4));
    expect(feed.isRunning, isTrue);
    expect(events, greaterThan(0));

    feed.pause();
    expect(feed.isRunning, isFalse);
    final before = events;
    await tester.pump(const Duration(seconds: 10));
    expect(events, before);

    feed.start(); // «Продовжити»
    expect(feed.isRunning, isTrue);
    await tester.pump(const Duration(seconds: 4));
    expect(events, greaterThan(before));

    await sub.cancel();
    feed.dispose();
  });

  testWidgets('збій датчика йде через addError і не закриває потік',
      (tester) async {
    final feed = makeFeed();
    final values = <double>[];
    final errors = <Object>[];
    var done = false;
    final sub = feed.stream('hum').listen(
          (r) => values.add(r.value),
          onError: errors.add,
          onDone: () => done = true,
        );

    feed.publish(Reading(sensorId: 'hum', value: 55, time: DateTime.now()));
    feed.injectFailure('hum');
    feed.publish(Reading(sensorId: 'hum', value: 56, time: DateTime.now()));
    await tester.pump();

    expect(values, [55, 56]); // після збою потік працює далі
    expect(errors.single, isA<SensorFailure>());
    expect(done, isFalse);

    await sub.cancel();
    feed.dispose();
  });

  testWidgets('dispose скасовує таймери й закриває контролери',
      (tester) async {
    final feed = makeFeed()..start();
    var done = false;
    final sub = feed.stream('temp').listen((_) {}, onDone: () => done = true);

    feed.dispose();
    await tester.pump();

    expect(feed.isDisposed, isTrue);
    expect(feed.isRunning, isFalse);
    expect(done, isTrue);

    // Після dispose нічого не падає і нічого не надсилається.
    feed.publish(Reading(sensorId: 'temp', value: 20, time: DateTime.now()));
    feed.injectFailure('temp');
    feed.start();
    expect(feed.isRunning, isFalse);
    await tester.pump(const Duration(seconds: 5));
    await sub.cancel();
  });

  testWidgets('значення зазвичай у нормі, але іноді виходять за поріг',
      (tester) async {
    final feed = makeFeed()..start();
    final values = <double>[];
    final sub = feed.stream('temp').listen((r) => values.add(r.value));

    await tester.pump(const Duration(minutes: 10));
    final t = GreenhouseService.defaultThresholds['temp']!;
    expect(values.where((v) => !t.isOut(v)), isNotEmpty);
    expect(values.where(t.isOut), isNotEmpty);

    await sub.cancel();
    feed.dispose();
  });
}
