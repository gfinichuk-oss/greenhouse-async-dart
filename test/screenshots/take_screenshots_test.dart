import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

/// Генерує docs/screenshots/*.png (по одному на кожен стан екрана).
///
/// Запуск: SCREENSHOTS=1 flutter test --update-goldens test/screenshots
/// Звичайний `flutter test` ці тести пропускає.
Future<void> _loadFont(String family, List<String> files) async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final loader = FontLoader(family);
  for (final f in files) {
    final file = File('$root/bin/cache/artifacts/material_fonts/$f');
    if (file.existsSync()) {
      loader.addFont(
        Future<ByteData>.value(ByteData.view(file.readAsBytesSync().buffer)),
      );
    }
  }
  await loader.load();
}

final bool _enabled = Platform.environment['SCREENSHOTS'] == '1';

Future<void> _shoot(String name) => expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../docs/screenshots/$name.png'),
    );

const _short = Duration(milliseconds: 100);

void main() {
  setUpAll(() async {
    await _loadFont(
      'Roboto',
      ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf'],
    );
    await _loadFont('MaterialIcons', ['MaterialIcons-Regular.otf']);
  });

  testWidgets('1. Завантаження', (tester) async {
    await pumpDashboard(tester, advance: const Duration(milliseconds: 400));
    await _shoot('1-loading');
    await tester.pump(const Duration(seconds: 2));
  }, skip: !_enabled);

  testWidgets('2. Помилка з кнопкою «Повторити»', (tester) async {
    await pumpDashboard(tester, service: quietService(failureRate: 1));
    await _shoot('2-error');
  }, skip: !_enabled);

  testWidgets('3. Тайм-аут', (tester) async {
    final service = quietService()..slowNetwork = true;
    await pumpDashboard(
      tester,
      service: service,
      advance: const Duration(milliseconds: 3100),
    );
    await _shoot('3-timeout');
    await tester.pump(const Duration(seconds: 2));
  }, skip: !_enabled);

  testWidgets('4. Порожньо', (tester) async {
    final service = quietService()..emptyGreenhouse = true;
    await pumpDashboard(tester, service: service);
    await _shoot('4-empty');
  }, skip: !_enabled);

  testWidgets('5. Дані та оновлення в реальному часі', (tester) async {
    final holder = await pumpDashboard(tester);
    holder.feed!
      ..publish(reading('temp', 24.3))
      ..publish(reading('hum', 61))
      ..publish(reading('light', 5200));
    await tester.pump(_short);
    await _shoot('5-data');

    holder.feed!
      ..publish(reading('temp', 25.1))
      ..publish(reading('hum', 59))
      ..publish(reading('light', 5480));
    await tester.pump(_short);
    await _shoot('6-data-updated');
  }, skip: !_enabled);

  testWidgets('6. Спрацювання порогу', (tester) async {
    final holder = await pumpDashboard(tester);
    holder.feed!
      ..publish(reading('temp', 33.5))
      ..publish(reading('hum', 61))
      ..publish(reading('light', 5200));
    await tester.pump(const Duration(milliseconds: 400));
    await _shoot('7-threshold-alert');
  }, skip: !_enabled);

  testWidgets('7. Збій одного датчика', (tester) async {
    final holder = await pumpDashboard(tester);
    holder.feed!
      ..publish(reading('temp', 24.3))
      ..publish(reading('hum', 61))
      ..publish(reading('light', 5200));
    await tester.pump(_short);
    holder.feed!.injectFailure('hum');
    await tester.pump(_short);
    await _shoot('8-sensor-failure');
  }, skip: !_enabled);

  testWidgets('8. Пауза', (tester) async {
    final holder = await pumpDashboard(tester);
    holder.feed!
      ..publish(reading('temp', 24.3))
      ..publish(reading('hum', 61))
      ..publish(reading('light', 5200));
    await tester.pump(_short);
    await tester.tap(find.byKey(const ValueKey('pause_button')));
    await tester.pump(_short);
    await _shoot('9-paused');
  }, skip: !_enabled);
}
