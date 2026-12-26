import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenhouse_monitor/app.dart';

import 'helpers.dart';

void main() {
  testWidgets('застосунок запускається й показує завантаження', (tester) async {
    await tester.pumpWidget(GreenhouseApp(service: quietService()));
    expect(find.text('Моніторинг теплиці'), findsOneWidget);
    expect(find.byKey(const ValueKey('loading')), findsOneWidget);
    await tester.pumpWidget(const SizedBox()); // зняти екран (таймери)
    await tester.pump(const Duration(seconds: 2));
  });
}
