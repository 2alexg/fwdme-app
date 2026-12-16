#!/usr/bin/env bash
# One-time setup for taking the store screenshots on a Linux server instead of a phone:
# Java 17, the Android SDK in ~/android-sdk, a Pixel 7 emulator (Android 15, 1080 x 2400)
# named "fwdme", and Maestro in ~/.maestro. Changes no shell profile.
# Needs hardware virtualization (/dev/kvm). On Google Cloud: turn on nested virtualization
# for the VM (Intel machine types, not E2), see README.md.
set -euo pipefail
[ -e /dev/kvm ] || { echo "no /dev/kvm: turn on nested virtualization first"; exit 1; }

sudo apt-get update -qq
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq openjdk-17-jdk-headless unzip \
  libx11-6 libx11-xcb1 libxcb1 libpulse0 libnss3 libxcomposite1 libxcursor1 libxdamage1 libxi6 \
  libxtst6 libxrandr2 libgl1 libegl1 libxkbfile1 libbsd0 >/dev/null
# Takes effect at the next login; capture.sh uses `sg kvm` until then.
id -nG | grep -qw kvm || sudo usermod -aG kvm "$USER"

export ANDROID_HOME=$HOME/android-sdk
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if [ ! -x "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" ]; then
  zip=$(curl -s https://dl.google.com/android/repository/repository2-3.xml | grep -o 'commandlinetools-linux-[0-9]*_latest.zip' | sort -V | tail -1)
  curl -fsSLo "$tmp/tools.zip" "https://dl.google.com/android/repository/$zip"
  unzip -q "$tmp/tools.zip" -d "$tmp"
  mkdir -p "$ANDROID_HOME/cmdline-tools"
  mv "$tmp/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
fi
sdk=$ANDROID_HOME/cmdline-tools/latest/bin
yes | "$sdk/sdkmanager" --licenses >/dev/null || true
"$sdk/sdkmanager" --install platform-tools emulator "system-images;android-35;google_apis;x86_64" >/dev/null

if [ ! -d "$HOME/.android/avd/fwdme.avd" ]; then
  echo no | "$sdk/avdmanager" create avd -n fwdme -k "system-images;android-35;google_apis;x86_64" -d pixel_7 >/dev/null
  sed -i '/^hw.ramSize=/d' "$HOME/.android/avd/fwdme.avd/config.ini"
  printf 'hw.ramSize=4096\ndisk.dataPartition.size=6G\nhw.keyboard=no\n' >> "$HOME/.android/avd/fwdme.avd/config.ini"
fi

# Maestro from its GitHub release (its installer script edits shell profiles).
curl -fsSL https://github.com/mobile-dev-inc/maestro/releases/latest/download/maestro.zip -o "$tmp/maestro.zip"
unzip -q "$tmp/maestro.zip" -d "$tmp/m"
rm -rf "$HOME/.maestro/bin" "$HOME/.maestro/lib"
mkdir -p "$HOME/.maestro"
cp -r "$tmp/m/maestro/"* "$HOME/.maestro/"
echo "ready: Maestro $("$HOME/.maestro/bin/maestro" --version 2>/dev/null | tail -1), emulator 'fwdme'"
