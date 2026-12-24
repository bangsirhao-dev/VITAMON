#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/checks
swiftc -D PORTABLE_CHECKS Sources/OffDutyCore/*.swift Tests/OffDutyCoreTests/*.swift Tests/PortableMain.swift -o .build/checks/offduty-checks
.build/checks/offduty-checks
swiftc -parse-as-library Sources/OffDutyCore/*.swift Shared/Services/CompanionStore.swift Tests/StoreChecks.swift -o .build/checks/store-checks
.build/checks/store-checks
swiftc -typecheck Sources/OffDutyCore/*.swift Shared/Design/*.swift Shared/Services/*.swift iPhone/Views/*.swift Watch/WorkoutManager.swift Watch/Views/*.swift
swiftc -parse-as-library Sources/OffDutyCore/*.swift Shared/Design/MoodArtwork.swift Tests/MoodArtworkChecks.swift -o .build/checks/mood-artwork-checks
.build/checks/mood-artwork-checks
swiftc -D WIDGET_EXTENSION -parse-as-library Sources/OffDutyCore/*.swift Shared/Design/MoodArtwork.swift Tests/MoodArtworkChecks.swift -o .build/checks/complication-artwork-checks
.build/checks/complication-artwork-checks
python3 scripts/validate_project.py
python3 -m unittest discover -s server -p 'test_*.py' -v
