#!/bin/bash
# Boots a simulator, installs the Debug build and captures every screen with a fixed data set and clock.
set -euo pipefail
APP="$1"; OUT="$2"; mkdir -p "$OUT"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE=com.izsukesinti.app
UDID=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
d=json.load(sys.stdin)["devices"]
phones=[x for k,v in sorted(d.items()) if "iOS" in k for x in v if x["name"].startswith("iPhone") and "Pro" in x["name"]]
print(phones[-1]["udid"])')
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time "16:30" --batteryState charged --batteryLevel 100 --cellularBars 4 || true
xcrun simctl install "$UDID" "$APP"
# Lets the first-boot system banners come and go before anything is captured.
sleep 90

export SIMCTL_CHILD_IZSU_FIXTURE="$ROOT/IzsuKit/Tests/IzsuKitTests/Fixtures/sayfa.rsc"
export SIMCTL_CHILD_IZSU_NOW="2026-12-30T16:30:00+03:00"

shot() { # name screen follow appearance
  xcrun simctl terminate "$UDID" $BUNDLE 2>/dev/null || true
  xcrun simctl ui "$UDID" appearance "$4"
  SIMCTL_CHILD_IZSU_SCREEN="$2" SIMCTL_CHILD_IZSU_FOLLOW="$3" xcrun simctl launch "$UDID" $BUNDLE -AppleLanguages "(tr)" -AppleLocale tr_TR
  sleep "${WAIT:-6}"
  xcrun simctl io "$UDID" screenshot "$OUT/$1.png"
}
WAIT=15 shot 01-bugun-takipli today "2056:41133" light
shot 02-bugun-genel today "" light
shot 03-kesintiler list "2056" light
WAIT=15 shot 04-harita map "" light
shot 05-detay detail "" light
shot 06-takip follow "2056:41133,1703" light
shot 07-bugun-koyu today "2056:41133" dark
shot 08-kesintiler-koyu list "" dark
# Real network, real clock: proves the app can read izsu.gov.tr from iOS. The result changes run to run.
unset SIMCTL_CHILD_IZSU_FIXTURE SIMCTL_CHILD_IZSU_NOW
WAIT=20 shot 09-canli today "" light
# Half-size copies keep the repository light.
for f in "$OUT"/*.png; do sips -Z 1300 "$f" >/dev/null; done
