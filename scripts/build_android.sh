#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export JAVA_HOME="${JAVA_HOME:-$HOME/.local/share/jdk-17}"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$HOME/.local/bin:$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH"

mkdir -p "$PROJECT_DIR/build"
APK_PATH="$PROJECT_DIR/build/pkson-action-proto.apk"

echo "[1/3] Importing project resources..."
godot --headless --path "$PROJECT_DIR" --import

echo "[2/3] Exporting Android Debug APK..."
godot --headless --path "$PROJECT_DIR" --export-debug "Android" "$APK_PATH"

echo "[3/3] Built APK:"
ls -lh "$APK_PATH"
echo "Done. Install via T3 Code agent-device (avoid system Debian adb 28.0.2 which resets the video stream)."
