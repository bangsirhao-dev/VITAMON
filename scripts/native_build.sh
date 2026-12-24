#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
xcodebuild -project OffDuty.xcodeproj -scheme OffDuty -destination 'generic/platform=iOS Simulator' -derivedDataPath .build/native-ios CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- build > .build/native-ios-build.log 2>&1
xcodebuild -project OffDuty.xcodeproj -scheme OffDutyWatch -destination 'generic/platform=watchOS Simulator' -derivedDataPath .build/native-watch CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- build > .build/native-watch-build.log 2>&1
python3 - <<'PY'
from pathlib import Path
for name in ['native-ios','native-watch']:
    log=Path('.build')/(name+'-build.log')
    assert '** BUILD SUCCEEDED **' in log.read_text(), str(log)
    print('PASS', name, 'simulator build')
PY
