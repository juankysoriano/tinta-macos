#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
xcodebuild -quiet -project Tinta.xcodeproj -scheme Tinta -configuration Release \
  -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath "$PWD/build" build
codesign --verify --deep --strict build/Build/Products/Release/Tinta.app
echo "Built build/Build/Products/Release/Tinta.app"
