#!/usr/bin/env bash
# Generates the Android UPLOAD keystore locally and writes android/key.properties.
# The keystore and passwords are never printed to the log or committed.
# BACK UP android/app/upload-keystore.jks and the passwords somewhere safe
# (password manager). Losing them makes updating the app painful.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v keytool >/dev/null || { echo "keytool not found (install a JDK 17)."; exit 1; }
[ -d android/app ] || { echo "Run scripts/setup_android.sh first."; exit 1; }

KS=android/app/upload-keystore.jks
[ ! -f "$KS" ] || { echo "$KS already exists. Refusing to overwrite."; exit 1; }

read -r -p "Key alias [upload]: " ALIAS; ALIAS=${ALIAS:-upload}
read -r -s -p "Keystore password (min 12 chars): " PW; echo
[ ${#PW} -ge 12 ] || { echo "Password too short."; exit 1; }

keytool -genkeypair -v -keystore "$KS" -alias "$ALIAS" -keyalg RSA -keysize 2048 \
  -validity 10000 -storepass "$PW" -keypass "$PW" \
  -dname "CN=Anjez Li, O=Anjez Li, C=AE"

cat > android/key.properties <<EOP
storePassword=$PW
keyPassword=$PW
keyAlias=$ALIAS
storeFile=upload-keystore.jks
EOP
chmod 600 android/key.properties "$KS"

echo
echo "=== Add these fingerprints in Firebase Console > Project settings > Your apps > Android ==="
keytool -list -v -keystore "$KS" -alias "$ALIAS" -storepass "$PW" | grep -E "SHA1|SHA256"
echo
echo "=== GitHub secrets (Settings > Secrets and variables > Actions) ==="
echo "ANDROID_KEYSTORE_BASE64 = (output of: base64 -w0 $KS)"
echo "ANDROID_KEYSTORE_PASSWORD / ANDROID_KEY_PASSWORD = the password you entered"
echo "ANDROID_KEY_ALIAS = $ALIAS"
