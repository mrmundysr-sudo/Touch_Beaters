#!/usr/bin/env bash
# Run on a disposable, isolated CI virtual device only.
set -euo pipefail
: "${RUNNER_TEMP:?}" "${ANDROID_HOME:?}" "${PACKAGE:?}" "${GITHUB_ACTIONS:?}"
export PATH="$ANDROID_HOME/platform-tools:$PATH"
export ANDROID_USER_HOME="$RUNNER_TEMP/android-user"
export ANDROID_AVD_HOME="$ANDROID_USER_HOME/avd"
export LIBGL_ALWAYS_SOFTWARE=1
export DISPLAY=:98
Xvfb :98 -screen 0 1600x900x24 -nolisten tcp >"$RUNNER_TEMP/xvfb.log" 2>&1 &
trap 'adb emu kill >/dev/null 2>&1 || true' EXIT

# The old SwiftShader GLES implementation cannot link the canvas shaders.
# Use Mesa, with an ANGLE fallback on runners without host GL support.
for backend in lavapipe host swangle; do
  qa="build/qa/$backend"
  mkdir -p "$qa"
  args=()
  if [[ $backend == host ]]; then args=(-feature -Vulkan); fi
  "$ANDROID_HOME/emulator/emulator" -avd beater -no-audio -no-window -no-snapshot -no-boot-anim \
      -gpu "$backend" -no-metrics -camera-back none -camera-front none "${args[@]}" >"$qa/emulator.txt" 2>&1 &
  emulator_pid=$!
  sleep 5
  if ! kill -0 "$emulator_pid"; then tail -35 "$qa/emulator.txt"; continue; fi
  ready=0
  for i in {1..55}; do
    if ! kill -0 "$emulator_pid"; then break; fi
    if timeout 6 adb shell getprop sys.boot_completed 2>/dev/null | grep -q 1; then ready=1; break; fi
    sleep 2
  done
  if [[ $ready == 1 ]]; then
    adb shell input keyevent 82
    adb shell settings put secure immersive_mode_confirmations confirmed
    adb shell wm size 720x1560
    adb shell wm density 260
    adb install -r "$RUNNER_TEMP/smoke.apk"
    sleep 15
    adb logcat -c
    adb shell monkey -p "$PACKAGE" -c android.intent.category.LAUNCHER 1
    sleep 18
    # Some fresh Pixel AVDs leave a launcher ANR over a running game.
    # Only dismiss that specific system launcher on this disposable emulator.
    # An ANR from the app under test must still fail the job.
    for attempt in {1..10}; do
      focus=$(adb shell dumpsys window | grep 'mCurrentFocus' || true)
      echo "$focus"
      if [[ "$focus" == *"Application Not Responding: com.google.android.apps.nexuslauncher}"* ]]; then
        adb exec-out screencap -p > "$qa/launcher-dialog.png"
        adb shell am force-stop com.google.android.apps.nexuslauncher
      elif [[ "$focus" == *"Application Not Responding: $PACKAGE"* ]]; then
        echo "Touch Beaters is not responding"
        exit 1
      elif [[ "$focus" == *"$PACKAGE/"* ]]; then
        break
      fi
      sleep 3
    done
    adb exec-out screencap -p > "$qa/menu.png"
    if [[ "$focus" != *"$PACKAGE/"* ]]; then
      echo "Game did not receive focus"
      exit 1
    fi
    if adb logcat -d -s godot:E | grep 'Program linking failed'; then
      echo "Renderer unsupported on this virtual device. Retrying."
    else
      # Inspect the same overhead art the driver will see in the race.
      adb shell input tap 185 603
      sleep 3
      adb shell input tap 570 55
      sleep 3
      adb exec-out screencap -p > "$qa/lineup.png"
      adb shell input tap 1377 52
      sleep 3
      adb exec-out screencap -p > "$qa/lights.png"
      adb shell input tap 1340 347
      sleep 3
      adb exec-out screencap -p > "$qa/wedge.png"
      adb shell input tap 229 533
      sleep 4
      adb shell input tap 767 300
      sleep 3
      adb exec-out screencap -p > "$qa/paint-82.png"
      # Insets change with Android's cutout and navigation settings. Find
      # the white + in the right-hand strip of this 1560 x 720 capture.
      cat > "$RUNNER_TEMP/Plus.java" <<'JAVA'
