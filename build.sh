#!/bin/zsh
# 构建 PetPal.app
set -e
cd "$(dirname "$0")"
swift build -c release --disable-sandbox
APP=build/PetPal.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/PetPal "$APP/Contents/MacOS/PetPal"
if [ -f "Resources/AppIcon.icns" ]; then
    cp "Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi
cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>PetPal</string>
    <key>CFBundleDisplayName</key><string>PetPal</string>
    <key>CFBundleIdentifier</key><string>com.xuclaire.petpal</string>
    <key>CFBundleExecutable</key><string>PetPal</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.2.0</string>
    <key>CFBundleVersion</key><string>2</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key>
    <array><string>en</string><string>zh-Hans</string><string>zh-Hant</string><string>ja</string></array>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSCalendarsFullAccessUsageDescription</key><string>PetPal reads your macOS Calendar events to display them alongside your daily timeline and remind you before meetings.</string>
    <key>NSCalendarsUsageDescription</key><string>PetPal reads your macOS Calendar events to display them alongside your daily timeline and remind you before meetings.</string>
</dict>
</plist>
EOF
codesign --force --deep -s - "$APP"
echo "✅ 构建完成: $(pwd)/$APP"
