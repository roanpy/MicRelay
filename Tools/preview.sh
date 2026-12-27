#!/bin/bash
# Re-create the bilingual previews with isolated preferences. No desktop capture.
set -euo pipefail
cd "$(dirname "$0")/.."
folder="$PWD/.build/previews"
mkdir -p "$folder"
MICRELAY_PREVIEW="$folder" MICRELAY_RULE_PREVIEW="$folder" ./build.sh test
swiftc -D SMOKE_TEST Sources/{Language,MicMark,MenuPulse}.swift Tools/Brand/main.swift -o .build/brand-export
.build/brand-export
echo "Review .build/previews and .build/brand before selecting files for docs/previews."
