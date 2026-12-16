#!/usr/bin/env bash
# Takes the Google Play screenshots on a real phone with Maestro. See README.md.
#   DEMO_EMAIL=… DEMO_PASSWORD=… store/screenshots/capture.sh [he] [en]
# For each language: reset and fill the demo account (seed.ts), drive the app
# (flows/capture.yaml), share a link into it from the home screen. Raw shots go
# to store/screenshots/raw/<lang>/; scripts/frame-screenshots.mjs frames them.
set -euo pipefail
cd "$(dirname "$0")/../.."   # apps/app
here=store/screenshots
langs=("$@")
[ ${#langs[@]} -gt 0 ] || langs=(he en)   # English last: the account stays in English for Play review

: "${DEMO_EMAIL:?set DEMO_EMAIL (the demo account)}"
: "${DEMO_PASSWORD:?set DEMO_PASSWORD}"
# The Android SDK and Maestro where setup-emulator.sh puts them.
export ANDROID_HOME=${ANDROID_HOME:-$HOME/android-sdk}
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$HOME/.maestro/bin:$PATH"
for tool in adb maestro node pnpm; do
  command -v "$tool" >/dev/null || { echo "missing: $tool (see $here/README.md)"; exit 1; }
done
maestro_version=$(maestro --version 2>/dev/null | tail -1)
if [ "$(printf '%s\n2.7.0\n' "$maestro_version" | sort -V | head -1)" != 2.7.0 ]; then
  echo "Maestro $maestro_version can't type Hebrew; need 2.7.0 or newer (maestro upgrade)"; exit 1
fi
# A phone over USB if one is connected, otherwise the emulator (setup-emulator.sh makes it).
avd=${AVD:-fwdme}
started_emulator=
devices=$(adb devices | grep -c 'device$' || true)
if [ "$devices" = 0 ]; then
  command -v emulator >/dev/null || { echo "no phone connected and no emulator; run $here/setup-emulator.sh"; exit 1; }
  echo "starting the $avd emulator"
  # /dev/kvm belongs to the kvm group; a shell from before joining it can still use it through sg.
  emu="emulator -avd $avd -no-window -no-audio -no-boot-anim -gpu swiftshader_indirect -no-snapshot-save"
  if [ -w /dev/kvm ]; then $emu >/dev/null 2>&1 & else sg kvm -c "$emu" >/dev/null 2>&1 & fi
  started_emulator=1
  adb wait-for-device
  until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do sleep 2; done
  # Drawn in software, System UI is slow to settle after boot and may show "isn't responding".
  # Hide such dialogs from now on, close one that's up ("Wait"), and wait until it's calm.
  adb shell settings put global hide_error_dialogs 1
  calm=0
  for _ in $(seq 1 60); do
    focus=$(adb shell dumpsys window | grep -m1 mCurrentFocus || true)
    case "$focus" in
      *"Not Responding"*) calm=0; adb shell input tap 322 1368 ;;   # "Wait" on a 1080 x 2400 screen
      *Window*) calm=$((calm + 1)); [ $calm -ge 3 ] && break ;;
      *) calm=0 ;;
    esac
    sleep 2
  done
elif [ "$devices" != 1 ]; then
  echo "more than one device connected (adb devices); keep only one"; exit 1
fi
if [ -n "${APK:-}" ]; then adb install -r "$APK" >/dev/null; fi
adb shell pm path app.fwdme.mobile >/dev/null || { echo "Fwd:Me isn't installed; pass APK=path/to/build.apk"; exit 1; }

# A clean status bar: 12:00, full battery, full Wi-Fi, no notifications. Applied before
# each language too, in case System UI restarted in between.
demo() { adb shell am broadcast -a com.android.systemui.demo -e command "$@" >/dev/null; }
clean_status_bar() {
  adb shell settings put global sysui_demo_allowed 1
  demo enter
  demo clock -e hhmm 1200
  demo battery -e level 100 -e plugged false
  demo network -e wifi show -e level 4 -e fully true
  demo network -e mobile hide
  demo network -e airplane hide
  demo notifications -e visible false
}
trap 'demo exit; [ -z "$started_emulator" ] || adb emu kill >/dev/null 2>&1' EXIT

work=$(mktemp -d)
for lang in "${langs[@]}"; do
  echo "== $lang"
  pnpm exec jiti "$here/seed.ts" "$lang"
  clean_status_bar

  # Labels the flows tap or wait for, from src/lib/i18n.tsx and demo.json.
  args=()
  while IFS= read -r line; do args+=(-e "$line"); done < <(node -e '
    const demo = require("./store/screenshots/demo.json");
    const lang = process.argv[1];
    const ui = {
      en: { SAVE_LINK: "Save a link", VIEW_GRID: "Grid", BOARDS: "Boards", SEARCH_PLACEHOLDER: "Search your library…", SHARE_SAVED: "Saved to Fwd:Me" },
      he: { SAVE_LINK: "שמירת קישור", VIEW_GRID: "רשת", BOARDS: "לוחות", SEARCH_PLACEHOLDER: "חיפוש בספרייה…", SHARE_SAVED: "נשמר ב-Fwd:Me" },
    }[lang];
    const comment = (url) => demo.links.find((l) => l.url === url)[lang];
    // Matches text that contains s: cards show comments in quotation marks.
    const regex = (s) => ".*" + s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + ".*";
    const vars = {
      ...ui,
      DETAIL_COMMENT: regex(comment(demo.detail)),
      SEARCH_QUERY: demo.search[lang],
      SEARCH_EXPECT: regex(comment(demo.boards[0].links[0])),
      BOARD_NAME: regex(demo.boards[0][lang]),
    };
    for (const [k, v] of Object.entries(vars)) console.log(`${k}=${v}`);
  ' "$lang")

  args+=(-e "DEMO_EMAIL=$DEMO_EMAIL" -e "DEMO_PASSWORD=$DEMO_PASSWORD")
  maestro test --test-output-dir "$work/$lang" "${args[@]}" "$here/flows/capture.yaml"

  mkdir -p "$here/raw/$lang"
  # The share screen, like a share from another app: Fwd:Me closed, home screen up. It
  # closes itself 4 seconds after saving, too fast for Maestro here, so take screenshots
  # back to back for a while and keep the one that shows it.
  adb shell am force-stop app.fwdme.mobile
  adb shell input keyevent KEYCODE_HOME
  sleep 2
  # Fwd:Me ignores a share identical to the last one it handled (Android hands a share back
  # when the app is reopened), so make each one unique; the app strips utm_ when saving.
  share_url="$(node -p 'require("./store/screenshots/demo.json").share')?utm_source=store-shot-$lang-$(date +%s)"
  adb shell am start -a android.intent.action.SEND -t text/plain \
    --es android.intent.extra.TEXT "'$share_url'" -p app.fwdme.mobile >/dev/null
  burst="$work/$lang-share"
  mkdir -p "$burst"
  for i in $(seq -w 1 40); do adb exec-out screencap -p > "$burst/$i.png"; done
  node "$here/pick-share-frame.cjs" "$burst" "$here/raw/$lang/01-share.png" || echo "missed the share screen ($lang); rerun this language"

  find "$work/$lang" -name '0[0-9]-*.png' -exec cp {} "$here/raw/$lang/" \;
  ls "$here/raw/$lang"
done

if command -v docker >/dev/null; then
  docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD/../..":/repo -w /repo/apps/app \
    mcr.microsoft.com/playwright:v1.64.1-noble node scripts/frame-screenshots.mjs
else
  echo "Raw screenshots are in $here/raw/. Frame them with scripts/frame-screenshots.mjs (see README.md)."
fi
