#!/bin/sh
# run a command inside emscripten/emsdk:4.0.23 with the project at /p, the build tree at /t, Spinel at /sp
P=$(cd "$(dirname "$0")/.." && pwd); T=${T:-/tmp/spinel-promo-optcarrot-web}; S=${SPINEL:-/root/workspace/rubyos/vendor/spinel}
exec docker run --rm -v "$S":/sp:ro -v "$P":/p -v "$T":/t -v "$T/emcache":/emsdk/upstream/emscripten/cache -w /p emscripten/emsdk:4.0.23 "$@"
