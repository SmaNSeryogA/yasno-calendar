# Ясно · темы и настройки

Работа в ветке `feat-themes`. Сборку для iOS и XCTest проверяет облачный CI. Новых пакетов, изменений bundle ID и entitlements нет.

## Что в коммите

- `Shared/Theme/CalendarPalette.swift` хранит 12 палитр. У каждой есть фон, поверхность, основной и вторичный текст, акцент и восемь пар «фон метки / текст» для обоих режимов. Графит, Песок, Шалфей, Ночь, Сакура и Океан взяты из `06-palettes.html`. К ним добавлены Лаванда, Глина, Иней, Хвоя, Слива и Мёд.
- `Yasno/Settings/ThemeStore.swift`, `YasnoSettingsRoot.swift` и `YasnoSettingsView.swift` добавляют настройки темы, режима, начала недели, размера текста и фильтра праздников. Выбор хранится в `UserDefaults.standard`. Крупные размеры не уменьшают системный размер для людей с настройками доступности.
- `Shared/Theme/HolidayDedup.swift` сравнивает название без учёта регистра и внешних пробелов и локальный день. При совпадении остаются записи первого календаря. `EventKitHolidayDedup.swift` берёт только события на весь день из подписных или недоступных для записи календарей с названиями вроде «Праздники России» или «US Holidays». EventKit не сообщает, какие события относятся к праздникам. Неизвестные имена календарей фильтр пропускает. `Shared/CalendarSource.swift`, `Yasno/CalendarModel.swift` и `Yasno/TodayView.swift` подключают фильтр к списку на сегодня.
- `Yasno/Settings/DigestPlan.swift`, `DigestScheduler.swift` и `YasnoNotificationDelegate.swift` готовят локальные уведомления на 14 календарных дней. Утром приходит список на сегодня, вечером на завтра. Пустой день пропускается, если отключено сообщение «Свободный день». Очередь пересчитывается при открытии приложения и при изменениях календаря, времени или настроек, пока приложение активно. Старые запросы сводок снимаются по своим идентификаторам. Другие уведомления очередь не трогает.
- `Yasno/Settings/AppLock.swift` закрывает календарь при запуске и на возврате из фона. Первый запрос использует `.deviceOwnerAuthentication`. Если Face ID отменён, пользователь видит кнопку «Ввести код‑пароль». Она вызывает `evaluateAccessControl` с `.devicePasscode` без записи в Keychain. Если код‑пароль удалили из настроек iPhone, кнопка снятия блокировки работает только после повторной проверки `.passcodeNotSet`. Коды ошибок идут в `Logger`, без названий событий.
- `Yasno/Settings/YasnoAboutView.swift` переносит диагностику из `TodayView` в «Настройки → О приложении». `Localizable.xcstrings` и `InfoPlist.xcstrings` добавляют английские строки настроек, сводок и Face ID. Русский остаётся исходным, язык выбирает iOS. Для сменных иконок оставлен TODO.
- `YasnoWidget/TodayWidget.swift` использует «Графит» в полноцветном режиме с фоном. Светлую или тёмную версию выбирает iOS. Экран блокировки и системная тонировка сохраняют системные цвета. Выбор темы приложения не передаётся в расширение. Прямое чтение EventKit не менялось.

## При слиянии

В рабочей ветке эти подключения уже есть. Если соседняя ветка заменит экран или точку входа, перенести их в итоговый код.

