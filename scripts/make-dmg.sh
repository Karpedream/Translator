#!/bin/bash
# Builds build/Translator.dmg (Apple silicon and Intel), signed for local use only.
# Hardened runtime is off because it rejects the embedded Sparkle framework without a team signature.
# Usage: scripts/make-dmg.sh [version] [build number]
set -euo pipefail
cd "$(dirname "$0")/.."

version="${1:-1.0}"
build="${2:-1}"

xcodebuild -project translator.xcodeproj -scheme translator -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath build/DerivedData -quiet \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO ENABLE_HARDENED_RUNTIME=NO \
  MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$build" build

rm -rf build/dmg build/Translator.dmg
mkdir -p build/dmg
ditto build/DerivedData/Build/Products/Release/translator.app build/dmg/Translator.app
ln -s /Applications build/dmg/Applications
codesign --verify --deep --strict build/dmg/Translator.app

hdiutil create -quiet -volname Translator -srcfolder build/dmg -format UDZO build/Translator.dmg
echo "Created build/Translator.dmg ($version, build $build)"
