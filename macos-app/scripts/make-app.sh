#!/bin/bash
# Baut "Schulweg Analyse.app" (Release) in macos-app/build/ und signiert sie ad hoc.
# Aufruf aus macos-app/:  ./scripts/make-app.sh   (danach: open "build/Schulweg Analyse.app")
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product SchulwegAnalyse
BIN="$(swift build -c release --show-bin-path)/SchulwegAnalyse"
APP="build/Schulweg Analyse.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/SchulwegAnalyse"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Schulweg Analyse</string>
  <key>CFBundleDisplayName</key><string>Schulweg Analyse</string>
  <key>CFBundleIdentifier</key><string>de.trumpf.schulweg-analyse</string>
  <key>CFBundleExecutable</key><string>SchulwegAnalyse</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleDevelopmentRegion</key><string>de</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSLocalNetworkUsageDescription</key>
  <string>Die App ruft das Verspätungs-Log vom NodeMCU im WLAN ab und kann ihn per WLAN programmieren.</string>
  <key>NSBonjourServices</key>
  <array><string>_schulweg._tcp</string></array>
  <key>NSAppTransportSecurity</key>
  <dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP"
echo "Fertig: $APP"