import java.io.File;
import javax.imageio.ImageIO;
class Plus {
    public static void main(String[] args) throws Exception {
        var image = ImageIO.read(new File(args[0]));
        int left = 1510, right = 0;
        for (int x = 1360; x < 1510; ++x) {
            int pixel = image.getRGB(x, 192);
            if ((pixel & 255) > 200 && ((pixel >> 8) & 255) > 200 && ((pixel >> 16) & 255) > 200) {
                left = Math.min(left, x);
                right = x;
            }
        }
        if (right - left < 5 || right - left > 28) throw new AssertionError("Missing number button");
        System.out.println((left + right) / 2);
    }
}
JAVA
      plus_x=$(java -Djava.awt.headless=true "$RUNNER_TEMP/Plus.java" "$qa/paint-82.png")
      adb shell input tap "$plus_x" 194
      sleep 3
      adb exec-out screencap -p > "$qa/paint.png"
      if cmp -s "$qa/paint-82.png" "$qa/paint.png"; then
        echo "Race number tap had no visible effect"
        exit 1
      fi
      adb shell input tap 1100 646
      sleep 3
      adb exec-out screencap -p > "$qa/painted-garage.png"
      # Inspect only the throwaway debug build on this blank CI emulator.
      adb exec-out run-as "$PACKAGE" cat files/profile.json | python3 -c '
import json, sys
car = json.load(sys.stdin)["garage"]["wedge"]
assert car["number"] == "83" and car["paint"] == "24dcd0", car
print("Confirmed saved #83 and paint on Android")
'
      adb shell input tap 1197 54
      sleep 2
      adb exec-out screencap -p > "$qa/bomb-shop.png"
      adb shell input tap 104 55
      sleep 2
      adb shell input tap 1240 525
      sleep 3
      adb shell input tap 275 503
      sleep 3
      # First launch asks for a driver before race night.
      adb exec-out screencap -p > "$qa/drivers.png"
      adb shell input tap 1220 642
      sleep 5
      adb exec-out screencap -p > "$qa/events.png"
      adb shell input tap 1220 642
      sleep 5
      adb exec-out screencap -p > "$qa/intro.png"
      adb shell input tap 780 586
      sleep 10
      adb exec-out screencap -p > "$qa/start.png"
      adb shell input tap 1063 652
      sleep 1
      adb exec-out screencap -p > "$qa/blast.png"
      adb shell input swipe 174 641 175 641 340
      adb shell input tap 1403 649
      sleep 9
      adb exec-out screencap -p > "$qa/race.png"
      adb logcat -d | grep -iE 'godot|touchbeaters|Fatal exception' > "$qa/android.txt" || true
      if grep -Ei 'SCRIPT ERROR:|FATAL EXCEPTION:|Parse Error:|Shader compilation failed|Failed to load script|Program linking failed' "$qa/android.txt"; then exit 1; fi
      file "$qa"/*.png
      wc -c "$qa"/*.png
      if [[ $(wc -c <"$qa/menu.png") -gt 200000 && $(wc -c <"$qa/race.png") -gt 120000 ]] &&
         ! cmp -s "$qa/lineup.png" "$qa/lights.png" && ! cmp -s "$qa/lights.png" "$qa/wedge.png" &&
         ! cmp -s "$qa/wedge.png" "$qa/painted-garage.png" && ! cmp -s "$qa/paint.png" "$qa/painted-garage.png" &&
         ! cmp -s "$qa/menu.png" "$qa/events.png" && ! cmp -s "$qa/intro.png" "$qa/race.png" &&
         ! cmp -s "$qa/start.png" "$qa/race.png" &&
         adb shell pidof "$PACKAGE"; then
        echo "Rendered distinct screens with $backend"
        exit 0
      fi
      echo "No visible progress in captured images."
    fi
  fi
  tail -35 "$qa/emulator.txt"
  adb emu kill || true
  for i in {1..15}; do if ! kill -0 "$emulator_pid" 2>/dev/null; then break; fi; sleep 1; done
  if kill -0 "$emulator_pid" 2>/dev/null; then kill "$emulator_pid" || true; fi
  wait "$emulator_pid" || true
done
exit 1
