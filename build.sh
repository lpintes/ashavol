#!/bin/sh
# Builds ashavol.apk without Gradle. Works on Linux and in Git Bash on Windows.
#
# Needs a JDK (17 or newer) and an Android SDK with any stable build-tools and
# platform 35 or newer. Optional environment variables:
#   ANDROID_HOME         SDK directory (ANDROID_SDK_ROOT works too)
#   JAVA_HOME            JDK directory, otherwise javac is taken from PATH
#   BUILD_TOOLS_VERSION  e.g. 36.0.0, default: the newest installed
#   ANDROID_PLATFORM     e.g. android-36, default: the newest installed
set -e
cd "$(dirname "$0")"

MIN_API=33       # keep equal to minSdkVersion in AndroidManifest.xml
MIN_PLATFORM=35  # targetSdkVersion, the oldest platform to compile against

die() {
  echo "build.sh: $*" >&2
  exit 1
}

# Windows variables hold C:\... paths, the shell needs /c/...
unix_path() {
  if command -v cygpath >/dev/null 2>&1; then cygpath -u "$1"; else echo "$1"; fi
}

case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) EXE=.exe BAT=.bat ;;
  *) EXE='' BAT='' ;;
esac

if [ -n "$JAVA_HOME" ]; then
  PATH="$(unix_path "$JAVA_HOME")/bin:$PATH"
  export PATH
fi
for tool in javac jar keytool; do
  command -v $tool >/dev/null 2>&1 || die "$tool not found, install a JDK or set JAVA_HOME"
done

SDK=${ANDROID_HOME:-$ANDROID_SDK_ROOT}
[ -n "$SDK" ] || die "set ANDROID_HOME to the Android SDK directory"
SDK=$(unix_path "$SDK")
[ -d "$SDK" ] || die "no Android SDK in $SDK"

# The patterns skip previews (37.0.0-rc1) and extension platforms (android-36-ext18).
BUILD_TOOLS_VERSION=${BUILD_TOOLS_VERSION:-$(ls "$SDK/build-tools" 2>/dev/null |
  grep -E '^[0-9]+(\.[0-9]+)*$' | sort -V | tail -n 1)}
[ -n "$BUILD_TOOLS_VERSION" ] ||
  die "no build-tools in $SDK, run: sdkmanager$BAT \"build-tools;36.0.0\""
ANDROID_PLATFORM=${ANDROID_PLATFORM:-$(ls "$SDK/platforms" 2>/dev/null |
  grep -E '^android-[0-9]+(\.[0-9]+)*$' | sort -V | tail -n 1)}
[ -n "$ANDROID_PLATFORM" ] ||
  die "no platform in $SDK, run: sdkmanager$BAT \"platforms;android-36\""

api=${ANDROID_PLATFORM#android-}
[ "${api%%.*}" -ge "$MIN_PLATFORM" ] ||
  die "$ANDROID_PLATFORM is too old, need android-$MIN_PLATFORM or newer"

BT=$SDK/build-tools/$BUILD_TOOLS_VERSION
JAR=$SDK/platforms/$ANDROID_PLATFORM/android.jar
[ -d "$BT" ] || die "missing $BT"
[ -f "$JAR" ] || die "missing $JAR"
echo "build-tools $BUILD_TOOLS_VERSION, $ANDROID_PLATFORM, $(javac -version 2>&1)"

rm -rf out && mkdir -p out/classes out/dex
javac --release 11 -classpath "$JAR" -d out/classes $(find src -name '*.java')
"$BT/d8$BAT" --min-api "$MIN_API" --lib "$JAR" --output out/dex $(find out/classes -name '*.class')
"$BT/aapt2$EXE" link -o out/base.apk --manifest AndroidManifest.xml -I "$JAR"
(cd out/dex && jar uf ../base.apk classes.dex)
"$BT/zipalign$EXE" -f 4 out/base.apk out/aligned.apk
if [ ! -f debug.keystore ]; then
  keytool -genkeypair -keystore debug.keystore -storepass android -keypass android \
    -alias debug -keyalg RSA -validity 10000 -dname "CN=debug"
fi
"$BT/apksigner$BAT" sign --ks debug.keystore --ks-pass pass:android --out ashavol.apk out/aligned.apk
echo built ashavol.apk
