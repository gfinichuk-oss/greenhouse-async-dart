import 'package:flutter_test/flutter_test.dart';
import 'package:greenhouse_monitor/models/thresholds.dart';

void main() {
  const t = Thresholds(min: 18, max: 28);

  test('межі входять у норму, поза ними - тривога', () {
    expect(t.isOut(18), isFalse);
    expect(t.isOut(28), isFalse);
    expect(t.isOut(17.9), isTrue);
    expect(t.isOut(28.1), isTrue);
  });

  test('describe розрізняє «вище» і «нижче»', () {
    expect(t.describe(30), 'вище норми');
    expect(t.describe(10), 'нижче норми');
  });
}
