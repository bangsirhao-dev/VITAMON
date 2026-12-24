#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="Preview/output/OffDuty Preview.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Shared/Resources/Characters/*.png Shared/Resources/Brand/*.png "$app/Contents/Resources/"
swiftc -O -parse-as-library Sources/OffDutyCore/*.swift Shared/Design/*.swift Shared/Services/*.swift iPhone/Views/*.swift Watch/WorkoutManager.swift Watch/Views/*.swift Preview/PreviewBoard.swift Preview/PreviewApp.swift -o "$app/Contents/MacOS/OffDutyPreview"
python3 - "$app" <<'PY'
import pathlib, plistlib, sys
path = pathlib.Path(sys.argv[1]) / "Contents/Info.plist"
path.write_bytes(plistlib.dumps({"CFBundleExecutable": "OffDutyPreview", "CFBundleIdentifier": "com.offduty.localpreview", "CFBundleName": "VITAMON Preview", "CFBundleDisplayName": "VITAMON", "CFBundlePackageType": "APPL", "LSMinimumSystemVersion": "14.0", "NSHighResolutionCapable": True}))
PY
codesign --force --sign - "$app"
if [[ "${1:-}" != "--build-only" ]]; then open "$app"; fi
