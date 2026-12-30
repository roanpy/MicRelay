#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
cp Resources/VoiceButtons.json .build/
arch="${1:-$(uname -m)}"
case "$arch" in arm64|x86_64) ;; *) exit 2 ;; esac
flags=("-D" "FLOW_TEST")
case "${2:-synthetic}" in
  synthetic) flags+=("-D" "SYNTHETIC_INPUT") ;;
  live) ;;
  *) exit 2 ;;
esac
swiftc "${flags[@]}" -target "$arch-apple-macosx14.0" Sources/{Language,Policy,AppRules,ReceiverProfile,EditorFocus,SystemDictation,CodexBinding,Receipt,FnShortcut,EditorChanges,Dictation,Target}.swift \
  Tests/FixtureSession.swift Tests/AsyncHarness.swift Tests/Flow/main.swift -o ".build/flow-test-$arch"
".build/flow-test-$arch"
