import 'package:flutter/material.dart';

import '../models/reading.dart';
import '../models/sensor.dart';
import '../models/thresholds.dart';

/// Картка одного датчика. Показання приходять зі [StreamBuilder].
///
/// Збій цього датчика (помилка в потоці) показується лише на його картці,
/// решта карток працює далі.
class SensorCard extends StatelessWidget {
  const SensorCard({
    super.key,
    required this.sensor,
    required this.thresholds,
    required this.stream,
    required this.paused,
  });

  final Sensor sensor;
  final Thresholds thresholds;
  final Stream<Reading> stream;
  final bool paused;

  static IconData _icon(SensorKind kind) => switch (kind) {
        SensorKind.temperature => Icons.thermostat,
        SensorKind.humidity => Icons.water_drop,
        SensorKind.light => Icons.wb_sunny,
      };

  static String _clock(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return StreamBuilder<Reading>(
      stream: stream,
      builder: (context, snapshot) {
        final reading = snapshot.data;
        final failed = snapshot.hasError;
        final out = reading != null && thresholds.isOut(reading.value);

        final Color background;
        if (failed) {
          background = scheme.errorContainer;
        } else if (out) {
          background = scheme.tertiaryContainer;
        } else {
          background = scheme.surfaceContainerLow;
        }

        return Card(
          color: background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: out
                ? BorderSide(color: scheme.error, width: 2)
                : BorderSide.none,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(_icon(sensor.kind)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(sensor.name, style: text.titleMedium)),
                    if (paused)
                      Chip(
                        key: ValueKey('sensor_paused_${sensor.id}'),
                        label: const Text('Пауза'),
                        visualDensity: VisualDensity.compact,
                      ),
                    if (out)
                      Chip(
                        key: ValueKey('sensor_alert_${sensor.id}'),
                        label: const Text('Поза нормою'),
                        backgroundColor: scheme.error,
                        labelStyle: TextStyle(color: scheme.onError),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (failed)
                  _failureBody(context)
                else if (reading == null)
                  Text(
                    'Очікування даних…',
                    key: ValueKey('sensor_waiting_${sensor.id}'),
                    style: text.bodyLarge,
                  )
                else
                  _valueBody(context, reading, out),
                const SizedBox(height: 8),
                Text(
                  'Норма: ${sensor.format(thresholds.min)}'
                  '–${sensor.format(thresholds.max)} ${sensor.unit}',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _failureBody(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.error_outline, color: scheme.error),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Збій датчика. Решта датчиків працюють.',
            key: ValueKey('sensor_error_${sensor.id}'),
            style: TextStyle(color: scheme.onErrorContainer),
          ),
        ),
      ],
    );
  }

  Widget _valueBody(BuildContext context, Reading reading, bool out) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final span = thresholds.max - thresholds.min;
    final low = thresholds.min - span * 0.25;
    final position = ((reading.value - low) / (span * 1.5)).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              sensor.format(reading.value),
              key: ValueKey('sensor_value_${sensor.id}'),
              style: text.displaySmall?.copyWith(
                color: out ? scheme.error : null,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            Text(sensor.unit, style: text.titleMedium),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: position,
          color: out ? scheme.error : scheme.primary,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
        const SizedBox(height: 4),
        Text('Оновлено ${_clock(reading.time)}', style: text.labelSmall),
      ],
    );
  }
}
