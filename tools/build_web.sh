#!/bin/sh
# Builds the phone/browser version into build/web. Needs Godot 4.7.1 with its
# web export templates. The gh-pages branch holds a copy of that folder.
set -e
cd "$(dirname "$0")/.."
rm -rf build/web && mkdir -p build/web && touch build/.gdignore
godot --headless --path . --export-release Web
cp tools/manifest.json build/web/manifest.json
touch build/web/.nojekyll
