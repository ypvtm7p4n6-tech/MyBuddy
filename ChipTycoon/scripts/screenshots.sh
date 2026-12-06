#!/bin/bash
# Maakt screenshots van alle schermen in de iPad- en iPhone-simulator (demo-modus met voorbeeldspel).
# Gebruik (in de map ChipTycoon): scripts/screenshots.sh [uitvoermap]
set -euo pipefail
OUT="${1:-screenshots}"
mkdir -p "$OUT"
BUNDLE="nl.chiptycoon.app"

udid_for() {
  xcrun simctl list devices available | grep -E "$1" | head -1 | grep -oE '[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}' || true
}
IPHONE=$(udid_for "iPhone 1[0-9] Pro \(")
IPAD=$(udid_for "iPad Pro")
echo "iPhone=$IPHONE ipad=$IPAD"

xcodebuild -project ChipTycoon.xcodeproj -scheme ChipTycoon -destination "id=$IPHONE" \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E "error:|BUILD (SUCCEEDED|FAILED)" || true
APP=$(find build/Build/Products -maxdepth 3 -name ChipTycoon.app | head -1)
echo "app=$APP"

shoot() { # udid label name args...
  local udid="$1" label="$2" name="$3"; shift 3
  xcrun simctl terminate "$udid" "$BUNDLE" 2>/dev/null || true
  xcrun simctl launch "$udid" "$BUNDLE" "$@" >/dev/null
  sleep 3
  xcrun simctl io "$udid" screenshot "$OUT/${label}-${name}.png" >/dev/null
}

for entry in "$IPAD:ipad" "$IPHONE:iphone"; do
  udid="${entry%%:*}"; label="${entry##*:}"
  [ -n "$udid" ] || continue
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl ui "$udid" appearance dark || true
  xcrun simctl install "$udid" "$APP"
  shoot "$udid" "$label" start
  if [ "$label" = "ipad" ]; then
    for sec in overview products research fab divisions company market timeline finance news; do
      shoot "$udid" "$label" "$sec" -ct-demo 2005 -ct-section "$sec"
    done
  else
    for tab in 0 1 2 3 4; do
      shoot "$udid" "$label" "tab$tab" -ct-demo 2005 -ct-tab "$tab"
    done
  fi
done
ls "$OUT"
