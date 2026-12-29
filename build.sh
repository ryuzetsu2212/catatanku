#!/bin/bash
set -e
set -o pipefail
APP="$(cd "$(dirname "$0")" && pwd)"
PROJECT="$APP/project"
BUILD="$APP/build"
SDK="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-/opt/android-sdk}}"
TOOLS="${TOOLS_DIR:-$HOME/workspace/grabvideo-app/tools}"
BT="${BUILD_TOOLS_DIR:-$( [ -d "$TOOLS/bt/android-14" ] && echo "$TOOLS/bt/android-14" || echo "$SDK/build-tools/34.0.0" )}"
PLAT="${ANDROID_JAR:-$( [ -f "$TOOLS/plat/android-34/android.jar" ] && echo "$TOOLS/plat/android-34/android.jar" || echo "$SDK/platforms/android-34/android.jar" )}"
LIBS="${LIBS_DIR:-$HOME/workspace/grabvideo-app/libs}"
KOTLINC="${KOTLINC_BIN:-$(command -v kotlinc || echo "$TOOLS/kotlinc/bin/kotlinc")}"
KEYSTORE="${KEYSTORE_PATH:-$HOME/workspace/grabvideo-app/debug.keystore}"
KS_PASS="${KEYSTORE_PASS:-pass:android}"
if [ -d "$TOOLS/jdk-17.0.11+9" ]; then
  export JAVA_HOME="$TOOLS/jdk-17.0.11+9"
  export PATH="$JAVA_HOME/bin:$PATH"
fi

rm -rf "$BUILD"
mkdir -p $BUILD/gen $BUILD/classes $BUILD/dex

echo "=== aapt2 compile ==="
$BT/aapt2 compile --dir $PROJECT/app/src/main/res -o $BUILD/compiled_res.zip

echo "=== aapt2 link ==="
$BT/aapt2 link -o $BUILD/base.apk \
  --manifest $PROJECT/app/src/main/AndroidManifest.xml \
  --java $BUILD/gen \
  -I $PLAT \
  -A $PROJECT/app/src/main/assets \
  --min-sdk-version 26 --target-sdk-version 34 \
  --version-code 49 --version-name 1.11.0 \
  $BUILD/compiled_res.zip

echo "=== kotlinc ==="
find $PROJECT/app/src/main/java -name "*.kt" > $BUILD/sources.txt
find $BUILD/gen -name "*.java" >> $BUILD/sources.txt
CP="$PLAT:$LIBS/kotlin-stdlib.jar"
"$KOTLINC" -cp "$CP" -d $BUILD/classes @$BUILD/sources.txt 2>&1 | head -20

echo "=== d8 ==="
$BT/d8 --lib $PLAT \
  --output $BUILD/dex \
  $(find $BUILD/classes -name "*.class") \
  $LIBS/kotlin-stdlib.jar 2>&1 | head -20

echo "=== package APK ==="
cp $BUILD/base.apk $BUILD/app-unsigned.apk
cd $BUILD/dex && zip -q -r $BUILD/app-unsigned.apk classes.dex && cd $APP

echo "=== zipalign ==="
$BT/zipalign -f 4 $BUILD/app-unsigned.apk $BUILD/app-aligned.apk

echo "=== apksigner ==="
$BT/apksigner sign --ks "$KEYSTORE" --ks-pass "$KS_PASS" \
  --out $BUILD/CatatanKu-v1.11.0.apk $BUILD/app-aligned.apk

echo "=== verify ==="
$BT/apksigner verify --print-certs $BUILD/CatatanKu-v1.11.0.apk | head -5
$BT/aapt2 dump badging $BUILD/CatatanKu-v1.11.0.apk | head -6

ls -lh $BUILD/CatatanKu-v1.11.0.apk
