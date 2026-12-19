#!/usr/bin/env bash
# Build the signed release APK for pelvicfloortrainer, fail-closed.
#
# Usage: tools/qa/build_release_apk.sh <target-platforms> <output-apk-path>
#   e.g. tools/qa/build_release_apk.sh android-arm64 dist/pelvicfloortrainer-1.0.0+5-arm64-release.apk
#        tools/qa/build_release_apk.sh android-arm64,android-x64 dist/...-proof.apk
#
# Signing comes only from the same org secrets android_release.yml uses:
#   KEYSTORE_BASE64, KEYSTORE_STORE_PASSWORD, KEYSTORE_KEY_ALIAS
#   KEYSTORE_KEY_PASSWORD (optional: PKCS12 keystores use the store password)
# Optional, same names as android_release.yml:
#   RC_ANDROID_KEY, ADMOB_APP_ID_ANDROID
#
# android/app/build.gradle.kts falls back to DEBUG signing when
# android/key.properties is absent. That fallback must never ship, so this
# script refuses to build without the secrets, and afterwards verifies the
# APK signer is not the Android Debug certificate. Secret values are never
# printed; only missing secret NAMES are reported.
set -euo pipefail

TARGET_PLATFORMS="${1:?usage: build_release_apk.sh <target-platforms> <output-apk-path>}"
OUTPUT_APK="${2:?usage: build_release_apk.sh <target-platforms> <output-apk-path>}"
PACKAGE="com.roidnet.pelvicfloortrainer"

cd "$(dirname "$0")/../.."

VERSION="$(grep -E '^version:' pubspec.yaml | head -1 | awk '{print $2}')"
VERSION_NAME="${VERSION%%+*}"
VERSION_CODE="${VERSION##*+}"
echo "Building $PACKAGE $VERSION for $TARGET_PLATFORMS"

# --- Fail closed on signing secrets (names only, never values) -------------
missing=()
for name in KEYSTORE_BASE64 KEYSTORE_STORE_PASSWORD KEYSTORE_KEY_ALIAS; do
  if [ -z "${!name:-}" ]; then missing+=("$name"); fi
done
if [ "${#missing[@]}" -gt 0 ]; then
  echo "::error::Missing required signing secret(s): ${missing[*]}"
  echo "Refusing to build: without them Gradle would silently fall back to debug signing."
  exit 1
fi
KEY_PASSWORD="${KEYSTORE_KEY_PASSWORD:-$KEYSTORE_STORE_PASSWORD}"

if [ -e android/key.properties ] || [ -e android/app/upload-key.jks ]; then
  echo "::error::android/key.properties or android/app/upload-key.jks already exists; refusing to overwrite signing material."
  exit 1
fi

cleanup_signing() {
  rm -f android/key.properties android/app/upload-key.jks
}
trap cleanup_signing EXIT

umask 077
{
  printf 'storePassword=%s\n' "$KEYSTORE_STORE_PASSWORD"
  printf 'keyPassword=%s\n' "$KEY_PASSWORD"
  printf 'keyAlias=%s\n' "$KEYSTORE_KEY_ALIAS"
  printf 'storeFile=upload-key.jks\n'
} > android/key.properties
printf '%s' "$KEYSTORE_BASE64" | base64 --decode > android/app/upload-key.jks
if [ ! -s android/app/upload-key.jks ]; then
  echo "::error::KEYSTORE_BASE64 decoded to an empty keystore."
  exit 1
fi
# Same environment fix android_release.yml applies.
sed -i '/org.gradle.java.home/d' android/gradle.properties || true

# AdMob app id: committed in android/gradle.properties. Only override it when
# the secret is actually set -- exporting an empty ORG_GRADLE_PROJECT_* value
# would blank the committed id and switch ads off silently.
if [ -n "${ADMOB_APP_ID_ANDROID:-}" ]; then
  export ORG_GRADLE_PROJECT_ADMOB_APP_ID_ANDROID="$ADMOB_APP_ID_ANDROID"
  echo "AdMob app id: from ADMOB_APP_ID_ANDROID secret"