- В `YasnoApp` оставить `@UIApplicationDelegateAdaptor(YasnoNotificationDelegate.self) private var notificationDelegate` и обернуть новый корневой экран в `YasnoSettingsRoot { … }`. Если у итогового приложения уже есть делегат, перенести обработку уведомлений с префиксом `DigestScheduler.requestPrefix` в него. В `Config/Yasno-Info.plist` сохранить `NSFaceIDUsageDescription`.
- Из итогового `NavigationStack` открыть `YasnoSettingsView { YasnoAboutView(status: …, hasContainer: …, writtenAt: …, issue: …) }`. Диагностику на главном экране не дублировать. Для месяца и недели читать `@Environment(\.calendar)` вместо `Calendar.current`, чтобы учитывать начало недели. Для цветов читать `@Environment(\.yasnoColors)`, для меток использовать `colors[.work]` и другие слоты. При чтении своего диапазона EventKit вызывать `HolidayDedup.filterEventKitHolidays(events, calendar: calendar)` до сборки моделей, только если включён `settings.hideDuplicateHolidays`. Если ядро меняет способ запроса доступа, после смены статуса вызвать `settings.refreshDigests()`.
- Если ветка виджетов вводит `@main WidgetBundle`, оставить единственную точку входа у bundle и сохранить `TodayWidget()` в его `body`, если этот виджет остаётся в составе приложения. Для остальных полноцветных виджетов взять `CalendarPalette.graphite.colors(for: scheme)` из `Shared`. Нового виджета в этой ветке нет. `.privacySensitive()` у существующего виджета сохранён. Переключатель Face ID не управляет показом названий в расширении.
- В `project.yml` под `YasnoTests` сохранить две добавленные строки `dependencies:` и `- target: Yasno`. XcodeGen выставляет `TEST_HOST` для тестов с зависимостью на приложение. `Yasno/Settings`, `Shared/Theme` и новые тесты подхватываются существующими путями. Если соседняя ветка принесёт свой `Localizable.xcstrings`, в таргете приложения нужен один каталог с объединёнными ключами. [Генерация TEST_HOST в XcodeGen](https://github.com/yonaskolb/XcodeGen/blob/master/Sources/XcodeGenKit/PBXProjGenerator.swift#L1248-L1263).

## Проверки

Добавлены 11 XCTest в `ThemeContrastTests.swift`, `HolidayDedupTests.swift` и `DigestTests.swift`. Покрыты контраст, дубли из разных календарей, граница локального дня, текст пустой и заполненной сводки, время рассылки и весенний перевод часов. Тесты написаны до реализации. Запуск XCTest здесь не состоялся.

```text
$ graphify build .
env: 'bun': No such file or directory
env: use -[v]S to pass options in shebang lines

$ xcodebuild test -project Yasno.xcodeproj -scheme Yasno
/bin/bash: line 152: xcodebuild: command not found

$ git diff --check
[без вывода, код 0]

$ git diff --numstat -- project.yml
2	0	project.yml
```

После сбоя graphify использовал `rg`. Шаблон `graphify-out/` уже был в `.git/info/exclude`. Независимая статическая проверка на Python читала токены из Swift, сверяла цвета с макетом, разбирала оба каталога строк, plist и YAML. Ниже вывод проверки.

```text
WCAG: 24 variants, 360 pairs, minimum 5.02:1 (pine/dark)
Mockups: all 12 source variants match the HTML tokens
String catalogs: 73 UI keys and 1 Info.plist key, ru/en complete
YAML/plist: syntax, app/widget source inclusion and test host dependency checked
```

## Что ещё проверить

- Прогнать `.github/workflows/ios.yml`. На iPhone с личной подписью проверить Face ID при холодном запуске и возврате из фона, отмену и отдельный ввод код‑пароля. Проверить возврат без Face ID при настроенном коде, а также снятие блокировки после удаления кода в iOS. Использованы документированные `LAContext.evaluatePolicy` и `evaluateAccessControl`. Вызов с `.devicePasscode` нужно подтвердить на устройстве. [Политика входа Apple](https://developer.apple.com/documentation/localauthentication/lapolicy/deviceownerauthentication), [проверка права доступа](https://developer.apple.com/documentation/localauthentication/lacontext/evaluateaccesscontrol(_:operation:localizedreason:reply:)).
- На iPhone проверить доставку обеих сводок в фоне и на открытом экране. При запрете уведомлений или чтения календаря сводки не ставятся. iOS хранит текст на момент планирования. Пока приложение не открывается, события, изменённые на другом устройстве, в очередь не попадут, смена часового пояса не пересчитает уже поставленное время, а через 14 дней очередь иссякнет. [Календарный триггер Apple](https://developer.apple.com/documentation/usernotifications/uncalendarnotificationtrigger).
- После слияния проверить старт недели и цвета на экранах ядра, английскую раскладку новых экранов и «Графит» у виджетов без App Group. Фильтр праздников действует в приложении и сводках. Виджет с прямым EventKit не читает настройку фильтра из приложения.
