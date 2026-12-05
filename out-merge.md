# Слияние веток «Ясно»

Ветка `feat-merge` содержит ядро из `main` и изменения из `feat-tasks`, `feat-themes` и `feat-widgets`. Коммит слияния `29b5c49` имеет родителей `6e2be52` и `eea3a70`. Коммит `7e55dad` подключает разделы приложения и настройки к календарю. Работа осталась в локальном репозитории. Сборку iOS запускает оркестратор в CI владельца.

## Четыре конфликта

| Файл | Решение |
| --- | --- |
| `Shared/CalendarSource.swift` | Сохранены чтение диапазона для виджетов и дневной снимок. Метод `matchingEvents` отбирает события на границах интервала и применяет `HolidayDedup.filterEventKitHolidays` при включённом фильтре. И приложение, и снимок используют этот метод до преобразования событий. |
| `Yasno/YasnoApp.swift` | Сохранены делегат уведомлений и `YasnoSettingsRoot`. Модификатор `.reloadWidgetsOnCalendarChange()` стоит на корне, снаружи вкладок. Сменой светлого и тёмного оформления управляют настройки. |
| `YasnoWidget/TodayProvider.swift` | За основу взят провайдер диапазонов из `feat-widgets` с листанием, записями на границах событий и на полночь. Для «Сегодня» сохранена возможность прочитать снимок за те же сутки возрастом до 15 минут. При отсутствии App Group или пригодного снимка виджет читает EventKit напрямую. При отзыве доступа пропускает и снимок. |
| `YasnoWidget/TodayWidget.swift` | Сохранены идентификатор `YasnoToday`, поддерживаемые размеры и `.configurationDisplayName(Text(kind.name))`. Полноцветные виджеты используют светлый или тёмный «Графит». У отсчёта поверх фона остаётся цвет даты. В режиме системной тонировки и под часами оформлением управляет iOS. |

Единственное объявление `TodayEntry` находится в `YasnoWidget/Presentation/TodayEntry.swift`. Оно хранит дату страницы и события для сетки. Пустой массив показывает свободный день, `nil` открывает подсказку о доступе. Это покрывает оба состояния прежнего `TodayContent`. В `YasnoWidgetBundle.swift` остался один `WidgetBundle`. Его группы собираются через `@WidgetBundleBuilder`. В галерее зарегистрированы десять календарных видов, «Задачи» и «Отсчёт».

## Экраны и настройки

Приложение открывается на календаре. Под ним расположены вкладки «Календарь», «Задачи» и «Отсчёты». В календаре сохранены щипок и переключатель режимов. Для задач и отсчётов выделены отдельные `NavigationStack`, в которых работают кнопки добавления.

Шестерёнка открывает `YasnoSettingsView { YasnoAboutView(...) }`. Сведения об общей папке и времени записи находятся в разделе «О приложении». Убран прежний `CalendarSettings` с копией этого раздела. На экране запроса доступа остаётся сообщение об ошибке самого запроса.

В `YasnoApp` подключён `@UIApplicationDelegateAdaptor(YasnoNotificationDelegate.self)`. Месяц и сетка времени получают календарь из `@Environment(\.calendar)`. Первые семь дат видимой сетки задают порядок заголовков колонок, в том числе на стыке месяцев. Палитра из `@Environment(\.yasnoColors)` задаёт фон и цвет текста календаря, а также оформление карточки и формы события. Для метки выбирается ближайший к цвету EventKit слот эталонного «Графита». При смене темы меняется пара цветов текста и заливки этого слота.

Изменение `settings.hideDuplicateHolidays` перечитывает видимый диапазон и обновляет дневной снимок. При смене статуса доступа к событиям календарь и экран отсчётов вызывают `settings.refreshDigests()`. Локальные уведомления используют существующий запрос `UNUserNotificationCenter.requestAuthorization`.

## Конфигурация и тесты

В `project.yml` сохранены шаблон `WidgetTestSources`, зависимость тестов от приложения и оба тестовых таргета в схеме `Yasno`. В plist приложения уже были описания доступа к календарям и напоминаниям, а также к Face ID. В plist расширения сохранены оба вида календарного доступа и напоминания. Для локальных уведомлений используется запрос разрешения во время работы. Все ключи plist из четырёх веток проверены по каждому файлу.

Схема содержит 50 модульных и 4 UI-теста. Добавлены проверки воскресенья в первой колонке месяца и переходов по вкладкам и в настройки. CI по-прежнему запускается для `main` и `feat-*`. Тест навигации включён в прогон, который предшествует снимкам экрана.

## Вывод команд

Проверка читала пути таргетов и их шаблонов из `project.yml`, искала объявления верхнего уровня и повторные соответствия протоколам, сравнивала исходные тестовые методы по файлам и ключи plist по веткам. Счётчики методов по веткам включают общие тесты и пересекаются.

```text
$ python graphify-out/check_merge.py
Yasno: 37 Swift files, 71 types, 1 @main, 0 duplicates
YasnoWidget: 27 Swift files, 56 types, 1 @main, 0 duplicates
YasnoTests: 21 Swift files, 39 types, 0 @main, 0 duplicates
YasnoUITests: 1 Swift files, 1 types, 0 @main, 0 duplicates
main: merged, all 21 original XCTest methods in target
feat-tasks: merged, all 19 original XCTest methods in target
feat-themes: merged, all 19 original XCTest methods in target
feat-widgets: merged, all 17 original XCTest methods in target
Config/Yasno-Info.plist: all 17 branch keys present
Config/YasnoWidget-Info.plist: all 13 branch keys present
WidgetBundle: 12 widgets, 1 bundle
CI: main, feat-*; test host, both test targets, widget template and shell syntax OK
Bundle IDs and entitlements match main; xcstrings OK

$ grep -rn '^<<<<<<<\|^>>>>>>>' --include='*.swift' --include='*.yml' --include='*.plist' .
$ echo $?
1
$ git ls-files -u
$ git diff --check main..HEAD
$ git diff --exit-code feat-widgets -- YasnoWidget/WidgetPreviews.swift
```

Последние три команды завершились с кодом 0 и без вывода. Правило `graphify-out/` уже было в локальном исключении Git. Команда `graphify build .` и последующее обновление индекса вернули одну ошибку.

```text
env: 'bun': No such file or directory
env: use -[v]S to pass options in shebang lines
```

Резервный запуск graphify через Node вернул `[]` для `CalendarModel`. Для Swift использовал поиск по файлам и локальную грамматику tree-sitter.

## Что остаётся проверить

При прямом разборе 58 файлов tree-sitter сообщил 16 ошибок. Все 16 указывают на токен `#Preview` в неизменённом `WidgetPreviews.swift`. Грамматика из установленного пакета `tree-sitter-wasms` не распознаёт этот макрос. Дополнительная проверка сверила каждое объявление с формой вызова WidgetKit и с исходной веткой. Затем tree-sitter разобрал аргументы и оба замыкания, получив в памяти имя вызова без знака `#`. Остальные файлы он читал без подстановок.

```text
$ node graphify-out/check_previews.cjs
16 unchanged #Preview declarations: families, widget constructors and timelines match
58 Swift files: 0 syntax errors with #Preview invocation syntax checked separately

$ command -v xcodebuild || echo 'xcodebuild отсутствует'
xcodebuild отсутствует
```

Сборка, раскрытие макросов, запуск XCTest и получение снимков ждут облачного CI. На iPhone владельца остаётся проверить прямое чтение EventKit с фактической подписью, отметку задачи из виджета, блокировку Face ID и доставку сводок.
