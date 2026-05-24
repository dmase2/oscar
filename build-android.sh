#!/bin/bash

set -euo pipefail

# Build script for Android artifacts.
# Release builds require android/key.properties or the ANDROID_* signing env vars.

echo "Building Android APK (Debug)..."
flutter build apk --debug --no-shrink --target-platform android-arm,android-arm64

echo ""
echo "Building Android App Bundle (Release)..."
flutter build appbundle --release

echo ""
echo "Android APK builds completed!"
echo "Debug APK: build/app/outputs/flutter-apk/app-debug.apk"
echo "Release AAB: build/app/outputs/bundle/release/app-release.aab"
