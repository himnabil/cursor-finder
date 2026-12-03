#!/usr/bin/env fish
# Build Cursor Finder, wrap it in a menu-bar-only .app bundle and install it to ~/Applications.
cd (dirname (status filename))

swift build -c release; or exit 1

set app ~/Applications/CursorFinder.app
pkill -x CursorFinder 2>/dev/null
rm -rf $app
mkdir -p $app/Contents/MacOS
cp .build/release/CursorFinder $app/Contents/MacOS/CursorFinder

printf '%s\n' \
  '<?xml version="1.0" encoding="UTF-8"?>' \
  '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' \
  '<plist version="1.0"><dict>' \
  '<key>CFBundleName</key><string>Cursor Finder</string>' \
  '<key>CFBundleIdentifier</key><string>com.himnabil.cursor-finder</string>' \
  '<key>CFBundleExecutable</key><string>CursorFinder</string>' \
  '<key>CFBundlePackageType</key><string>APPL</string>' \
  '<key>CFBundleShortVersionString</key><string>1.0</string>' \
  '<key>LSMinimumSystemVersion</key><string>13.0</string>' \
  '<key>LSUIElement</key><true/>' \
  '</dict></plist>' > $app/Contents/Info.plist

codesign --force --sign - $app
open $app
echo "Installed $app"
