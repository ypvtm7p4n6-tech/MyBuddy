#!/bin/bash
# Genereert het Xcode-project en opent het. Gebruik op een Mac, in de map ChipTycoon:
#   scripts/open-in-xcode.sh
set -euo pipefail
cd "$(dirname "$0")/.."

if [ "$(uname)" != "Darwin" ]; then
  echo "Dit script draait alleen op een Mac met Xcode." >&2
  exit 1
fi
if ! xcode-select -p >/dev/null 2>&1; then
  echo "Installeer eerst Xcode (App Store) en start het één keer." >&2
  exit 1
fi
if ! command -v xcodegen >/dev/null 2>&1; then
  if command -v brew >/dev/null 2>&1; then
    echo "XcodeGen installeren via Homebrew..."
    brew install xcodegen
  else
    echo "Installeer Homebrew (https://brew.sh) of XcodeGen handmatig." >&2
    exit 1
  fi
fi

xcodegen
echo "Project gemaakt: ChipTycoon.xcodeproj"
open ChipTycoon.xcodeproj
echo "Kies in Xcode het schema ChipTycoon en een bestemming (iPhone, iPad of My Mac) en druk op Run (⌘R)."
