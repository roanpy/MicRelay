#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
cp Resources/VoiceButtons.json .build/
arch="${1:-$(uname -m)}"
case "$arch" in arm64|x86_64) ;; *) exit 2 ;; esac
echo "AX target $arch"
swiftc -target "$arch-apple-macosx14.0" Sources/{Language,Policy,AppRules,ReceiverProfile,EditorFocus,SystemDictation,CodexBinding,Receipt,FnShortcut,EditorChanges,Dictation}.swift \
  Tests/FixtureSession.swift Tests/Accessibility/main.swift -o ".build/ax-test-$arch"
".build/ax-test-$arch"
