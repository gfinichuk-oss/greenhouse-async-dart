# Моніторинг розумної теплиці

Практична робота 8 «Робота з асинхронним кодом в Dart» (Flutter).

**Варіант 1: Моніторинг розумної теплиці.** Студентка групи АЛК-43.

Застосунок показує датчики теплиці (температура, вологість, освітленість).
Список датчиків, пороги й добовий підсумок вантажаться **паралельно** з одним
спільним індикатором. Далі показання оновлюються кожні 1-2 с. Вихід за норму
підсвічує картку й показує SnackBar (не частіше ніж раз на 10 с для датчика).
Кнопка «Пауза / Продовжити» зупиняє саме джерело подій (таймери), а збій
одного датчика видно на його картці, решта працюють далі.

Мережа симулюється: `Future.delayed` у окремому класі `FakeApi` з параметром
`failureRate` (імовірність збою).

## Запуск

```bash
flutter pub get
flutter run          # на емуляторі або пристрої
flutter analyze      # 0 зауважень
flutter test         # юніт- і віджет-тести
```

Потрібен Flutter 3.35+ (Dart 3.9+). Папки `android/` та `ios/` генерує
`flutter create .` (їх також додає CI).

## Демо-меню (⋮ в AppBar)

Щоб без правок коду показати всі стани:

| Пункт | Що показує |
| --- | --- |
| Збоїв сервісу: 0 / 20 / 50 % | помилку завантаження з кнопкою «Повторити» |
| Повільна мережа (тайм-аут) | тайм-аут 3 с |
| Порожня теплиця | порожній стан |
| Збій: температура / вологість / освітленість | помилку на одній картці, решта працюють |
| Перевищити поріг | вихід за поріг: підсвічена картка й SnackBar |

Після зміни режиму натисніть «Повторити» або «Оновити».

## Де що в коді

| Вимога | Файл і місце |
| --- | --- |
| Паралельні запити `Future.wait` (запис `(f1, f2, f3).wait`) | `lib/services/greenhouse_service.dart`, метод `loadDashboard()`, рядок 83 |
| Тайм-аут 3 с (`.timeout`) | там само, `.wait.timeout(timeout)`, а `TimeoutException` перетворюється на зрозуміле повідомлення |
| Обробка збою одного із запитів (`ParallelWaitError`) | `loadDashboard()`, блок `on ParallelWaitError` |
| Симуляція мережі, `failureRate` | `lib/services/fake_api.dart` |
| `FutureBuilder` (разове завантаження) | `lib/screens/dashboard_screen.dart`, `FutureBuilder<DashboardData>` у `build()` |
| Future створюється **не в `build()`** | `_future = _load()` в `initState()` та в `_retry()` |
| `StreamBuilder` (оновлення) | `lib/widgets/sensor_card.dart`, `StreamBuilder<Reading>` |
| Власні `StreamController` | `lib/services/sensor_feed.dart`: по одному broadcast-контролеру на датчик |
| Таймери показань | `sensor_feed.dart`, `Timer.periodic` з періодом 1-2 с |
| Пауза зупиняє джерело | `SensorFeed.pause()` скасовує таймери, `start()` відновлює |
| Збій датчика через `addError`, потік не закривається | `SensorFeed.injectFailure()` |
| **`dispose()`**: таймери, підписки, контролери | `SensorFeed.dispose()` та `_DashboardScreenState.dispose()` → `_stopFeed()` (скасовує підписки й викликає `feed.dispose()`) |
| Перевірка `mounted` після `await` | `_load()` та `_onReading()` у `dashboard_screen.dart` |
| Стани loading / error / empty | `lib/widgets/state_views.dart` (`LoadingView`, `ErrorView` з кнопкою «Повторити», `EmptyView`) |
| Обмеження сповіщень раз на 10 с | `lib/services/alert_throttle.dart` |

Структура: `lib/models` (дані), `lib/services` (мережа й потік показань),
`lib/widgets`, `lib/screens`.

## Скриншоти станів

| Завантаження | Помилка + «Повторити» | Тайм-аут 3 с |
| :---: | :---: | :---: |
| ![loading](docs/screenshots/1-loading.png) | ![error](docs/screenshots/2-error.png) | ![timeout](docs/screenshots/3-timeout.png) |

| Порожній стан | Дані | Оновлення в реальному часі |
| :---: | :---: | :---: |
| ![empty](docs/screenshots/4-empty.png) | ![data](docs/screenshots/5-data.png) | ![updated](docs/screenshots/6-data-updated.png) |

| Вихід за поріг | Збій одного датчика | Пауза |
| :---: | :---: | :---: |
| ![alert](docs/screenshots/7-threshold-alert.png) | ![failure](docs/screenshots/8-sensor-failure.png) | ![paused](docs/screenshots/9-paused.png) |

Скриншоти генерує CI (`test/screenshots`) із тих самих віджетів, що й у
застосунку.

## Тести

- `service_test`: три запити йдуть паралельно (~1,2 с, а не 2,7 с послідовно),
  зрозуміле повідомлення про збій, тайм-аут 3 с, порожня теплиця.
- `sensor_feed_test`: період 1-2 с, пауза зупиняє таймери, `addError` не
  закриває потік, `dispose` звільняє ресурси (віртуальний годинник `fakeAsync`).
- `dashboard_test`: loading / error + повтор / тайм-аут / empty, живі значення,
  SnackBar і підсвітка порогу, збій одного датчика, пауза, вихід з екрана без
  помилок у консолі.
- `alert_throttle_test`, `thresholds_test`, `widget_test`.

## Труднощі та рішення

- **Паралельність.** Три запити по 0,6 / 0,9 / 1,2 с разом дають ~1,2 с замість
  2,7 с. `(f1, f2, f3).wait` зберігає типи кожного результату, а помилка будь-якого
  запиту приходить як `ParallelWaitError`, який я показую одним повідомленням.
- **Тайм-аут.** Після `TimeoutException` запити-«сироти» ще дотікають, тому
  в тестах їх треба дочекатися, інакше лишаються таймери.
- **Витоки.** У `dispose()` екрана спершу скасовуються підписки, потім
  зупиняється джерело (таймери й контролери). Якщо піти з екрана під час
  завантаження, `mounted` не дає створити джерело, якому ніхто не закриє таймери.
- **Пауза.** Недостатньо сховати значення в UI: таймери скасовуються, щоб
  джерело справді мовчало.
- **Тести з часом.** Дашборд перевіряється через `tester.pump(Duration)`
  (без `pumpAndSettle`, бо таймери й індикатор ніколи не «заспокоюються»), а
  джерело даних без віджетів тестується на `fakeAsync`.