else
  unset ORG_GRADLE_PROJECT_ADMOB_APP_ID_ANDROID || true
  echo "AdMob app id: from committed android/gradle.properties (secret unset)"
fi

flutter pub get
# An empty RC_ANDROID_KEY define is safe: billing.dart falls back to the
# built-in public SDK key. A set secret overrides it, as in android_release.
flutter build apk --release \
  --target-platform "$TARGET_PLATFORMS" \
  --dart-define=RC_ANDROID_KEY="${RC_ANDROID_KEY:-}"

BUILT_APK="build/app/outputs/flutter-apk/app-release.apk"
if [ ! -s "$BUILT_APK" ]; then
  echo "::error::Expected APK not found: $BUILT_APK"
  exit 1
fi
mkdir -p "$(dirname "$OUTPUT_APK")"
cp "$BUILT_APK" "$OUTPUT_APK"

# --- Verify the artifact: identity, version, ABIs, signer, icon ------------
SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"
BUILD_TOOLS=""
if [ -n "$SDK_ROOT" ] && [ -d "$SDK_ROOT/build-tools" ]; then
  BUILD_TOOLS="$(ls -d "$SDK_ROOT"/build-tools/*/ | sort -V | tail -1)"
fi
if [ -z "$BUILD_TOOLS" ] || [ ! -x "${BUILD_TOOLS}aapt2" ] || [ ! -x "${BUILD_TOOLS}apksigner" ]; then
  echo "::error::aapt2/apksigner not found under ANDROID_SDK_ROOT/ANDROID_HOME; cannot verify the APK."
  exit 1
fi

BADGING="$("${BUILD_TOOLS}aapt2" dump badging "$OUTPUT_APK")"
echo "$BADGING" | grep -E "^package:|^native-code:|^application-label:" || true
echo "$BADGING" | grep -q "name='$PACKAGE'" \
  || { echo "::error::APK package is not $PACKAGE"; exit 1; }
echo "$BADGING" | grep -q "versionCode='$VERSION_CODE'" \
  || { echo "::error::APK versionCode is not $VERSION_CODE (pubspec $VERSION)"; exit 1; }
echo "$BADGING" | grep -q "versionName='$VERSION_NAME'" \
  || { echo "::error::APK versionName is not $VERSION_NAME (pubspec $VERSION)"; exit 1; }
echo "$BADGING" | grep -E "^native-code:" | grep -q "arm64-v8a" \
  || { echo "::error::APK has no arm64-v8a native code"; exit 1; }
case ",$TARGET_PLATFORMS," in
  *,android-x64,*)
    echo "$BADGING" | grep -E "^native-code:" | grep -q "x86_64" \
      || { echo "::error::APK has no x86_64 native code (emulator cannot install it)"; exit 1; }
    ;;
esac

CERTS="$("${BUILD_TOOLS}apksigner" verify --print-certs "$OUTPUT_APK")"
if echo "$CERTS" | grep -qi "Android Debug"; then
  echo "::error::APK is DEBUG-signed. Refusing to hand it over as a release build."
  exit 1
fi
echo "Signer verified: release certificate (not Android Debug)."
echo "$CERTS" | grep -E "certificate SHA-256 digest" | head -1 || true

# Launcher icon resource must be inside the APK (the emulator proof shows it
# on the launcher; this only proves the resource shipped).
# Resource names are shrunk/obfuscated in release, so prove the icon via
# aapt badging (application-icon line) instead of the zip listing.
if echo "$BADGING" | grep -q "^application-icon"; then
  echo "Launcher icon present in APK (aapt badging)."
else
  echo "::error::No application icon in APK badging."
  exit 1
fi

sha256sum "$OUTPUT_APK" | tee "$OUTPUT_APK.sha256"
ls -lh "$OUTPUT_APK"
echo "APK_OK $OUTPUT_APK version=$VERSION platforms=$TARGET_PLATFORMS"
