#!/usr/bin/env bash
# Downloads Godot, runs the headless gameplay test, then exports an unsigned
# arm64 APK (build/unsigned) and the web build (build/web).
set -euo pipefail

game_version=$(cat release-version.txt)
[[ "$game_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
IFS=. read -r major minor patch <<<"$game_version"
code=$((major*1000000+minor*1000+patch))

version=4.7.2
tag="$version-stable"
editor="Godot_v${tag}_linux.x86_64"
templates="Godot_v${tag}_export_templates.tpz"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
base="https://github.com/godotengine/godot-builds/releases/download/$tag"
for asset in "$editor.zip" "$templates" SHA512-SUMS.txt; do
  curl --fail --silent --show-error --location --retry 3 "$base/$asset" -o "$work/$asset"
done
(
  cd "$work"
  for asset in "$editor.zip" "$templates"; do
    awk -v file="$asset" '$2 == file || $2 == "*" file {print}' SHA512-SUMS.txt > check
    test -s check
    sha512sum -c check
  done
  unzip -qo "$editor.zip"
)
godot="$work/$editor"
chmod +x "$godot"
install_dir="$HOME/.local/share/godot/export_templates/$version.stable"
mkdir -p "$install_dir" "$HOME/.config/godot" build/unsigned build/web
for t in android_release.apk web_nothreads_release.zip; do
  unzip -p "$work/$templates" "templates/$t" > "$install_dir/$t"
  test -s "$install_dir/$t"
done
cat > "$HOME/.config/godot/editor_settings-4.7.tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
SETTINGS

"$godot" --headless --editor --import
XDG_DATA_HOME="$work/test-user" "$godot" --headless --fixed-fps 60 --script tests/smoke.gd

sed -i "s|^version/code=.*|version/code=$code|;s|^version/name=.*|version/name=\"$game_version\"|" export_presets.cfg
sed -i "s|^config/version=.*|config/version=\"$game_version\"|" project.godot
tools_dir=$(dirname "$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -1)")
"$godot" --headless --export-release Android "$work/raw.apk"
"$tools_dir/zipalign" -P 16 -f 4 "$work/raw.apk" build/unsigned/PixelHero-unsigned.apk
"$tools_dir/aapt" dump badging build/unsigned/PixelHero-unsigned.apk | grep -Fq "package: name='com.jjongjjongs.pixelhero'"
# The in-app updater needs these to download and hand the APK to the installer.
for perm in INTERNET REQUEST_INSTALL_PACKAGES; do
  "$tools_dir/aapt" dump permissions build/unsigned/PixelHero-unsigned.apk | grep -Fq "android.permission.$perm"
done
"$godot" --headless --export-release Web build/web/index.html
test -s build/web/index.wasm
