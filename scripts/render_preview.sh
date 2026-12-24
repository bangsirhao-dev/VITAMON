#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/preview
swiftc -O -parse-as-library Sources/OffDutyCore/*.swift Shared/Design/*.swift Shared/Services/*.swift iPhone/Views/*.swift Watch/WorkoutManager.swift Watch/Views/*.swift Preview/PreviewBoard.swift Preview/RenderPreview.swift -o .build/preview/render
.build/preview/render "${1:-docs/previews}"
