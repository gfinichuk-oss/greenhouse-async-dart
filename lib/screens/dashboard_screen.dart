import 'dart:async';

import 'package:flutter/material.dart';

import '../models/dashboard_data.dart';
import '../models/reading.dart';
import '../models/sensor.dart';
import '../models/thresholds.dart';
import '../services/alert_throttle.dart';
import '../services/greenhouse_service.dart';
import '../services/sensor_feed.dart';
import '../widgets/sensor_card.dart';
import '../widgets/state_views.dart';
import '../widgets/summary_card.dart';

/// Створює джерело показань (у тестах підставляється керований варіант).
typedef FeedFactory = SensorFeed Function(
  List<Sensor> sensors,
  Map<String, Thresholds> thresholds,
);

SensorFeed _defaultFeed(
  List<Sensor> sensors,
  Map<String, Thresholds> thresholds,
) =>
    SensorFeed(sensors: sensors, thresholds: thresholds);

/// Панель теплиці: разове завантаження (Future) + оновлення (Stream).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.service,
    this.feedFactory = _defaultFeed,
    this.now = DateTime.now,
  });

  final GreenhouseService service;
  final FeedFactory feedFactory;
  final DateTime Function() now;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  /// Future створюється в initState / обробнику «Повторити», а не в build().
  late Future<DashboardData> _future;

  SensorFeed? _feed;
  final List<StreamSubscription<Reading>> _subscriptions = [];
  late final AlertThrottle _throttle = AlertThrottle(now: widget.now);
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    // Підписки, таймери й контролери звільняються разом із віджетом.
    _stopFeed();
    super.dispose();
  }

  Future<DashboardData> _load() async {
    final data = await widget.service.loadDashboard();
    // Користувач міг піти з екрана, поки йшло завантаження.
    if (!mounted) return data;
    _startFeed(data);
    return data;
  }

  void _startFeed(DashboardData data) {
    _stopFeed();
    _paused = false;
    if (data.sensors.isEmpty) return;

    final feed = widget.feedFactory(data.sensors, data.thresholds);
    _feed = feed;
    for (final sensor in data.sensors) {
      final limits = data.thresholds[sensor.id]!;
      _subscriptions.add(
        feed.stream(sensor.id).listen(
              (reading) => _onReading(sensor, limits, reading),
              // Збій датчика показує його картка; тут помилку лише «з'їдаємо».
              onError: (Object _) {},
            ),
      );
    }
    feed.start();
  }

  void _stopFeed() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
    _feed?.dispose();
    _feed = null;
  }

  void _onReading(Sensor sensor, Thresholds limits, Reading reading) {
    if (!mounted || !limits.isOut(reading.value)) return;
    if (!_throttle.shouldNotify(sensor.id)) return; // не частіше ніж раз на 10 с

    final value = '${sensor.format(reading.value)} ${sensor.unit}';
    final norm = '${sensor.format(limits.min)}–${sensor.format(limits.max)}';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${sensor.name}: $value - ${limits.describe(reading.value)} '
          '(норма $norm ${sensor.unit})',
        ),
      ),
    );
  }

  void _retry() {
    _stopFeed();
    setState(() {
      _paused = false;
      _future = _load();
    });
  }

  void _togglePause() {
    final feed = _feed;
    if (feed == null) return;
    setState(() {
      if (_paused) {
        feed.start();
      } else {
        feed.pause();
      }
      _paused = !_paused;
    });
  }

  void _onMenu(String action) {
    final service = widget.service;
    final feed = _feed;
    switch (action) {
      case 'fail0':
      case 'fail20':
      case 'fail50':
        service.api.failureRate = switch (action) {
          'fail0' => 0,
          'fail20' => 0.2,
          _ => 0.5,
        };
        _retry();
      case 'slow':
        service.slowNetwork = !service.slowNetwork;
        _retry();
      case 'empty':
        service.emptyGreenhouse = !service.emptyGreenhouse;
        _retry();
      case 'break_temp':
        feed?.injectFailure('temp');
      case 'break_hum':
        feed?.injectFailure('hum');
      case 'break_light':
        feed?.injectFailure('light');
      case 'spike':
        feed?.publish(
          Reading(sensorId: 'temp', value: 33.5, time: DateTime.now()),
        );
    }
  }

  List<PopupMenuEntry<String>> _menuItems(BuildContext context) {
    final service = widget.service;
    final rate = service.api.failureRate;
    return [
      CheckedPopupMenuItem(
        value: 'fail0',
        checked: rate == 0,
        child: const Text('Збоїв сервісу: 0 %'),
      ),
      CheckedPopupMenuItem(
        value: 'fail20',
        checked: rate == 0.2,
        child: const Text('Збоїв сервісу: 20 %'),
      ),
      CheckedPopupMenuItem(
        value: 'fail50',
        checked: rate == 0.5,
        child: const Text('Збоїв сервісу: 50 %'),
      ),
      CheckedPopupMenuItem(
        value: 'slow',
        checked: service.slowNetwork,
        child: const Text('Повільна мережа (тайм-аут)'),
      ),
      CheckedPopupMenuItem(
        value: 'empty',
        checked: service.emptyGreenhouse,
        child: const Text('Порожня теплиця'),
      ),
      const PopupMenuDivider(),
      const PopupMenuItem(value: 'break_temp', child: Text('Збій: температура')),
      const PopupMenuItem(value: 'break_hum', child: Text('Збій: вологість')),
      const PopupMenuItem(
        value: 'break_light',
        child: Text('Збій: освітленість'),
      ),
      const PopupMenuItem(value: 'spike', child: Text('Перевищити поріг')),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Моніторинг теплиці'),
        actions: [
          PopupMenuButton<String>(
            key: const ValueKey('demo_menu'),
            tooltip: 'Імітація збоїв',
            onSelected: _onMenu,
            itemBuilder: _menuItems,
          ),
        ],
      ),
      body: FutureBuilder<DashboardData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LoadingView();
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return ErrorView(
              message: error is GreenhouseLoadException
                  ? error.message
                  : 'Не вдалося завантажити дані.',
              onRetry: _retry,
            );
          }
          final data = snapshot.requireData;
          final feed = _feed;
          if (data.sensors.isEmpty) return EmptyView(onRefresh: _retry);
          if (feed == null) return const LoadingView();
          return _body(data, feed);
        },
      ),
    );
  }

  Widget _body(DashboardData data, SensorFeed feed) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SummaryCard(summary: data.summary),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            key: const ValueKey('pause_button'),
            onPressed: _togglePause,
            icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
            label: Text(_paused ? 'Продовжити' : 'Пауза'),
          ),
        ),
        const SizedBox(height: 8),
        for (final sensor in data.sensors)
          SensorCard(
            key: ValueKey('sensor_card_${sensor.id}'),
            sensor: sensor,
            thresholds: data.thresholds[sensor.id]!,
            stream: feed.stream(sensor.id),
            paused: _paused,
          ),
      ],
    );
  }
}
