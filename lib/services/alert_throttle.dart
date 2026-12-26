/// Обмежує SnackBar: для одного датчика не частіше ніж раз на [interval].
class AlertThrottle {
  AlertThrottle({
    this.interval = const Duration(seconds: 10),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final Duration interval;
  final DateTime Function() _now;
  final Map<String, DateTime> _last = {};

  /// `true` - повідомлення можна показати (і час запам'ятовано).
  bool shouldNotify(String sensorId) {
    final now = _now();
    final last = _last[sensorId];
    if (last != null && now.difference(last) < interval) return false;
    _last[sensorId] = now;
    return true;
  }
}
