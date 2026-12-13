#!/bin/sh
# Builds everything: build/carrot (native) and site/ (the page, carrot.wasm).
#   tools/build.sh            T=/tmp/spinel-promo-optcarrot-web holds optcarrot and the wasm build tree
#   MEM=64 tools/build.sh     wasm with -sMEMORY64=1 (64-bit Integer, optcarrot unchanged, slower) into site64/
set -e
P=$(cd "$(dirname "$0")/.." && pwd); cd "$P"
T=${T:-/tmp/spinel-promo-optcarrot-web}; export T
SP=${SPINEL:-/root/workspace/rubyos/vendor/spinel}
OC_REV=b622088  # mame/optcarrot branch experiment/spinel: "tools/run-benchmark.rb: add Spinel."
mkdir -p "$T" build site
[ -d "$T/optcarrot" ] || git clone -q -b experiment/spinel https://github.com/mame/optcarrot "$T/optcarrot"
git -C "$T/optcarrot" checkout -q $OC_REV
[ -d "$T/emcache" ] || docker run --rm -v "$T":/t emscripten/emsdk:4.0.23 cp -r /emsdk/upstream/emscripten/cache /t/emcache
ruby tools/pack.rb "$T/optcarrot" > build/carrot.rb
"$SP/spinel" --int-overflow=wrap build/carrot.rb -c --no-line-map -o build/carrot.c
gcc -O2 -w -DSP_INT_OVERFLOW_MODE_WRAP -I"$SP/lib" build/carrot.c native/stub.c "$SP/lib/libspinel_rt.a" -lm -lpthread -o build/carrot
MEM=${MEM:-32}; SITE=site; [ "$MEM" = 64 ] && SITE=site64
if [ "$MEM" = 32 ]; then ruby tools/pack.rb --int32 "$T/optcarrot" > build/carrot32.rb; else cp build/carrot.rb build/carrot64.rb; fi
"$SP/spinel" --int-overflow=wrap build/carrot$MEM.rb -c --no-line-map -o "$T/carrot$MEM.c"
mkdir -p $SITE
SPINEL="$SP" tools/emrun.sh env MEM=$MEM C=/t/carrot$MEM.c OUT=/t/site$MEM /p/tools/build-wasm.sh 2>&1 | grep -v -e INFO -e 'JSPI) is still experimental'
cp "$T/site$MEM/carrot.js" "$T/site$MEM/carrot.wasm" $SITE/
cp web/* $SITE/
[ "$MEM" = 32 ] && tools/ruby-diff.sh > docs/browser.diff 2>/dev/null && cp docs/browser.diff $SITE/ || true
cd $SITE
ruby -rjson -rzlib -rstringio -e 'w = File.binread("carrot.wasm"); gz = Zlib::GzipWriter.new(s = StringIO.new, 9); gz.write(w); gz.close
  File.write("build.json", JSON.pretty_generate(wasm_bytes: w.size, wasm_gzip_bytes: s.string.bytesize, spinel: `git -C #{ARGV[0]} rev-parse --short HEAD`.strip, memory: ARGV[1].to_i) + "\n")' "$SP" "$MEM"
cat build.json
