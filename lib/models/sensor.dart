/// Тип датчика теплиці.
enum SensorKind { temperature, humidity, light }

/// Опис датчика (завантажується з «сервера»).
class Sensor {
  const Sensor({
    required this.id,
    required this.name,
    required this.kind,
    required this.unit,
    this.decimals = 0,
  });

  final String id;
  final String name;
  final SensorKind kind;
  final String unit;

  /// Скільки знаків після коми показувати.
  final int decimals;

  String format(double value) => value.toStringAsFixed(decimals);
}
