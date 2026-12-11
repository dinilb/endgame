#!/bin/zsh
# Release archive + App Store .ipa export, signed automatically through the App Store Connect API key.
# Does NOT upload. Output: build/release/Endgame.xcarchive and build/release/export/Endgame.ipa
set -euo pipefail
cd "$(dirname "$0")/.."
# Needs your own App Store Connect API key: ASC_KEY_ID, ASC_KEY_PATH (.p8 file) and ASC_ISSUER_ID.
KEY_ID=${ASC_KEY_ID:?set ASC_KEY_ID}
KEY_PATH=${ASC_KEY_PATH:?set ASC_KEY_PATH to your AuthKey .p8}
ISSUER=${ASC_ISSUER_ID:?set ASC_ISSUER_ID}
[[ -f "$KEY_PATH" ]] || { echo "API key file not found"; exit 1; }
AUTH=(-allowProvisioningUpdates -authenticationKeyPath "$KEY_PATH" -authenticationKeyID "$KEY_ID" -authenticationKeyIssuerID "$ISSUER")
xcodegen generate >/dev/null
[[ -e build/release ]] && trash build/release
mkdir -p build/release
xcodebuild -project Endgame.xcodeproj -scheme Endgame -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath build/DD -archivePath build/release/Endgame.xcarchive "${AUTH[@]}" archive 2>&1 \
  | grep -E "error:|warning: .*(sign|provision)|ARCHIVE (SUCCEEDED|FAILED)" | sort -u
xcodebuild -exportArchive -archivePath build/release/Endgame.xcarchive -exportPath build/release/export \
  -exportOptionsPlist scripts/ExportOptions.plist "${AUTH[@]}" 2>&1 \
  | grep -E "error|EXPORT (SUCCEEDED|FAILED)|Exported" | sort -u
ls -la build/release/export/*.ipa
