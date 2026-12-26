/// Одне показання датчика.
class Reading {
  const Reading({
    required this.sensorId,
    required this.value,
    required this.time,
  });

  final String sensorId;
  final double value;
  final DateTime time;
}

/// Збій датчика. Передається в потік через `addError` і не закриває його.
class SensorFailure implements Exception {
  const SensorFailure(this.sensorId, [this.message = 'Датчик не відповідає']);

  final String sensorId;
  final String message;

  @override
  String toString() => message;
}
