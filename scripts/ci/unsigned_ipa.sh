#!/usr/bin/env bash
set -euo pipefail

out="${1:-ci-out}"
mkdir -p "$out" build logs
if ! xcodebuild build -project Yasno.xcodeproj -scheme Yasno -configuration Release \
    -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build/device \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" > logs/build-device.log 2>&1; then
    tail -n 100 logs/build-device.log >&2
    exit 1
fi

stage=$(mktemp -d build/ipa.XXXXXX)
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/Payload"
app="$stage/Payload/Yasno.app"
widget="$app/PlugIns/YasnoWidget.appex"
cp -R build/device/Build/Products/Release-iphoneos/Yasno.app "$app"
if [[ ! -d "$widget" ]]; then
    echo 'В сборке отсутствует Payload/Yasno.app/PlugIns/YasnoWidget.appex. Проверьте встраивание YasnoWidget в project.yml.' >&2
    exit 1
fi

sign_bundle() {
    local bundle="$1" rights="$2"
    codesign --force --sign - --timestamp=none --entitlements "$rights" "$bundle"
    codesign --verify --strict "$bundle"
    codesign --display --xml --entitlements - "$bundle" > "$stage/signed.plist"
    local group
    group=$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.application-groups:0' "$stage/signed.plist")
    if [[ "$group" != "group.ru.yasno.calendar" ]]; then
        echo "В подписи $bundle отсутствует группа group.ru.yasno.calendar" >&2
        exit 1
    fi
}
sign_bundle "$widget" Config/YasnoWidget.entitlements
sign_bundle "$app" Config/Yasno.entitlements
(cd "$stage" && zip -qry Yasno-unsigned.ipa Payload)
unzip -tq "$stage/Yasno-unsigned.ipa"
# Вариант без App Group: для подписчиков на самом iPhone (ESign/Feather/Scarlet),
# чей профиль не содержит групп. Виджет тогда читает календарь сам.
simple="$stage/simple"
mkdir -p "$simple"
cp -R "$stage/Payload" "$simple/"
codesign --force --sign - --timestamp=none "$simple/Payload/Yasno.app/PlugIns/YasnoWidget.appex"
codesign --force --sign - --timestamp=none "$simple/Payload/Yasno.app"
codesign --verify --strict "$simple/Payload/Yasno.app"
if codesign --display --xml --entitlements - "$simple/Payload/Yasno.app" 2>/dev/null | grep -q application-groups; then
    echo 'В упрощённом варианте осталась App Group' >&2; exit 1
fi
(cd "$simple" && zip -qry Yasno-simple.ipa Payload)
unzip -tq "$simple/Yasno-simple.ipa"
mv "$simple/Yasno-simple.ipa" "$out/"
cp Config/{Yasno,YasnoWidget}.entitlements "$out/"
mv "$stage/Yasno-unsigned.ipa" "$out/"
ls -lh "$out/Yasno-unsigned.ipa"
