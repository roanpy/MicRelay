#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
target="$(uname -m)-apple-macosx14.0"
if [[ ${1:-} == test ]]; then
  swiftc -target "$target" Sources/Policy.swift Tests/main.swift -o .build/tests
  .build/tests
  swiftc -target "$target" -D SMOKE_TEST Sources/*.swift -o .build/menu-test
  .build/menu-test
  exit
fi
app=.build/MicRelay.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -target "$target" -O Sources/*.swift -o "$app/Contents/MacOS/MicRelay"
mkdir -p .build/MicRelay.iconset
swiftc -D ICON_BUILD -target "$target" Sources/MicMark.swift Tools/Icon/main.swift -o .build/icon
.build/icon
iconutil -c icns .build/MicRelay.iconset -o "$app/Contents/Resources/MicRelay.icns"
cp Info.plist "$app/Contents/"
cp ThirdParty/MicFlow-LICENSE LICENSE "$app/Contents/Resources/"
codesign --force --sign "${SIGNING_IDENTITY:--}" "$app"
codesign --verify --strict "$app"
