import 'package:flutter_test/flutter_test.dart';
import 'package:greenhouse_monitor/services/greenhouse_service.dart';

import 'helpers.dart';

void main() {
  testWidgets('три запити йдуть паралельно: ~1,2 с, а не 2,7 с', (tester) async {
    final service = quietService();
    var done = false;
    final future = service.loadDashboard().then((data) {
      done = true;
      return data;
    });

    // Найдовший запит - 1200 мс. Послідовно було б 600+900+1200 = 2700 мс.
    await tester.pump(const Duration(milliseconds: 1100));
    expect(done, isFalse);
    await tester.pump(const Duration(milliseconds: 200));
    final data = await future;

    expect(done, isTrue);
    expect(data.sensors.length, 3);
    expect(data.thresholds.keys, containsAll(['temp', 'hum', 'light']));
    expect(data.summary.alerts, 3);
  });

  testWidgets('збій будь-якого запиту дає зрозуміле повідомлення',
      (tester) async {
    final service = quietService(failureRate: 1);
    final check = expectLater(
      service.loadDashboard(),
      throwsA(
        isA<GreenhouseLoadException>().having(
          (e) => e.message,
          'message',
          contains('Сервер недоступний'),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await check;
  });

  testWidgets('повільна мережа: тайм-аут 3 с', (tester) async {
    final service = quietService()..slowNetwork = true; // запити по 4 с
    final check = expectLater(
      service.loadDashboard(),
      throwsA(isA<GreenhouseLoadException>()
          .having((e) => e.message, 'message', contains('3 с'))),
    );
    await tester.pump(const Duration(milliseconds: 3100));
    await check;
    // Дочекатися «осиротілих» затримок, щоб не лишити таймерів.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('порожня теплиця: список датчиків порожній', (tester) async {
    final service = quietService()..emptyGreenhouse = true;
    final future = service.loadDashboard();
    await tester.pump(const Duration(seconds: 2));
    expect((await future).sensors, isEmpty);
  });
}
