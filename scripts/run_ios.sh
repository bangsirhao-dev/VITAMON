#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
simulator_id="${1:-}"
if [[ -z "$simulator_id" ]]; then
    simulator_id="$(python3 - <<'PY'
import json,subprocess
result=json.loads(subprocess.check_output(['xcrun','simctl','list','devices','available','--json']))
phones=[d for group in result['devices'].values() for d in group if d['name'].startswith('iPhone')]
phones.sort(key=lambda d:(d['state']!='Booted',d['name']!='iPhone 18 Pro',d['name']))
if not phones: raise SystemExit('No iPhone simulator is installed. Add an iOS runtime in Xcode first.')
print(phones[0]['udid'])
PY
)"
fi
xcodebuild -project OffDuty.xcodeproj -scheme OffDuty -destination "platform=iOS Simulator,id=$simulator_id" -derivedDataPath .build/native-ios CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- build > .build/native-ios-build.log 2>&1
xcrun simctl boot "$simulator_id" 2>/dev/null || true
xcrun simctl bootstatus "$simulator_id" -b > .build/ios-boot.log 2>&1
xcrun simctl terminate "$simulator_id" com.offduty.companion 2>/dev/null || true
xcrun simctl install "$simulator_id" .build/native-ios/Build/Products/Debug-iphonesimulator/OffDuty.app
xcrun simctl launch "$simulator_id" com.offduty.companion
