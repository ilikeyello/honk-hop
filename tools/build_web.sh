#!/bin/sh
# Builds the phone/browser version into build/web. Needs Godot 4.7.1 with its
# web export templates. The gh-pages branch holds a copy of that folder.
set -e
cd "$(dirname "$0")/.."
rm -rf build/web && mkdir -p build/web && touch build/.gdignore
godot --headless --path . --export-release Web
cp tools/manifest.json build/web/manifest.json
cp tools/web/* build/web/ # Racing with friends.
touch build/web/.nojekyll

# Give the game file a new name every time it changes, so phones never play an
# old copy they still had saved.
cd build/web
id=$(md5sum index.pck | cut -c1-8)
mv index.pck "game-$id.pck"
sed -i "s/\"index.pck\":/\"game-$id.pck\":/; s/GODOT_CONFIG = {/GODOT_CONFIG = {\"mainPack\":\"game-$id.pck\",/" index.html
grep -q "\"mainPack\":\"game-$id.pck\"" index.html

# The same for the party scripts.
v=$(cat party.js peerjs.min.js | md5sum | cut -c1-8)
sed -i "s/peerjs.min.js\"/peerjs.min.js?v=$v\"/; s/party.js\"/party.js?v=$v\"/" index.html
grep -q "party.js?v=$v" index.html
