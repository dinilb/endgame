#!/bin/zsh
# Build Endgame, run the UI test on our own simulator, export screenshots, shut down.
set -euo pipefail
cd "$(dirname "$0")/.."
SIM_NAME="Endgame Builder 18PM"
UDID=$(xcrun simctl list devices | grep "$SIM_NAME" | head -1 | grep -oE '[0-9A-F-]{36}' || true)
if [[ -z "$UDID" ]]; then
  UDID=$(xcrun simctl create "$SIM_NAME" com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro-Max)
fi
xcodegen generate >/dev/null
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
rm_result() { [[ -e build/UITest.xcresult ]] && trash build/UITest.xcresult; true; }
rm_result
set +e
xcodebuild -project Endgame.xcodeproj -scheme Endgame -destination "id=$UDID" -derivedDataPath build/DD \
  -resultBundlePath build/UITest.xcresult ${ONLY:+-only-testing:$ONLY} test 2>&1 | grep -E "Test Case|error:|TEST (SUCCEEDED|FAILED)|Executed"
STATUS=${pipestatus[1]}
set -e
[[ -e build/screens ]] && trash build/screens
mkdir -p build/screens
xcrun xcresulttool export attachments --path build/UITest.xcresult --output-path build/screens >/dev/null 2>&1 || true
# name files after the screenshot names in the test (01-home.png, store-2-review.png, ...)
python3 -I -c "
import json, os
d = 'build/screens'
for t in json.load(open(os.path.join(d, 'manifest.json'))):
    for a in t['attachments']:
        os.rename(os.path.join(d, a['exportedFileName']), os.path.join(d, a['suggestedHumanReadableName'].split('_')[0] + '.png'))
" || true
xcrun simctl shutdown "$UDID" || true
ls build/screens
exit $STATUS
