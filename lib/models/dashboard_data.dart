import 'sensor.dart';
import 'thresholds.dart';

/// Підсумок за добу.
class DailySummary {
  const DailySummary({
    required this.avgTemperature,
    required this.avgHumidity,
    required this.lightHours,
    required this.alerts,
  });

  final double avgTemperature;
  final double avgHumidity;
  final double lightHours;
  final int alerts;
}

/// Усе, що завантажується при відкритті екрана (три паралельні запити).
class DashboardData {
  const DashboardData({
    required this.sensors,
    required this.thresholds,
    required this.summary,
  });

  final List<Sensor> sensors;
  final Map<String, Thresholds> thresholds;
  final DailySummary summary;
}
