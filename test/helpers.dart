import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenhouse_monitor/models/reading.dart';
import 'package:greenhouse_monitor/screens/dashboard_screen.dart';
import 'package:greenhouse_monitor/services/fake_api.dart';
import 'package:greenhouse_monitor/services/greenhouse_service.dart';
import 'package:greenhouse_monitor/services/sensor_feed.dart';

/// Запам'ятовує створене екраном джерело показань, щоб тест міг ним керувати.
class FeedHolder {
  SensorFeed? feed;
  int created = 0;
}

/// Сервіс без випадкових збоїв (тест вмикає їх сам через `api.failureRate`).
GreenhouseService quietService({double failureRate = 0}) => GreenhouseService(
      api: FakeApi(failureRate: failureRate, random: Random(1)),
    );

final DateTime fixedTime = DateTime(2026, 12, 27, 12, 0, 0);

Reading reading(String sensorId, double value) =>
    Reading(sensorId: sensorId, value: value, time: fixedTime);

/// Відкриває екран. Час - віртуальний: [advance] просуває його, не чекаючи.
Future<FeedHolder> pumpDashboard(
  WidgetTester tester, {
  GreenhouseService? service,
  DateTime Function()? now,
  Duration advance = const Duration(milliseconds: 1300),
}) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final holder = FeedHolder();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
      home: DashboardScreen(
        service: service ?? quietService(),
        now: now ?? DateTime.now,
        feedFactory: (sensors, thresholds) {
          holder.created++;
          return holder.feed = SensorFeed(
            sensors: sensors,
            thresholds: thresholds,
            random: Random(7),
            failureRate: 0,
          );
        },
      ),
    ),
  );
  if (advance > Duration.zero) await tester.pump(advance);
  return holder;
}

String textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey<String>(key))).data!;
