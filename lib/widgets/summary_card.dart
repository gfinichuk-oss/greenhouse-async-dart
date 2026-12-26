import 'package:flutter/material.dart';

import '../models/dashboard_data.dart';

/// Підсумок за добу (третій із паралельно завантажених запитів).
class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.summary});

  final DailySummary summary;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    return Card(
      key: const ValueKey('summary_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Підсумок за добу', style: style.titleMedium),
            const SizedBox(height: 12),
            Row(
              children: [
                _Stat(
                  label: 'Сер. темп.',
                  value: '${summary.avgTemperature.toStringAsFixed(1)} °C',
                ),
                _Stat(
                  label: 'Сер. вологість',
                  value: '${summary.avgHumidity.toStringAsFixed(0)} %',
                ),
                _Stat(
                  label: 'Світло',
                  value: '${summary.lightHours.toStringAsFixed(1)} год',
                ),
                _Stat(label: 'Спрацювань', value: '${summary.alerts}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        children: [
          Text(value, style: style.titleSmall),
          const SizedBox(height: 2),
          Text(label, style: style.labelSmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
