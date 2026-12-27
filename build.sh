#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
target="$(uname -m)-apple-macosx14.0"
if [[ ${1:-} == test || ${1:-} == test-intel ]]; then
  if [[ $1 == test-intel ]]; then
    target="x86_64-apple-macosx14.0"
  fi
  echo "Test target: $target"
  swiftc -target "$target" Sources/Language.swift Sources/Policy.swift Sources/CodexBinding.swift Sources/Receipt.swift Sources/Profiles.swift Tests/AsyncHarness.swift Tests/main.swift -o .build/tests
  .build/tests
  swiftc -target "$target" -D SMOKE_TEST Sources/*.swift Tests/AsyncHarness.swift Tests/QuickActionsTests.swift Tests/AppSmokeTests.swift -o .build/menu-test
  .build/menu-test -AppleLanguages "(zh-Hans)"
  .build/menu-test -AppleLanguages "(en)"
  exit
fi
app=.build/MicRelay.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
if [[ ${1:-} == universal ]]; then
  for arch in arm64 x86_64; do
    swiftc -target "$arch-apple-macosx14.0" -O -file-prefix-map "$PWD=." Sources/*.swift -o ".build/MicRelay-$arch"
  done
  lipo -create .build/MicRelay-arm64 .build/MicRelay-x86_64 -output "$app/Contents/MacOS/MicRelay"
else
  swiftc -target "$target" -O -file-prefix-map "$PWD=." Sources/*.swift -o "$app/Contents/MacOS/MicRelay"
fi
mkdir -p .build/MicRelay.iconset
swiftc -D ICON_BUILD -target "$target" Sources/Language.swift Sources/MicMark.swift Tools/Icon/main.swift -o .build/icon
.build/icon
iconutil -c icns .build/MicRelay.iconset -o "$app/Contents/Resources/MicRelay.icns"
cp Info.plist "$app/Contents/"
cp -R Resources/*.lproj "$app/Contents/Resources/"
cp ThirdParty/MicFlow-LICENSE LICENSE "$app/Contents/Resources/"
codesign --force --sign "${SIGNING_IDENTITY:--}" "$app"
codesign --verify --strict "$app"
