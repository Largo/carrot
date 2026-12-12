#!/bin/sh
# Builds everything: build/carrot (native) and site/ (the page, carrot.wasm).
#   tools/build.sh            T=/tmp/spinel-promo-optcarrot-web holds optcarrot and the wasm build tree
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
cp build/carrot.c "$T/carrot.c"
SPINEL="$SP" tools/emrun.sh /p/tools/build-wasm.sh 2>&1 | grep -v -e INFO -e 'JSPI) is still experimental'
cp "$T/site/carrot.js" "$T/site/carrot.wasm" site/
cp web/* site/
ruby -rjson -rzlib -rstringio -e 'w = File.binread("site/carrot.wasm"); gz = Zlib::GzipWriter.new(s = StringIO.new, 9); gz.write(w); gz.close
  File.write("site/build.json", JSON.pretty_generate(wasm_bytes: w.size, wasm_gzip_bytes: s.string.size, spinel: `git -C #{ARGV[0]} rev-parse --short HEAD`.strip, ruby_lines_added: `git -C . diff --no-index --numstat /dev/null ruby/web_drivers.rb`.split[0].to_i) + "\n")' "$SP"
cat site/build.json
