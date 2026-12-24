#!/bin/bash
# 시뮬레이터에서 앱을 열어 화면을 찍는다. 먼저 build 폴더에 시뮬레이터용으로 빌드해 두어야 한다.
set -euo pipefail
APP=kr.maenmom.squat.r7k2q
mkdir -p screens

device() { xcrun simctl list devices available | grep -E "$1" | tail -1 | grep -oE '[0-9A-F-]{36}'; }
WATCH=$(device 'Apple Watch Series .*4[56]mm')
SMALL=$(device 'Apple Watch SE.*40mm')
PHONE=$(device 'iPhone 1[6-9] Pro \(')
for id in $WATCH $SMALL $PHONE; do xcrun simctl boot "$id" & done; wait
for id in $WATCH $SMALL $PHONE; do xcrun simctl bootstatus "$id" >/dev/null & done; wait

for id in $WATCH $SMALL; do xcrun simctl install "$id" build/Build/Products/Debug-watchsimulator/SquatWatch.app; done
xcrun simctl install "$PHONE" build/Build/Products/Debug-iphonesimulator/SquatPhone.app

shot() { xcrun simctl io "$1" screenshot "screens/$2.png" 2>/dev/null; }

watch() { # 기기 이름
  local id=$1 name=$2 app=$APP.watchkitapp
  run() { xcrun simctl launch --terminate-running-process "$id" $app "$@" >/dev/null; }
  run; sleep 8; shot "$id" "$name-1-start"
  # 5개 × 2세트, 휴식 20초. 가짜 움직임을 실제 카운트 코드로 센다.
  run -autostart YES -reps 5 -sets 2 -rest 20
  sleep 14; shot "$id" "$name-2-count"
  sleep 11; shot "$id" "$name-3-rest"
  sleep 40; shot "$id" "$name-4-summary"
  run -autostart YES -page zone; sleep 25; shot "$id" "$name-5-zone"
  run -autostart YES -page control; sleep 8; shot "$id" "$name-6-control"
}
phone() {
  run() { xcrun simctl launch --terminate-running-process "$PHONE" $APP "$@" >/dev/null; }
  run; sleep 8; shot "$PHONE" phone-0-empty
  run -sample YES; sleep 5; shot "$PHONE" phone-1-home
  run -sample YES -screen detail; sleep 5; shot "$PHONE" phone-2-detail
  run -sample YES -screen settings; sleep 5; shot "$PHONE" phone-3-settings
}
watch "$WATCH" watch & watch "$SMALL" small & phone & wait
ls screens
