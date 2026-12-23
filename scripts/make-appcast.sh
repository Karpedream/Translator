#!/bin/bash
# Creates build/appcast.xml, the signed list the app reads to find updates. Run make-dmg.sh first.
# Usage: SPARKLE_PRIVATE_KEY=... scripts/make-appcast.sh <download URL prefix, ending in />
# Without SPARKLE_PRIVATE_KEY, the key is read from your keychain.
set -euo pipefail
cd "$(dirname "$0")/.."

prefix="${1:?Usage: scripts/make-appcast.sh <download URL prefix>}"
tool=build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_appcast

rm -rf build/appcast build/appcast.xml
mkdir -p build/appcast
cp build/Translator.dmg build/appcast/

if [[ -n "${SPARKLE_PRIVATE_KEY:-}" ]]; then
  printf '%s' "$SPARKLE_PRIVATE_KEY" | "$tool" --ed-key-file - --download-url-prefix "$prefix" build/appcast
else
  "$tool" --account com.generickle.translator --download-url-prefix "$prefix" build/appcast
fi

# An unsigned update would be refused by every installed copy.
grep -q 'sparkle:edSignature=' build/appcast/appcast.xml || { echo "The appcast is not signed" >&2; exit 1; }
mv build/appcast/appcast.xml build/appcast.xml
echo "Created build/appcast.xml"
