# Carrot: optcarrot compiled by Spinel, playable in the browser

[optcarrot](https://github.com/mame/optcarrot) is the NES emulator in pure Ruby
that served as the Ruby 3x3 benchmark (and later for YJIT and TruffleRuby).
This project compiles it with [Spinel](https://github.com/matz/spinel), matz's
ahead-of-time Ruby-to-C compiler, and then with Emscripten to WebAssembly. The
page plays *Lan Master* (the public-domain ROM that ships with optcarrot) at
60 fps. It has no Ruby interpreter: the emulator is the compiled Ruby program.
Untick "Limit to 60 fps" and it runs as fast as the tab allows, with a meter.

The source is mame's `experiment/spinel` branch of optcarrot, which already
adapted the emulator for Spinel (about 550 lines changed against master). The
browser port adds about 70 lines on top of that branch.

**Play it: https://largo.github.io/carrot/** (Chrome or Edge 137+, needs JSPI)

![the page](media/screenshot.png)

Video (20 s, 10 s at 60 fps, then 10 s turbo): [media/carrot.mp4](media/carrot.mp4)

## Numbers

optcarrot's standard `--benchmark`: 180 frames, fps over the last 10, video
checksum 59662 in every run. Median of 3 runs, interleaved, on one machine
(Intel Xeon E3-1275 v5 @ 3.60 GHz, shared box, load about 1.3 during the runs),
2026-12-12/13. Raw data: `bench/*.json`, `bench/*.log`.

| Build | fps | vs CRuby | vs YJIT |
|---|---:|---:|---:|
| Spinel ed262c0, native x86-64 (gcc -O2), optcarrot's own `pack-for-spinel.rb` output | **1052** | 25.5x | 6.4x |
| Spinel, wasm32 in headless Chromium 148 (this page's `carrot.wasm`) | **413** | 10.0x | 2.5x |
| CRuby 4.0.10 + YJIT (`ruby --yjit`) | 163 | 4.0x | 1 |
| CRuby 4.0.10 (interpreter) | 41.3 | 1 | 0.25x |

Playing in the page with the limit off (turbo: drawing about 60 times a second,
reading input, timed over 600 frames after 120 frames of warm-up), carrot.wasm
runs **302 fps**, 5.0x a real NES (60.1 fps). With the limit on, the meter reads
60 fps (1.00x) in headless Chromium. The video recording showed 260 to 274 fps
in turbo, with the recorder taking CPU of its own.

| | wasm32 (shipped) | memory64 (optional, `MEM=64`) |
|---|---:|---:|
| `--benchmark` fps in Chromium | 413 | 265 |
| turbo fps in the page | 302 | 194 |
| carrot.wasm raw | 1,383,356 B (1351 KB) | 1,417,723 B |
| carrot.wasm gzip -9 | 442,770 B (432 KB) | 449,740 B |
| optcarrot source changed | 1 line (`FOREVER_CLOCK`) | 0 lines |

Not measured here: Firefox and Safari (no JSPI by default), audio (not built,
see below), a 2nd machine.

## What changed for the browser

The full diff against optcarrot's own `tools/pack-for-spinel.rb` output is
[docs/browser.diff](docs/browser.diff) (made by `tools/ruby-diff.sh`):
**70 lines added (63 of them code), 6 removed.**

- 1 line of the emulator: `FOREVER_CLOCK = 0xffffffff` becomes `0x3fffffff`.
  Spinel's Integer is `intptr_t`, 32 bits on wasm32, so `0xffffffff` does not
  fit. This build generates the C on the 64-bit host (`spinel -c`) and compiles
  it with emcc afterwards, so Spinel classified the literal for 64 bits and it
  wrapped to -1; with `--cc=emcc` Spinel sizes literals for the real target and
  refuses it at compile time instead (docs/int-overflow.md). Either way the value
  has to change: as -1, every "is an interrupt scheduled" comparison would flip (checksum 4096
  instead of 59662). A memory64 build (`MEM=64 tools/build.sh`) needs no change,
  but is 1.6x slower. Checksums of the wasm32 build match native at 180, 600
  and 3000 frames.
- 2 lines of `Driver.load`: it creates `WebVideo` and `WebInput`, which behave
  exactly like the headless `Video` and `Input` unless the program is started
  as `carrot --web`. (Always the same class, so Spinel sees one video type and
  the pixel loop stays typed; see repros/.)
- New: [ruby/web_drivers.rb](ruby/web_drivers.rb), the two drivers. Three C
  functions, declared with Spinel's `ffi_func`: `carrot_pixel(i, rgb)` per
  pixel, `carrot_present` per frame, `carrot_pad` for the buttons (a bitmask
  that the page keeps from the keyboard and the Gamepad API).
- New bootstrap: no args = `--benchmark`, `--web` = play forever.

The PPU of optcarrot runs in a Ruby `Fiber` (about 30 resumes a frame). Spinel's
runtime refuses Fibers on Emscripten, so this uses RubyOS's recipe: the
`SP_FIBER_STACK_MAP` define becomes `mmap` (tools/build-rt.sh), and
[wasm/fiber_jspi.c](wasm/fiber_jspi.c) implements `makecontext`/`swapcontext`
with JSPI, one suspendable wasm stack per Fiber. A resume+yield pair costs
about 1.1 µs that way (about 0.12 µs native), so Fibers are about 1% of a frame.

`carrot_present` ([wasm/web.c](wasm/web.c)) hands the frame to the page and,
when it is the page's turn, awaits a promise through `EM_ASYNC_JS`: with the
limit on, the next display frame at or after the frame's due time (60.1 fps on
any refresh rate); in turbo, a `MessageChannel` task every 16 ms of work. The
whole wasm stack is suspended, so optcarrot's `step until @frame == @frame_target`
loop stays as it is.

## Build and run

Needs Ruby 4.0, gcc, docker with `emscripten/emsdk:4.0.23`, and Spinel (default
`/root/workspace/rubyos/vendor/spinel` at ed262c0; `SPINEL=...` to change).
Build trees go to `T=/tmp/spinel-promo-optcarrot-web`.

```sh
tools/build.sh                 # optcarrot clone (b622088, experiment/spinel), build/carrot (native), site/ (wasm32)
MEM=64 tools/build.sh          # site64/: the memory64 variant
python3 tools/serve.py site 8080   # then http://127.0.0.1:8080/  (?mode=benchmark, ?bench=600)
build/carrot /tmp/spinel-promo-optcarrot-web/optcarrot/examples/Lan_Master.nes   # native --benchmark
```

`site/` is static and GitHub Pages-ready (no special headers: no
SharedArrayBuffer, no worker; the emulator runs on the main thread).

Checks and measurements (Playwright, `NODE_PATH=/usr/local/lib/node_modules`):

```sh
node tools/check.js            # checksum in the page (?mode=benchmark) + play + media/screenshot.png
node tools/checksum.js --frames 3000
node tools/bench-wasm.js 3     # turbo and --benchmark fps in headless Chromium -> stdout JSON
ruby tools/bench-native.rb     # Spinel native, CRuby, YJIT -> bench/native.json
ruby tools/results.rb          # -> web/results.json (the page's chart)
node tools/record.js           # media/carrot.webm, media/carrot.mp4
```

Keys: arrows, X = A, Z = B, Enter = Start, Shift = Select. Gamepads: standard
mapping (right face button A, bottom/left B, Select, Start, d-pad or stick).

## Prior art and credits

- [mame/optcarrot](https://github.com/mame/optcarrot) by Yusuke Endoh, MIT;
  its `experiment/spinel` branch and `tools/pack-for-spinel.rb` make the
  Spinel build possible. Lan Master: PD2011 Shiru (public domain,
  `examples/source.yml`).
- [optcarrot.wasm](https://kateinoigakukun.github.io/optcarrot.wasm/) by
  Yuta Saito (2022): optcarrot in the browser on CRuby compiled to wasm
  (ruby.wasm), the interpreter route. This project is the compiler route.
- [Rubyboy](https://sacckey.github.io/rubyboy/spinel/) by sacckey: a Game Boy
  emulator in Ruby with a Spinel-compiled wasm build, and its "Limit to 60 FPS"
  page design.
- matz/spinel itself runs optcarrot in CI (`mk/integration.mk`) and has a
  Fluxpinel comparison (`fluxpinel/tools/optcarrot.rb`); no wasm build of
  optcarrot was found there or in mame's repositories (searched 2026-12-13).
- [RubyOS](https://github.com/Largo/rubyos): the JSPI Fiber recipe.

## Spinel gaps

See [repros/README.md](repros/README.md): Fibers refused on Emscripten; 32-bit
Integer on wasm32 with silent literal wrap; an untyped palette making the
pixel loop polymorphic.

## Not done

- Audio (stretch goal). optcarrot's APU runs and produces samples every frame
  (`@apu.output`); an AudioWorklet driver would be the next step. Muted, as the
  brief allows.
- Not published: no repo, no Pages deploy.
