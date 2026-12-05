#!/usr/bin/env bash
set -euo pipefail

udid="${1:?нужен UDID симулятора}"
app="${2:?нужен путь к Yasno.app}"
out="${3:-ci-out/screens}"
bundle=ru.yasno.calendar
mkdir -p "$out" build logs
work=$(mktemp -d "$PWD/build/screens.XXXXXX")
xcrun simctl bootstatus "$udid" -b
xcrun simctl install "$udid" "$app"

# Имена служб доступа различаются между версиями CoreSimulator.
service=calendar-full
if ! xcrun simctl privacy "$udid" grant "$service" "$bundle"; then
    service=calendar
    xcrun simctl privacy "$udid" grant "$service" "$bundle"
fi

capture() {
    local method="$1" name="$2"
    shift 2
    local result="$work/$name.xcresult" files="$work/$name"
    xcodebuild test-without-building -project Yasno.xcodeproj -scheme Yasno -configuration Debug \
        -destination "id=$udid" -derivedDataPath build/sim -parallel-testing-enabled NO \
        -test-iterations 1 -only-testing:"YasnoUITests/CalendarScreenTests/$method" \
        -resultBundlePath "$result" 2>&1 | tee "logs/screens-$name.log"
    xcrun xcresulttool export attachments --path "$result" --output-path "$files"
    python3 scripts/ci/collect_screens.py "$files" "$out" "$@"
}

for style in light dark; do
    xcrun simctl ui "$udid" appearance "$style"
    case "$style" in
        light) method=testLightScreens ;;
        dark) method=testDarkScreens ;;
    esac
    capture "$method" "$style" "month-$style" "week-$style" "day-$style" "form-$style"
done
xcrun simctl ui "$udid" appearance light
if xcrun simctl privacy "$udid" revoke "$service" "$bundle"; then
    capture testDeniedScreen denied access-denied
else
    echo 'Симулятор не поддержал отзыв доступа к календарям. Снимок отказа пропущен.' | tee "$out/access-denied.txt"
fi
