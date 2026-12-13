# Spinel gaps hit while building optcarrot-web

Spinel at ed262c0 (the RubyOS pin), Emscripten 4.0.23.

Checked again on matz/spinel master 2105cef (2026-12-13): the Fiber and the wasm32 Integer rows
are not Spinel bugs. Both are documented: `docs/wasm.md` says Fiber is not
available on wasm, and `docs/int-overflow.md` says literals are sized for the C
compiler Spinel is told about (`--cc`). The silent -1 came from this project's
build, which generated the C for the 64-bit host and then compiled it with emcc.

| File | What | Effect here | Workaround |
|---|---|---|---|
| `fiber_on_emscripten.rb` | Documented limitation (`docs/wasm.md`): `Fiber.new` raises `FiberError: failed to allocate fiber stack` on Emscripten (`SP_FIBER_STACK_MAP` is `MAP_FAILED` there), and no wasm `swapcontext` exists | optcarrot's PPU is a Fiber: the wasm build died at start | RubyOS's recipe: sed the define to `mmap`, link `wasm/fiber_jspi.c` (JSPI `swapcontext`), `-sJSPI` |
| `int32_wasm32.rb` | On wasm32 `Integer` is 32 bits (`sp_int` = `intptr_t`); `0xffffffff` became -1 because the C was generated for the 64-bit host (no `--cc=emcc`); with the target compiler named, Spinel refuses the literal at compile time. `2 ** 40` raises RangeError | wasm32 build: checksum 4096 instead of 59662, then "PPU Fiber should have finished" | `-sMEMORY64=1` (unchanged Ruby, 1.6x slower), or `FOREVER_CLOCK = 0x3fffffff` (the shipped build) |
| `poly_palette.rb` | Integers computed by `[(x * f).floor, 0xff].min` inside `flat_map` lose their type; an Array built from them is a `PolyArray` | per-pixel loop of the video driver used boxed values; with the effect described in the file, the web build ran at half the native speed | `.to_i` on each component; one video driver class |

Not Spinel: node 22.16 (in emsdk 4.0.23) has no `WebAssembly.Suspending`, so JSPI
builds are tested in headless Chromium (Playwright) instead.

Reproduce on wasm (from the project root, after `tools/build.sh` made the runtimes):

```sh
S=/root/workspace/rubyos/vendor/spinel; T=/tmp/spinel-promo-optcarrot-web; mkdir -p $T/rp
$S/spinel repros/int32_wasm32.rb -c -o $T/rp/int32_wasm32.c
tools/emrun.sh /p/tools/build-plain.sh /t/rp/int32_wasm32.c /t/rp/int32.js
NODE_PATH=/usr/local/lib/node_modules node tools/headless.js $T rp/int32.js   # -1, false, RangeError
# Fiber: link against an unpatched wasm32 runtime (tools/build-rt.sh without the sed) and
# stub getcontext/makecontext/swapcontext: prints "failed to allocate fiber stack (FiberError)"
```
