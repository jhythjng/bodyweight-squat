#!/bin/bash
# 시뮬레이터에서 앱을 열어 화면을 찍는다. 먼저 build 폴더에 시뮬레이터용으로 빌드해 두어야 한다.
# 폰은 -fake YES로 가짜 워치를 쓴다. 가짜 움직임을 실제 카운트 코드로 센다.
set -euo pipefail
APP=kr.maenmom.squat.r7k2q
mkdir -p screens

device() { xcrun simctl list devices available | grep -E "$1" | tail -1 | grep -oE '[0-9A-F-]{36}'; }
WATCH=$(device 'Apple Watch Series .*4[56]mm')
PHONE=$(device 'iPhone 1[6-9] Pro \(')
for id in $WATCH $PHONE; do xcrun simctl boot "$id" & done; wait
for id in $WATCH $PHONE; do xcrun simctl bootstatus "$id" >/dev/null & done; wait

xcrun simctl install "$WATCH" build/Build/Products/Debug-watchsimulator/SquatWatch.app
xcrun simctl install "$PHONE" build/Build/Products/Debug-iphonesimulator/SquatPhone.app

shot() { # 기기 앱 이름 기다릴시간 인자…
  local id=$1 app=$2 name=$3 wait=$4; shift 4
  xcrun simctl launch --terminate-running-process "$id" "$app" "$@" >/dev/null
  sleep "$wait"
  xcrun simctl io "$id" screenshot "screens/$name.png" 2>/dev/null
}
phone() { shot "$PHONE" $APP "$1" "$2" -sample YES -fake YES "${@:3}"; }

shot "$WATCH" $APP.watchkitapp watch 8 &
phone home 8 -page home -theme sky
phone squat 4 -page squat -theme water
phone programs 4 -page programs -theme wood
phone days 4 -page days -theme city
phone settings 4 -page settings -theme sky
phone stats 4 -page stats -theme water
phone level 4 -page level -theme wood
phone medals 4 -page medals -theme city
phone live-reps 14 -run reps -reps 10 -theme sky
phone live-interval 14 -run interval -work 30 -theme water
phone live-time 14 -run time -theme wood
phone live-free 14 -run free -theme city
phone paused 13 -run reps -reps 10 -theme wood -after 11 -press pause
phone lost 21 -run reps -reps 30 -theme sky -after 11 -press lose
phone rest 24 -run reps -reps 5 -rest 60 -theme water
phone confirm 13 -run reps -reps 10 -theme city -after 11 -press ask
phone done 21 -run reps -reps 30 -theme sky -after 15 -press stop
wait
ls screens
