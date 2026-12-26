import 'dart:async';

import '../models/dashboard_data.dart';
import '../models/sensor.dart';
import '../models/thresholds.dart';
import 'fake_api.dart';

/// Помилка початкового завантаження з текстом, придатним для показу.
class GreenhouseLoadException implements Exception {
  const GreenhouseLoadException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// «Сервер» теплиці: три запити з різною затримкою.
class GreenhouseService {
  GreenhouseService({FakeApi? api, this.timeout = const Duration(seconds: 3)})
      : api = api ?? FakeApi(failureRate: 0.1);

  final FakeApi api;
  final Duration timeout;

  /// Демо-перемикачі (меню на екрані): повільна мережа та порожня теплиця.
  bool slowNetwork = false;
  bool emptyGreenhouse = false;

  static const List<Sensor> defaultSensors = [
    Sensor(
      id: 'temp',
      name: 'Температура',
      kind: SensorKind.temperature,
      unit: '°C',
      decimals: 1,
    ),
    Sensor(
      id: 'hum',
      name: 'Вологість',
      kind: SensorKind.humidity,
      unit: '%',
    ),
    Sensor(
      id: 'light',
      name: 'Освітленість',
      kind: SensorKind.light,
      unit: 'лк',
    ),
  ];

  static const Map<String, Thresholds> defaultThresholds = {
    'temp': Thresholds(min: 18, max: 28),
    'hum': Thresholds(min: 40, max: 80),
    'light': Thresholds(min: 2000, max: 8000),
  };

  int _delay(int ms) => slowNetwork ? 4000 : ms;

  Future<List<Sensor>> loadSensors() => api.request<List<Sensor>>(
        () => emptyGreenhouse ? <Sensor>[] : defaultSensors,
        delayMs: _delay(600),
      );

  Future<Map<String, Thresholds>> loadThresholds() =>
      api.request<Map<String, Thresholds>>(
        () => defaultThresholds,
        delayMs: _delay(900),
      );

  Future<DailySummary> loadSummary() => api.request<DailySummary>(
        () => const DailySummary(
          avgTemperature: 23.4,
          avgHumidity: 61,
          lightHours: 9.5,
          alerts: 3,
        ),
        delayMs: _delay(1200),
      );

  /// Початкове завантаження: три запити ПАРАЛЕЛЬНО (`(f1, f2, f3).wait`)
  /// з тайм-аутом. Загальний час - найдовший із запитів, а не сума.
  Future<DashboardData> loadDashboard() async {
    try {
      final (sensors, thresholds, summary) =
          await (loadSensors(), loadThresholds(), loadSummary())
              .wait
              .timeout(timeout);
      return DashboardData(
        sensors: sensors,
        thresholds: thresholds,
        summary: summary,
      );
    } on ParallelWaitError<Object?, Object?> {
      throw const GreenhouseLoadException(
        'Сервер недоступний. Спробуйте ще раз.',
      );
    } on TimeoutException {
      throw GreenhouseLoadException(
        'Час очікування вичерпано (${timeout.inSeconds} с).',
      );
    }
  }
}
