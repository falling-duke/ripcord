#!/bin/bash
# Build a release app, or add a Finder disk image with ./build.sh dmg.
set -euo pipefail
cd "$(dirname "$0")"

mode=${1:-app}
case "$mode" in
  app|install) ;;
  dmg) command -v create-dmg >/dev/null || { echo "Install create-dmg first." >&2; exit 1; } ;;
  *) echo "Usage: ./build.sh [app|install|dmg]" >&2; exit 2 ;;
esac

identity=${SIGN_ID:-$(security find-identity -v -p codesigning |
  awk '/"Developer ID Application:/ && !found {print $2; found=1}')}
if [[ "$mode" == dmg && ( -z "$identity" || "$identity" == - ) ]]; then
  echo "A Developer ID Application certificate is required to build the signed DMG." >&2
  exit 1
fi

mkdir -p dist
tmp=$(mktemp -d "$PWD/dist/build.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
app="$tmp/image/Ripcord.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
binaries=()
for arch in arm64 x86_64; do
  swift build -c release --arch "$arch" -Xswiftc -gnone -Xswiftc -file-prefix-map -Xswiftc "$PWD=."
  binaries+=("$(swift build -c release --arch "$arch" --show-bin-path)/Ripcord")
done
exe="$app/Contents/MacOS/Ripcord"
lipo -create "${binaries[@]}" -output "$exe"
lipo "$exe" -verify_arch arm64 x86_64
strip -S -x "$exe"
cp -X Info.plist "$app/Contents/"
cp -X Resources/AppIcon.icns Resources/glyph-{idle,off,on,problem}.svg "$app/Contents/Resources/"

flags=(--force --sign "${identity:--}" --options runtime --entitlements Packaging/Ripcord.entitlements)
if [[ -n "$identity" && "$identity" != - ]]; then
  flags+=(--timestamp)
else
  echo "Local ad hoc signature only." >&2
fi
codesign "${flags[@]}" "$app"
codesign --verify --strict --all-architectures "$app"

if [[ "$mode" == dmg ]]; then
  codesign -dvv "$app" 2>&1 | grep '^Authority=Developer ID Application:' >/dev/null ||
    { echo "Expected a Developer ID Application signature." >&2; exit 1; }
  dmg="$tmp/Ripcord.dmg"
  create-dmg --volname Ripcord --volicon Resources/AppIcon.icns \
    --window-size 640 390 --icon-size 108 --text-size 14 \
    --background Packaging/Installer.tiff \
    --icon Ripcord.app 149 199 --hide-extension Ripcord.app \
    --app-drop-link 491 199 --no-internet-enable "$dmg" "$tmp/image"
  codesign --timestamp --sign "$identity" "$dmg"
  if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    xcrun notarytool submit "$dmg" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$dmg"
    xcrun stapler validate "$dmg"
    spctl --assess --type open --context context:primary-signature "$dmg"
  else
    echo "Signed locally. Set NOTARY_PROFILE for Apple notarization." >&2
  fi
  hdiutil verify "$dmg"
  codesign --verify --strict "$dmg"
  mv -f "$dmg" dist/Ripcord.dmg
  (cd dist && shasum -a 256 Ripcord.dmg > Ripcord.dmg.sha256)
fi

if [[ -e dist/Ripcord.app ]]; then mv dist/Ripcord.app "$tmp/previous.app"; fi
mv "$app" dist/Ripcord.app
if [[ "$mode" == install ]]; then
  open -R dist/Ripcord.app
  echo "Quit any running copy, then drag Ripcord into Applications."
fi
