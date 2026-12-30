#!/bin/bash
# Build from a clean, tracked source snapshot. Never include local user defaults or logs.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
build=$(plutil -extract CFBundleVersion raw Info.plist)
name="MicRelay-$version-universal"
if [[ "$version" == 0.* ]]; then name="MicRelay-$version-beta-build$build-universal"; fi
dir="$PWD/.build/release"
mkdir -p "$dir"
if [[ -e "$dir/$name.dmg" || -e "$dir/$name.dmg.sha256" ]]; then
  echo "Move the existing DMG and checksum to a safe location before building this version again." >&2
  exit 1
fi
./build.sh test
./build.sh universal
app=.build/MicRelay.app
bin="$app/Contents/MacOS/MicRelay"
# Some lipo versions parse a second -verify_arch argument as a file.
archs=$(lipo -archs "$bin")
for arch in arm64 x86_64; do
  if [[ " $archs " != *" $arch "* ]]; then
    echo "Missing architecture: $arch" >&2
    exit 1
  fi
done
codesign --verify --strict --all-architectures "$app"
if LC_ALL=C grep -aEq '/Users/|/private/var/folders/|/Volumes/' "$bin"; then
  echo "Review embedded build paths before packaging." >&2
  exit 1
fi
work=$(mktemp -d "$PWD/.build/package.XXXXXX")
stage="$work/stage"
mkdir "$stage" "$work/mount"
ditto --norsrc --noextattr "$app" "$stage/MicRelay.app"
ln -s /Applications "$stage/Applications"
# Keep the bilingual insert synchronized with the actual bundle.
test "$(plutil -extract CFBundleVersion raw "$app/Contents/Info.plist")" = "$build"
test "$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")" = "$version"
{
  printf 'MicRelay %s · Build %s\n' "$version" "$build"
  cat Resources/INSTALL.txt
} > "$stage/INSTALL.txt"
image="$work/$name.dmg"
hdiutil create -quiet -volname "MicRelay $version" -srcfolder "$stage" -fs HFS+ -format UDZO "$image"
hdiutil verify -quiet "$image"
# Select the mount tool before attaching. Never reattach after an error.
help_text=$(diskutil image attach --help 2>&1 || true)
if [[ "$help_text" == *"--readOnly"* && "$help_text" == *"--nobrowse"* && "$help_text" == *"--mountPoint"* ]]; then
  detach=(diskutil eject)
  diskutil image attach --readOnly --nobrowse --mountPoint "$work/mount" "$image"
else
  # Older macOS versions (including the minimum supported deployment).
  detach=(hdiutil detach)
  hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$work/mount" "$image"
fi
trap '"${detach[@]}" "$work/mount"' EXIT
test "$(readlink "$work/mount/Applications")" = /Applications
codesign --verify --strict --all-architectures "$work/mount/MicRelay.app"
cmp Resources/VoiceButtons.json "$work/mount/MicRelay.app/Contents/Resources/VoiceButtons.json"
diff -qr "$stage/MicRelay.app" "$work/mount/MicRelay.app"
cmp "$stage/INSTALL.txt" "$work/mount/INSTALL.txt"
trap - EXIT
"${detach[@]}" "$work/mount"
mv "$image" "$dir/"
# Only the unique temporary staging directory created above is disposable.
rm -rf "$work"
(cd "$dir" && shasum -a 256 "$name.dmg" > "$name.dmg.sha256" && shasum -a 256 -c "$name.dmg.sha256")
