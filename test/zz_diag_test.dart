// ignore_for_file: avoid_print
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:greenhouse_monitor/services/greenhouse_service.dart';
import 'package:greenhouse_monitor/services/sensor_feed.dart';

void main() {
  testWidgets('diag', (tester) async {
    print('D1 create');
    final feed = SensorFeed(
      sensors: GreenhouseService.defaultSensors,
      thresholds: GreenhouseService.defaultThresholds,
      random: Random(3),
      failureRate: 0,
    );
    print('D2 start');
    feed.start();
    var count = 0;
    final sub = feed.stream('hum').listen((_) => count++);
    print('D3 pump 1s');
    await tester.pump(const Duration(seconds: 1));
    print('D4 count=$count pump 4s');
    await tester.pump(const Duration(seconds: 4));
    print('D5 count=$count pump 5s');
    await tester.pump(const Duration(seconds: 5));
    print('D6 count=$count cancel');
    await sub.cancel();
    print('D7 dispose');
    feed.dispose();
    print('D8 done');
  });
}
