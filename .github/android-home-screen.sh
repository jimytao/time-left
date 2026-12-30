#!/usr/bin/env bash
# Runs the home screen test directly, because Gradle would uninstall the app and its screenshots afterwards.
set -e
files=/sdcard/Android/data/com.jimytao.timeleft/files
# ZONE is where it is nine in the morning now.
adb shell settings put global auto_time_zone 0
is_morning() { sleep 2; adb shell date; case $(adb shell date +%H | tr -d '\r') in 09|10) ;; *) return 1 ;; esac; }
adb shell cmd alarm set-timezone "$ZONE" || true
if ! is_morning; then
  adb root; adb wait-for-device; adb shell cmd alarm set-timezone "$ZONE"; adb unroot; adb wait-for-device
  is_morning
fi
adb install -r "$(find apks -name 'app-debug.apk')"
adb install -r "$(find apks -name '*androidTest.apk')"
# A fresh emulator is busy for a while, and its launcher may hang in that time.
adb shell settings put global hide_error_dialogs 1
adb shell input keyevent KEYCODE_HOME; sleep 30
adb shell am instrument -w com.jimytao.timeleft.test/androidx.test.runner.AndroidJUnitRunner | tee result.txt
mkdir -p shots
adb pull $files/. shots || true
adb logcat -d > shots/logcat.txt || true
adb shell cmd uimode night yes || true
adb shell am start -W -n com.jimytao.timeleft/.MainActivity; sleep 3
adb exec-out screencap -p > shots/5-app-dark.png
adb shell input keyevent KEYCODE_HOME; sleep 3
adb exec-out screencap -p > shots/6-home-dark.png
grep -q '^OK (' result.txt

# The release build is optimised, so check that it starts and still draws the widget that is on the home screen.
adb logcat -c
adb install -r "$(find apks -name app-release.apk)"
adb shell am start -W -n com.jimytao.timeleft/.MainActivity; sleep 3
adb exec-out screencap -p > shots/7-release-app.png
adb shell pidof com.jimytao.timeleft
adb shell input keyevent KEYCODE_HOME; sleep 4
on_screen() { adb shell uiautomator dump /sdcard/home.xml >/dev/null; adb shell cat /sdcard/home.xml | grep -qE 'text="(Until|Past) '; }
on_screen || { adb shell input swipe 950 1200 100 1200; sleep 2; on_screen; }
adb exec-out screencap -p > shots/8-release-home.png
! adb logcat -d | grep -A8 'FATAL EXCEPTION'
echo RELEASE BUILD OK
