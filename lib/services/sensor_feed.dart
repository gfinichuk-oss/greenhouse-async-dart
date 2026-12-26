import 'dart:async';
import 'dart:math';

import '../models/reading.dart';
import '../models/sensor.dart';
import '../models/thresholds.dart';

/// Джерело показань датчиків у «реальному часі».
///
/// Для кожного датчика - власний broadcast-[StreamController] і власний
/// [Timer] з періодом 1-2 с. Пауза **скасовує таймери** (джерело подій
/// зупиняється, а не просто ховається в UI). Збій датчика передається через
/// `addError` і потік не закриває.
class SensorFeed {
  SensorFeed({
    required this.sensors,
    required this.thresholds,
    Random? random,
    this.failureRate = 0.03,
  }) : _random = random ?? Random() {
    for (final sensor in sensors) {
      _controllers[sensor.id] = StreamController<Reading>.broadcast();
      final t = thresholds[sensor.id]!;
      _values[sensor.id] = (t.min + t.max) / 2;
    }
  }

  final List<Sensor> sensors;
  final Map<String, Thresholds> thresholds;
  final double failureRate;
  final Random _random;

  final Map<String, StreamController<Reading>> _controllers = {};
  final Map<String, Timer> _timers = {};
  final Map<String, double> _values = {};
  final Map<String, int> _spikeTicks = {};
  final Map<String, double> _spikeValue = {};
  bool _disposed = false;

  Stream<Reading> stream(String sensorId) => _controllers[sensorId]!.stream;

  /// Чи працюють таймери (після паузи - `false`).
  bool get isRunning => _timers.isNotEmpty;

  bool get isDisposed => _disposed;

  /// Запускає (або відновлює після паузи) таймери всіх датчиків.
  void start() {
    if (_disposed) return;
    for (final sensor in sensors) {
      if (_timers.containsKey(sensor.id)) continue;
      final periodMs = 1000 + _random.nextInt(1001); // 1-2 с
      _timers[sensor.id] = Timer.periodic(
        Duration(milliseconds: periodMs),
        (_) => _tick(sensor),
      );
    }
  }

  /// Пауза: таймери скасовано, нових подій немає.
  void pause() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
  }

  /// Передає показання підписникам (його ж викликає таймер).
  void publish(Reading reading) {
    if (_disposed) return;
    _values[reading.sensorId] = reading.value;
    _controllers[reading.sensorId]?.add(reading);
  }

  /// Збій датчика: помилка в потоці, сам потік лишається відкритим.
  void injectFailure(String sensorId) {
    if (_disposed) return;
    _controllers[sensorId]?.addError(SensorFailure(sensorId));
  }

  /// Звільняє ресурси: таймери скасовано, контролери закрито.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    pause();
    for (final controller in _controllers.values) {
      controller.close();
    }
  }

  void _tick(Sensor sensor) {
    if (_random.nextDouble() < failureRate) {
      injectFailure(sensor.id);
      return;
    }
    publish(
      Reading(
        sensorId: sensor.id,
        value: _nextValue(sensor),
        time: DateTime.now(),
      ),
    );
  }

  /// Блукання навколо норми; зрідка короткий «стрибок» за поріг.
  double _nextValue(Sensor sensor) {
    final t = thresholds[sensor.id]!;
    final id = sensor.id;
    final span = t.max - t.min;
    final mid = (t.min + t.max) / 2;

    final left = _spikeTicks[id] ?? 0;
    if (left > 0) {
      _spikeTicks[id] = left - 1;
      return _spikeValue[id]!;
    }
    if (_random.nextDouble() < 0.06) {
      _spikeTicks[id] = 2;
      _spikeValue[id] =
          _random.nextBool() ? t.max + span * 0.15 : t.min - span * 0.15;
      return _spikeValue[id]!;
    }
    final current = _values[id]!;
    return current + (_random.nextDouble() - 0.5) * span * 0.08 +
        (mid - current) * 0.2;
  }
}
