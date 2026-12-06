#!/bin/bash
# Genereert het Xcode-project en opent het. Gebruik op een Mac:
#   bash scripts/open-in-xcode.sh        (vanuit de map ChipTycoon)
set -euo pipefail
cd "$(dirname "$0")/.."

if [ "$(uname)" != "Darwin" ]; then
  echo "Dit script draait alleen op een Mac met Xcode." >&2
  exit 1
fi

# 1. Volledig Xcode nodig (niet alleen de Command Line Tools)
DEV_DIR="$(xcode-select -p 2>/dev/null || true)"
if [ ! -d /Applications/Xcode.app ] && [[ "$DEV_DIR" != *Xcode*.app* ]]; then
  echo "Xcode is niet gevonden. Installeer Xcode uit de App Store, start het één keer en probeer opnieuw." >&2
  exit 1
fi
if [[ "$DEV_DIR" == *CommandLineTools* ]]; then
  echo "Let op: Xcode staat niet als actieve ontwikkelmap ingesteld. Voer dit één keer uit:"
  echo "  sudo xcode-select -s /Applications/Xcode.app/Contents/Developer"
  echo "(Het project wordt nu toch aangemaakt en geopend.)"
fi

# 2. XcodeGen: gebruik een geïnstalleerde versie, of download hem in deze map (geen Homebrew nodig)
XCODEGEN="$(command -v xcodegen || true)"
if [ -z "$XCODEGEN" ]; then
  LOCAL=".tools/xcodegen/bin/xcodegen"
  if [ ! -x "$LOCAL" ]; then
    echo "XcodeGen downloaden..."
    mkdir -p .tools
    curl -fsSL -o .tools/xcodegen.zip https://github.com/yonaskolb/XcodeGen/releases/latest/download/xcodegen.zip
    (cd .tools && unzip -oq xcodegen.zip && rm xcodegen.zip)
    xattr -dr com.apple.quarantine .tools/xcodegen 2>/dev/null || true
  fi
  XCODEGEN="$LOCAL"
fi

"$XCODEGEN" generate --spec project.yml
echo "Project gemaakt: ChipTycoon.xcodeproj"
open ChipTycoon.xcodeproj
echo "Kies in Xcode bovenin het schema ChipTycoon en een bestemming (iPhone-simulator, iPad of My Mac) en druk op Run (⌘R)."
