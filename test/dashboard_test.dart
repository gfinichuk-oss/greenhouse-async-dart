import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  group('стани завантаження', () {
    testWidgets('спочатку один індикатор, потім дані й картки', (tester) async {
      await pumpDashboard(tester, advance: const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('loading')), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(const ValueKey('summary_card')), findsNothing);

      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('loading')), findsNothing);
      expect(find.byKey(const ValueKey('summary_card')), findsOneWidget);
      for (final id in ['temp', 'hum', 'light']) {
        expect(find.byKey(ValueKey('sensor_card_$id')), findsOneWidget);
      }
    });

    testWidgets('помилка з кнопкою «Повторити»: повтор вдається',
        (tester) async {
      final service = quietService(failureRate: 1);
      final holder = await pumpDashboard(tester, service: service);

      expect(find.byKey(const ValueKey('error_message')), findsOneWidget);
      expect(find.text('Сервер недоступний. Спробуйте ще раз.'),
          findsOneWidget);
      expect(holder.created, 0);

      service.api.failureRate = 0; // «сервер ожив»
      await tester.tap(find.byKey(const ValueKey('retry_button')));
      await tester.pump();
      expect(find.byKey(const ValueKey('loading')), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1300));
      expect(find.byKey(const ValueKey('summary_card')), findsOneWidget);
      expect(holder.created, 1);
    });

    testWidgets('тайм-аут 3 с показується як помилка', (tester) async {
      final service = quietService()..slowNetwork = true;
      await pumpDashboard(
        tester,
        service: service,
        advance: const Duration(milliseconds: 3100),
      );
      expect(find.text('Час очікування вичерпано (3 с).'), findsOneWidget);
      expect(find.byKey(const ValueKey('retry_button')), findsOneWidget);
      await tester.pump(const Duration(seconds: 2)); // дотікають затримки
    });

    testWidgets('порожній стан, коли датчиків немає', (tester) async {
      final service = quietService()..emptyGreenhouse = true;
      final holder = await pumpDashboard(tester, service: service);
      expect(find.byKey(const ValueKey('empty_state')), findsOneWidget);
      expect(find.byKey(const ValueKey('summary_card')), findsNothing);
      expect(holder.created, 0); // джерело для порожньої теплиці не створюється
    });
  });

  group('оновлення в реальному часі', () {
    testWidgets('картка показує показання зі StreamBuilder', (tester) async {
      final holder = await pumpDashboard(tester);
      expect(find.byKey(const ValueKey('sensor_waiting_temp')), findsOneWidget);

      holder.feed!.publish(reading('temp', 24.3));
      holder.feed!.publish(reading('hum', 61));
      holder.feed!.publish(reading('light', 5200));
      await tester.pump(const Duration(milliseconds: 50));

      expect(textOf(tester, 'sensor_value_temp'), '24.3');
      expect(textOf(tester, 'sensor_value_hum'), '61');
      expect(textOf(tester, 'sensor_value_light'), '5200');
      expect(find.byKey(const ValueKey('sensor_alert_temp')), findsNothing);
    });

    testWidgets('значення справді змінюються самі (таймери)', (tester) async {
      final holder = await pumpDashboard(tester);
      holder.feed!.publish(reading('temp', 23));
      await tester.pump(const Duration(milliseconds: 50));
      final first = textOf(tester, 'sensor_value_temp');

      var changed = false;
      for (var i = 0; i < 10 && !changed; i++) {
        await tester.pump(const Duration(seconds: 2));
        changed = textOf(tester, 'sensor_value_temp') != first;
      }
      expect(changed, isTrue);
    });

    testWidgets('вихід за поріг: підсвічена картка і SnackBar', (tester) async {
      final holder = await pumpDashboard(tester);
      holder.feed!.publish(reading('temp', 33.5));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byKey(const ValueKey('sensor_alert_temp')), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('Температура: 33.5 °C - вище норми'),
          findsOneWidget);
    });

    testWidgets('збій одного датчика не зачіпає решту', (tester) async {
      final holder = await pumpDashboard(tester);
      holder.feed!.publish(reading('temp', 24));
      holder.feed!.publish(reading('hum', 60));
      await tester.pump(const Duration(milliseconds: 50));

      holder.feed!.injectFailure('hum');
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const ValueKey('sensor_error_hum')), findsOneWidget);
      expect(find.byKey(const ValueKey('sensor_error_temp')), findsNothing);
      expect(textOf(tester, 'sensor_value_temp'), '24.0');

      // Датчик «ожив»: потік не закривався, картка відновилась.
      holder.feed!.publish(reading('hum', 62));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const ValueKey('sensor_error_hum')), findsNothing);
      expect(textOf(tester, 'sensor_value_hum'), '62');
    });
  });

  group('пауза', () {
    testWidgets('зупиняє таймери; «Продовжити» відновлює', (tester) async {
      final holder = await pumpDashboard(tester);
      await tester.pump(const Duration(seconds: 3));
      expect(holder.feed!.isRunning, isTrue);

      await tester.tap(find.byKey(const ValueKey('pause_button')));
      await tester.pump();
      expect(holder.feed!.isRunning, isFalse);
      expect(find.text('Продовжити'), findsOneWidget);
      expect(find.byKey(const ValueKey('sensor_paused_temp')), findsOneWidget);

      final frozen = textOf(tester, 'sensor_value_temp');
      await tester.pump(const Duration(seconds: 10));
      expect(textOf(tester, 'sensor_value_temp'), frozen);

      await tester.tap(find.byKey(const ValueKey('pause_button')));
      await tester.pump();
      expect(holder.feed!.isRunning, isTrue);
      expect(find.text('Пауза'), findsOneWidget);
    });
  });

  group('звільнення ресурсів', () {
    testWidgets('вихід з екрана під час оновлень: без помилок', (tester) async {
      final holder = await pumpDashboard(tester);
      await tester.pump(const Duration(seconds: 3));
      expect(holder.feed!.isRunning, isTrue);

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(holder.feed!.isDisposed, isTrue);
      expect(holder.feed!.isRunning, isFalse);

      await tester.pump(const Duration(seconds: 10));
      expect(tester.takeException(), isNull);
    });

    testWidgets('вихід під час завантаження: джерело не створюється',
        (tester) async {
      final holder = await pumpDashboard(
        tester,
        advance: const Duration(milliseconds: 300),
      );
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump(const Duration(seconds: 3)); // запити завершуються
      expect(holder.created, 0);
      expect(tester.takeException(), isNull);
    });
  });
}
