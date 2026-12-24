#!/usr/bin/env bash
# Creates and configures the Android project. Run once from the repo root,
# then commit the android/ folder (without secrets - see android/.gitignore).
set -euo pipefail
cd "$(dirname "$0")/.."

command -v flutter >/dev/null || { echo "Flutter SDK not found in PATH."; exit 1; }
command -v python3 >/dev/null || { echo "python3 not found."; exit 1; }

if [ ! -d android ]; then
  flutter create --platforms=android --org com.anjezli --project-name anjezli_app .
fi
# flutter create generates a sample test that references MyApp; it breaks analyze/test.
rm -f test/widget_test.dart
python3 scripts/patch_android.py android
echo
echo "Next: scripts/generate_release_keystore.sh  then  flutterfire configure"
