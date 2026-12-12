#!/bin/sh
# Spinel's runtime for WebAssembly: $B/rt.a. Runs inside emscripten/emsdk.
# MEM=64 (default): -sMEMORY64=1, so Integer stays 64 bits as on the PC.
# The one patch (from RubyOS wasm/build-rt.sh): Fiber stacks come from mmap
# instead of being refused on Emscripten; wasm/fiber_jspi.c switches them.
set -e
SP=${SPINEL:?}; B=${B:?}; MEM=${MEM:-64}
EMFLAGS="-sSUPPORT_LONGJMP=wasm"; [ "$MEM" = 64 ] && EMFLAGS="$EMFLAGS -sMEMORY64=1"
OPT="-O2 -ffp-contract=off -w $EMFLAGS"
INC="-I$SP/lib -I$SP/lib/regexp -I$SP/lib/regexp/shim"
mkdir -p "$B/rt" "$B/src"
sed 's|^#define SP_FIBER_STACK_MAP(sz) ((void)(sz), MAP_FAILED)|#define SP_FIBER_STACK_MAP(sz) mmap(NULL, (sz), PROT_READ \| PROT_WRITE, MAP_PRIVATE \| MAP_ANONYMOUS, -1, 0)|' \
  "$SP/lib/sp_fiber.c" > "$B/src/sp_fiber.c"
grep -q 'SP_FIBER_STACK_MAP(sz) mmap(NULL, (sz), PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0)' "$B/src/sp_fiber.c"
for o in $(emar t "$SP/lib/libspinel_rt.a"); do
  b=${o%.o}; f=$SP/lib/$b.c; [ -f "$f" ] || f=$SP/lib/regexp/$b.c
  [ "$b" = sp_fiber ] && f=$B/src/sp_fiber.c
  [ "$B/rt/$o" -nt "$f" ] || emcc $OPT $INC -c "$f" -o "$B/rt/$o" &
  [ $(jobs | wc -l) -ge ${JOBS:-8} ] && wait
done
wait
rm -f "$B/rt.a"; emar rcs "$B/rt.a" "$B"/rt/*.o
ls -l "$B/rt.a"
