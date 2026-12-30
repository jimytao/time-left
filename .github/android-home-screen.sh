#!/usr/bin/env bash
# Runs the home screen test directly, because Gradle would uninstall the app and its screenshots afterwards.
set -e
files=/sdcard/Android/data/com.jimytao.timeleft/files
adb install -r "$(find apks -name 'app-debug.apk')"
adb install -r "$(find apks -name '*androidTest.apk')"
adb shell am instrument -w com.jimytao.timeleft.test/androidx.test.runner.AndroidJUnitRunner | tee result.txt
mkdir -p shots
adb pull $files/. shots || true
adb shell cmd uimode night yes || true
adb shell am start -W -n com.jimytao.timeleft/.MainActivity; sleep 3
adb exec-out screencap -p > shots/5-app-dark.png
adb shell input keyevent KEYCODE_HOME; sleep 3
adb exec-out screencap -p > shots/6-home-dark.png
grep -q '^OK (' result.txt
