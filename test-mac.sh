#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/checks
for test in CoreChecks DisplayChecks; do
  swiftc -module-cache-path "$PWD/build/checks/module-cache" Sources/Core.swift "Tests/$test.swift" -o "build/checks/$test"
  "build/checks/$test"
done
swiftc -O -module-cache-path "$PWD/build/checks/module-cache" Sources/{Core,Fiber,TextureLayer}.swift Tests/MaterialChecks.swift -o build/checks/MaterialChecks
build/checks/MaterialChecks
plutil -lint en.lproj/Localizable.strings es.lproj/Localizable.strings
if [[ "${1:-}" == "--benchmark" ]]; then
  swiftc -O -module-cache-path "$PWD/build/checks/module-cache" Sources/{Core,Fiber,TextureLayer}.swift Tests/Benchmark.swift -o build/checks/Benchmark
  build/checks/Benchmark
fi
