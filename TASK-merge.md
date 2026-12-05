## Контекст (перенести вперёд)
- Проект «Ясно» (календарь iPhone, iOS 18+, SwiftUI/EventKit/WidgetKit, без зависимостей и сети). ТЗ: `SPEC.md`. Рабочая папка (cwd) — git worktree ветки `feat-merge`, в ней идёт СЛИЯНИЕ четырёх параллельных веток:
  - `main` — ядро: месяц/неделя/день, форма события (`Yasno/Core`, `Yasno/*.swift`). CI зелёный (сборка + тесты).
  - `feat-tasks` — задачи и отсчёты (`Yasno/Tasks`, `Yasno/Countdowns`, `Shared/Tasks`, виджеты задач/отсчёта). Уже влита. CI был зелёный. Отчёт: `/root/pipeline/iphone-calendar/wt-tasks/out-tasks.md`.
  - `feat-themes` — темы, настройки, сводки, Face ID, английский (`Shared/Theme`, `Yasno/Settings`). Уже влита, НО конфликтующие `Yasno/CalendarModel.swift` и `Yasno/TodayView.swift` взяты из ядра — подключение настроек к экранам ядра НЕ сделано. Инструкции по подключению: `/root/pipeline/iphone-calendar/wt-themes/REPORT-themes.md`, раздел «При слиянии». CI был зелёный.
  - `feat-widgets` — 10 видов виджетов, в т. ч. экран блокировки. Слияние НАЧАТО и остановлено на конфликтах: `Shared/CalendarSource.swift`, `Yasno/YasnoApp.swift`, `YasnoWidget/TodayProvider.swift`, `YasnoWidget/TodayWidget.swift`. Отчёт: `/root/pipeline/iphone-calendar/out-widgets.md`. Последняя правка ветки: `.configurationDisplayName(Text(kind.name))`.
- Факт с iPhone владельца: App Group недоступна; виджеты читают EventKit напрямую — это должно сохраниться.

## Цель
Одно цельное приложение: все четыре ветки слиты, конфликты разрешены без потери функций, экраны подключены в навигацию.

## Должно стать
1. Разрешить конфликты слияния `feat-widgets` (сохранить функции обеих сторон), закоммитить merge.
2. Навигация ядра: нижний переключатель/вкладки или понятная структура — Календарь (месяц/неделя/день ядра), Задачи (`TasksView`), Отсчёты (`CountdownsView`), Настройки (кнопка-шестерёнка, `YasnoSettingsView { YasnoAboutView(...) }`). Диагностику на главном экране не показывать.
3. По инструкциям themes: `YasnoSettingsRoot`, `@UIApplicationDelegateAdaptor(YasnoNotificationDelegate.self)`, цвета экранов ядра из `@Environment(\.yasnoColors)`, `@Environment(\.calendar)` для начала недели, фильтр праздников `HolidayDedup` при чтении диапазона, `settings.refreshDigests()` после смены статуса доступа. `.reloadWidgetsOnCalendarChange()` на корне (из widgets).
4. Один `WidgetBundle`: все виджеты календаря + «Задачи» + «Отсчёт». Одна точка `@main` в расширении.
5. `project.yml` и `Config/*-Info.plist`: объединить все ключи (календари, напоминания, Face ID, уведомления), источники тестов всех веток, шаблоны тестов виджетов. Триггер CI `branches: [main, 'feat-*']` сохранить.
6. Удалить остаточные дубликаты типов/файлов, если две ветки определили одно и то же (выбрать одну реализацию, объяснить в отчёте).

## Границы
- Менять можно всё в cwd. Нельзя: зависимости, bundle id, entitlements, пуш.

## Готово, когда
- В дереве нет маркеров конфликтов: `grep -rn '^<<<<<<<\|^>>>>>>>' --include='*.swift' --include='*.yml' --include='*.plist' .` пусто.
- Нет дубликатов объявлений верхнего уровня (проверь скриптом по `struct|class|enum|protocol|extension ... :` именам в целевых папках каждого таргета) и ровно один `@main` на таргет.
- Тесты всех веток подключены; синтаксический разбор Swift (tree-sitter, если есть) без ошибок.
- Всё закоммичено в `feat-merge` осмысленными коммитами.

## Отчёт (в -o файл)
Как разрешён каждый конфликт, что выбрано при дубликатах, какие строки подключения добавлены, вывод проверок, нерешённое.
