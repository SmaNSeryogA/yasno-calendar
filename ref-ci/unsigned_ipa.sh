#!/usr/bin/env bash
# Сборка под реальный iPhone без подписи и упаковка в .ipa (Payload/Forma.app).
# Подписывается потом на телефоне своим сертификатом (ESign, Feather, Scarlet и т. п.).
set -euo pipefail

OUT="${1:-ci-out}"
mkdir -p "$OUT" build logs

if ! xcodebuild build \
    -project Forma.xcodeproj -scheme Forma -configuration Release \
    -sdk iphoneos -destination "generic/platform=iOS" \
    -derivedDataPath build/device \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" > logs/build-device.log 2>&1; then
  grep -E -A3 "error:" logs/build-device.log | head -n 200 > "$OUT/errors-device.txt" || true
  cat "$OUT/errors-device.txt"
  exit 1
fi

APP="build/device/Build/Products/Release-iphoneos/Forma.app"
test -d "$APP"
rm -rf build/ipa
mkdir -p build/ipa/Payload
cp -R "$APP" build/ipa/Payload/
# Вшиваем entitlements (HealthKit для браслета) ad-hoc подписью: программы переподписи
# (ESign, Feather, Sideloadly) видят, какие права нужны приложению. Файл кладём рядом с IPA.
if [ -f Config/Forma.entitlements ]; then
  codesign --force --sign - --timestamp=none --entitlements Config/Forma.entitlements \
    build/ipa/Payload/Forma.app && echo "entitlements вшиты" || echo "ad-hoc подпись не удалась — IPA без entitlements"
  cp Config/Forma.entitlements "$OUT/Forma.entitlements"
fi
(cd build/ipa && zip -qry ../Forma-unsigned.ipa Payload)
cp build/Forma-unsigned.ipa "$OUT/Forma-unsigned.ipa"
ls -la "$OUT/Forma-unsigned.ipa"
