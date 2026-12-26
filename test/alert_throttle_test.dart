import 'package:flutter_test/flutter_test.dart';
import 'package:greenhouse_monitor/services/alert_throttle.dart';

void main() {
  test('для одного датчика повідомлення не частіше ніж раз на 10 с', () {
    var now = DateTime(2026, 12, 27, 12);
    final throttle = AlertThrottle(now: () => now);

    expect(throttle.shouldNotify('temp'), isTrue);

    now = now.add(const Duration(seconds: 9));
    expect(throttle.shouldNotify('temp'), isFalse);

    now = now.add(const Duration(seconds: 1)); // рівно 10 с від першого
    expect(throttle.shouldNotify('temp'), isTrue);
  });

  test('датчики обмежуються незалежно', () {
    final now = DateTime(2026, 12, 27, 12);
    final throttle = AlertThrottle(now: () => now);

    expect(throttle.shouldNotify('temp'), isTrue);
    expect(throttle.shouldNotify('hum'), isTrue);
    expect(throttle.shouldNotify('temp'), isFalse);
    expect(throttle.shouldNotify('hum'), isFalse);
  });
}
