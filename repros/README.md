# Spinel gaps hit while building optcarrot-web

Spinel at ed262c0 (the RubyOS pin), Emscripten 4.0.23.

| File | What | Effect here | Workaround |
|---|---|---|---|
| `fiber_on_emscripten.rb` | `Fiber.new` raises `FiberError: failed to allocate fiber stack` on Emscripten (`SP_FIBER_STACK_MAP` is `MAP_FAILED` there), and no wasm `swapcontext` exists | optcarrot's PPU is a Fiber: the wasm build died at start | RubyOS's recipe: sed the define to `mmap`, link `wasm/fiber_jspi.c` (JSPI `swapcontext`), `-sJSPI` |
| `int32_wasm32.rb` | On wasm32 `Integer` is 32 bits (`sp_int` = `intptr_t`); `0xffffffff` silently becomes -1, `2 ** 40` becomes 0, no warning | wasm32 build: checksum 4096 instead of 59662, then "PPU Fiber should have finished" | `-sMEMORY64=1` (unchanged Ruby, 1.6x slower), or `FOREVER_CLOCK = 0x3fffffff` (the shipped build) |
| `poly_palette.rb` | Integers computed by `[(x * f).floor, 0xff].min` inside `flat_map` lose their type; an Array built from them is a `PolyArray` | per-pixel loop of the video driver used boxed values; with the effect described in the file, the web build ran at half the native speed | `.to_i` on each component; one video driver class |

Not Spinel: node 22.16 (in emsdk 4.0.23) has no `WebAssembly.Suspending`, so JSPI
builds are tested in headless Chromium (Playwright) instead.
