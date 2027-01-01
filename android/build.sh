#!/bin/bash
# Builds rreader.apk. Needs Blood 0.0.30, a JDK (17 or newer), and the Android SDK and NDK:
#   ANDROID_HOME       the SDK, with a platform (34 or newer) and build-tools
#   ANDROID_NDK_HOME   the NDK, release 27 or newer
set -euo pipefail
cd "$(dirname "$0")/.."
blood_tag=v0.0.30
out=android/build
: "${ANDROID_HOME:?set ANDROID_HOME to the Android SDK}"
: "${ANDROID_NDK_HOME:?set ANDROID_NDK_HOME to the Android NDK}"
tools=$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)
platform=$(ls -d "$ANDROID_HOME"/platforms/android-[0-9]* | grep -E 'android-[0-9]+$' | sort -V | tail -1)
echo "using $tools and $platform"

# Blood's Android host is C and Java source that each app compiles into itself.
if [ ! -f "android/host/.$blood_tag" ]; then
  rm -rf android/host
  from=$(mktemp -d)
  git -C "$from" init -q
  git -C "$from" remote add origin https://github.com/anomalyco/blood
  git -C "$from" sparse-checkout set --no-cone /pkg/ui/android/ '/pkg/ui/*.h' /pkg/ui/mac/ui_types.h
  git -C "$from" fetch -q --depth 1 --filter=blob:none origin "refs/tags/$blood_tag"
  git -C "$from" checkout -q FETCH_HEAD
  mkdir -p android/host/android android/host/mac
  cp "$from"/pkg/ui/*.h android/host/
  cp "$from"/pkg/ui/mac/ui_types.h android/host/mac/
  cp -R "$from"/pkg/ui/android/host "$from"/pkg/ui/android/java "$from"/pkg/ui/android/AndroidApp.h android/host/android/
  rm -rf "$from" android/host/android/host/test_stubs
  touch "android/host/.$blood_tag"
fi

rm -rf "$out"
mkdir -p "$out"/{classes,dex,lib/arm64-v8a,gen}
blood build phone.open --emit cdylib --target android-arm64 -o "$out/lib/arm64-v8a/libphone.so"

"$tools/aapt2" compile --dir android/res -o "$out/res.zip"
"$tools/aapt2" link -o "$out/base.apk" -I "$platform/android.jar" --manifest android/AndroidManifest.xml \
  -A android/assets -0 ttf --java "$out/gen" --min-sdk-version 28 --target-sdk-version 35 \
  --version-code "${VERSION_CODE:-1}" --version-name 0.2.0 "$out/res.zip"
javac -nowarn -source 11 -target 11 -classpath "$platform/android.jar" -d "$out/classes" \
  $(find android/java android/host/android/java "$out/gen" -name '*.java')
"$tools/d8" --release --min-api 28 --lib "$platform/android.jar" --output "$out/dex" $(find "$out/classes" -name '*.class')

cp "$out/base.apk" "$out/unaligned.apk"
(cd "$out/dex" && zip -q ../unaligned.apk classes.dex)
# Stored, not compressed, so that Android can map the library straight from the APK.
(cd "$out" && zip -q -0 unaligned.apk lib/arm64-v8a/libphone.so)
"$tools/zipalign" -f -P 16 4 "$out/unaligned.apk" "$out/aligned.apk"
# The key is public, like every Android debug key. It lets one build install over the last, and
# proves nothing about who made it.
"$tools/apksigner" sign --ks android/debug.keystore --ks-pass pass:android --out "$out/rreader.apk" "$out/aligned.apk"
"$tools/apksigner" verify "$out/rreader.apk"
ls -l "$out/rreader.apk"
