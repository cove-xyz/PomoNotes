#!/bin/zsh
# Builds PomoNotes.app with the Command Line Tools — no Xcode project.
# Uses the macOS 26.5 SDK: in the 27 SDK SwiftUI's @State is a macro, and the CLT ship no SwiftUI macro plugin.
#   ./build.sh            build into build/
#   ./build.sh install    build, copy to ~/Applications, (re)launch
set -euo pipefail
cd "${0:A:h}"
APP="build/PomoNotes.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/Info.plist "$APP/Contents/"
[[ -f Resources/AppIcon.icns ]] && cp Resources/AppIcon.icns "$APP/Contents/Resources/"
DEVELOPER_DIR=/Library/Developer/CommandLineTools xcrun swiftc -sdk /Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk -O -parse-as-library -swift-version 5 \
  -target arm64-apple-macos14.0 Sources/*.swift -o "$APP/Contents/MacOS/PomoNotes"
codesign --force --sign - "$APP" >/dev/null
echo "built $APP"
if [[ "${1:-}" == install ]]; then
  pkill -x PomoNotes 2>/dev/null || true
  mkdir -p ~/Applications
  rm -rf ~/Applications/"PomoNotes.app"
  cp -R "$APP" ~/Applications/
  open ~/Applications/"PomoNotes.app"
  echo "installed ~/Applications/PomoNotes.app"
fi
