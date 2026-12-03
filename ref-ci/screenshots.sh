#!/usr/bin/env bash
# Скриншоты экранов и видео-тур приложения в iOS Simulator (демо-данные, без сети).
# Использование: screenshots.sh <udid> <путь к Forma.app> <папка для результатов> [bundle id]
set -euo pipefail

UDID="$1"
APP="$2"
OUT="$3"
BUNDLE_ID="${4:-ru.forma.app}"
mkdir -p "$OUT"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b || sleep 30
xcrun simctl ui "$UDID" appearance dark || true
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 \
  --cellularMode active --cellularBars 4 --wifiMode active --wifiBars 3 || true
xcrun simctl install "$UDID" "$APP"

shot() {
  local screen="$1"
  local wait="${2:-6}"
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
  xcrun simctl launch "$UDID" "$BUNDLE_ID" -FormaDemo 1 -FormaInMemory 1 -FormaScreen "$screen" \
    -AppleLanguages "(ru)" -AppleLocale ru_RU >/dev/null
  sleep "$wait"
  xcrun simctl io "$UDID" screenshot --type=png "$OUT/$screen.png" >/dev/null 2>&1 \
    || xcrun simctl io "$UDID" screenshot "$OUT/$screen.png"
  echo "скриншот: $screen"
}

# Разогрев: первый запуск дольше, а системные баннеры симулятора (например «Ready for Apple
# Intelligence») успевают появиться и исчезнуть до настоящих скриншотов.
xcrun simctl launch "$UDID" "$BUNDLE_ID" -FormaDemo 1 -FormaInMemory 1 -AppleLanguages "(ru)" -AppleLocale ru_RU >/dev/null || true
sleep 20
shot today 8
shot workouts 6
shot workout 7
shot exercise 7
shot nutrition 6
shot scan 8
shot progress 6
shot strength 6
shot photos 5
shot coach 6
shot settings 6
shot band 6
shot trainers 6
shot builder 8
shot onboarding 5

# Видео: автоматический тур по экранам (-FormaTour 1).
xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
xcrun simctl io "$UDID" recordVideo --codec=h264 --force "$OUT/tour.mp4" &
RECORDER=$!
sleep 3
xcrun simctl launch "$UDID" "$BUNDLE_ID" -FormaDemo 1 -FormaInMemory 1 -FormaTour 1 \
  -AppleLanguages "(ru)" -AppleLocale ru_RU >/dev/null
sleep 46
kill -INT "$RECORDER" 2>/dev/null || true
wait "$RECORDER" 2>/dev/null || true
ls -la "$OUT"
