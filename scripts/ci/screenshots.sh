#!/usr/bin/env bash
set -euo pipefail

udid="${1:?нужен UDID симулятора}"
app="${2:?нужен путь к Yasno.app}"
out="${3:-ci-out/screens}"
mkdir -p "$out"
xcrun simctl bootstatus "$udid" -b
xcrun simctl install "$udid" "$app"
xcrun simctl privacy "$udid" grant calendar ru.yasno.calendar || true
xcrun simctl launch "$udid" ru.yasno.calendar -AppleLanguages '(ru)' -AppleLocale ru_RU
# Холодный симулятор на Intel-машине рисует первый кадр долго: снимаем несколько раз.
for t in 15 30 45; do
  sleep 15
  xcrun simctl io "$udid" screenshot "$out/today-${t}s.png"
done
cp "$out/today-45s.png" "$out/today.png"
test -s "$out/today.png"
