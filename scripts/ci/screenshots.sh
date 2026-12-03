#!/usr/bin/env bash
set -euo pipefail

udid="${1:?нужен UDID симулятора}"
app="${2:?нужен путь к Yasno.app}"
out="${3:-ci-out/screens}"
mkdir -p "$out"
xcrun simctl bootstatus "$udid" -b
xcrun simctl install "$udid" "$app"
xcrun simctl launch "$udid" ru.yasno.calendar -AppleLanguages '(ru)' -AppleLocale ru_RU
sleep 6
xcrun simctl io "$udid" screenshot "$out/today.png"
test -s "$out/today.png"
