#!/bin/bash
# Drives the installed app on a running emulator and keeps pictures of each step in android/build/shots.
# Usage: try.sh BOOK
set -uo pipefail
cd "$(dirname "$0")/.."
shots=android/build/shots
app=io.github.foreswearer.rreader
mkdir -p "$shots"
n=0
shot() { sleep "${2:-2}"; adb exec-out screencap -p > "$shots/$(printf %02d $n)-$1.png"; n=$((n + 1)); }
finish() { adb logcat -d > "$shots/log.txt"; }
trap finish EXIT
alive() { adb shell pidof $app > /dev/null || { echo "FAILED: the app is not running after: $1"; exit 1; }; }

adb shell getprop ro.product.cpu.abilist
adb install -r android/build/rreader.apk || exit 1
adb logcat -c
adb shell am start -W -n $app/.MainActivity
shot empty-shelf 6; alive "starting"

name=$(basename "$1")
adb push "$1" "/sdcard/Download/$name"
adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d "file:///sdcard/Download/$name" > /dev/null
adb shell content call --uri content://media --method scan_volume --arg external_primary > /dev/null
sleep 3
id=$(adb shell "content query --uri content://media/external/file --projection _id --where \"_display_name='$name'\"" | sed -n 's/.*_id=\([0-9]*\).*/\1/p' | head -1)
echo "media id: $id"
adb shell am start -W -a android.intent.action.VIEW -t application/epub+zip -d "content://media/external/file/$id" \
  --grant-read-uri-permission -n $app/.MainActivity
shot first-page 5; alive "opening a book"

read -r w h < <(adb shell wm size | sed -n 's/.*: \([0-9]*\)x\([0-9]*\)/\1 \2/p' | tail -1)
at() { adb shell input tap $((w * $1 / 100)) $((h * $2 / 100)); }
at 80 50; shot tapped-next
adb shell input swipe $((w * 80 / 100)) $((h / 2)) $((w * 20 / 100)) $((h / 2)) 200; shot swiped-next
adb shell input swipe $((w * 20 / 100)) $((h / 2)) $((w * 80 / 100)) $((h / 2)) 200; shot swiped-back
at 24 8; shot index
at 40 45; shot chapter-from-index; alive "the index"
at 24 8; sleep 1; at 50 16; sleep 2; adb shell input text whale; shot search 4; alive "search"
at 50 32; shot search-result 3
at 92 8; sleep 1; at 92 8; shot night
adb shell settings put system accelerometer_rotation 0; adb shell settings put system user_rotation 1; shot sideways 4
adb shell settings put system user_rotation 0; sleep 3; alive "rotating"
adb shell input keyevent BACK; shot back-to-shelf; alive "Back"
adb shell am force-stop $app; adb shell am start -W -n $app/.MainActivity; shot after-restart 5; alive "restarting"
at 30 22; shot reopened 4; alive "reopening from the shelf"
adb shell input keyevent BACK; sleep 2; at 50 32; shot picker 4
adb shell input keyevent BACK; sleep 2; alive "the file picker"
adb root > /dev/null; sleep 3
adb shell "ls -laR /data/data/$app/files; cat /data/data/$app/files/shelf.json"; echo
echo "--- what the app logged"; adb logcat -d -s rreader:V | tail -12; echo "--- refused"; adb logcat -d | grep "avc:.*rreader" | tail -5
adb logcat -d | grep -iE "FATAL|rreader|libblood|DEBUG  " | grep -v " D " | tail -30
echo "all steps ran"
