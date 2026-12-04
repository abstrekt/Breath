#!/bin/bash
# Runs the BreathCore unit tests.
# Uses `swift test` when SwiftPM works. Otherwise (as on this Mac, where the Command Line Tools
# have a broken swift-package binary) it compiles the same cases with swiftc and a plain runner.
set -euo pipefail
cd "$(dirname "$0")/.."

if (swift package --version) >/dev/null 2>&1; then
  exec swift test
fi

echo "note: SwiftPM unavailable, running tests with swiftc" >&2
source scripts/toolchain.sh
OUT=.build/swiftc-tests
mkdir -p "$OUT"

swiftc $SWIFTC_FLAGS -emit-module -emit-library -static -module-name BreathCore -parse-as-library \
  -enable-testing -o "$OUT/libBreathCore.a" -emit-module-path "$OUT/BreathCore.swiftmodule" \
  Sources/BreathCore/*.swift

cat > "$OUT/main.swift" <<'MAIN'
import Foundation
var failedCases = 0
for (name, body) in allCases {
    let failed = runCase(body)
    if failed.isEmpty { print("✔ \(name)") } else { failedCases += 1; print("✘ \(name): \(failed)") }
}
print("\(allCases.count - failedCases)/\(allCases.count) cases passed")
exit(failedCases == 0 ? 0 : 1)
MAIN

swiftc $SWIFTC_FLAGS -D BREATH_PLAIN_RUNNER -module-name BreathCoreTests -I "$OUT" -L "$OUT" -lBreathCore \
  -o "$OUT/BreathCoreTests" Tests/BreathCoreTests/*.swift "$OUT/main.swift"

"$OUT/BreathCoreTests"
