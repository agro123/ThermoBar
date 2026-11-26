#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build dist
export CLANG_MODULE_CACHE_PATH="$PWD/build/ModuleCache"
xcodebuild -project ThermoBar.xcodeproj -target ThermoBar -configuration Release \
  -sdk macosx ARCHS=arm64 SYMROOT="$PWD/build/products" OBJROOT="$PWD/build/objects" build

# Assemble a fresh allowlisted bundle. Reusing Contents could silently ship
# stale diagnostic executables/resources left by an earlier build.
STAGING="$(mktemp -d "$PWD/dist/.thermobar-build.XXXXXX")"
trap 'rm -rf -- "$STAGING"' EXIT
APP="$STAGING/ThermoBar.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp build/products/Release/ThermoBar.app/Contents/MacOS/ThermoBar "$APP/Contents/MacOS/"
cp Resources/ThermoBar.icns "$APP/Contents/Resources/"
cp Resources/Stats-LICENSE.txt "$APP/Contents/Resources/"
cp Resources/Info.plist "$APP/Contents/"
strip -x "$APP/Contents/MacOS/ThermoBar"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
plutil -lint "$APP/Contents/Info.plist"
[[ "$(lipo -archs "$APP/Contents/MacOS/ThermoBar")" == arm64 ]]
otool -L "$APP/Contents/MacOS/ThermoBar"
# Only replace this project's generated distribution after all checks succeed.
if [[ -e dist/ThermoBar.app || -L dist/ThermoBar.app ]]; then
  mv dist/ThermoBar.app "$STAGING/previous.app"
fi
if ! mv "$APP" dist/ThermoBar.app; then
  if [[ -e "$STAGING/previous.app" ]]; then mv "$STAGING/previous.app" dist/ThermoBar.app; fi
  exit 1
fi
du -sk dist/ThermoBar.app
