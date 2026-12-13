// The page around carrot.wasm: canvas, pacing, keyboard and gamepads, the meter.
// wasm/web.c calls Module.carrotFrame after every emulated frame, and awaits
// Module.carrotWait (through JSPI) whenever carrotFrame says it is the page's turn.
(() => {
  const params = new URLSearchParams(location.search);
  const canvas = document.getElementById('screen');
  const ctx = canvas.getContext('2d');
  const image = ctx.createImageData(256, 240);
  const status = document.getElementById('status');
  const limitBox = document.getElementById('limit');
  const NES_FPS = 60.0988; // NTSC
  const FRAME_BYTES = 256 * 240 * 4;

  let module = null, pending = 0;
  let limited = limitBox.checked;
  limitBox.addEventListener('change', () => { limited = limitBox.checked; nextDue = performance.now(); });

  // ---- benchmark in the page: ?bench=600 runs unthrottled, times 600 frames after ?warmup=120
  const benchFrames = Number(params.get('bench') || 0);
  const warmup = Number(params.get('warmup') || 120);
  if (benchFrames) { limited = false; limitBox.checked = false; }
  let totalFrames = 0, benchStart = 0, waited = 0, waitedAtStart = 0, yields = 0, yieldsAtStart = 0;

  // ---- meter
  let meterFrames = 0, meterStart = performance.now();
  const fpsEl = document.getElementById('fps'), speedEl = document.getElementById('speed');
  function meter(now) {
    meterFrames++;
    if (now - meterStart >= 500) {
      const fps = meterFrames * 1000 / (now - meterStart);
      fpsEl.textContent = fps.toFixed(0);
      speedEl.textContent = (fps / NES_FPS).toFixed(2) + 'x';
      meterFrames = 0; meterStart = now;
    }
  }

  // ---- pacing
  let lastYield = performance.now(), nextDue = performance.now();
  const channel = new MessageChannel(), queue = [];
  channel.port1.onmessage = () => queue.shift()();
  const nextTask = () => new Promise((wake) => { queue.push(wake); channel.port2.postMessage(0); });
  const nextDisplayFrame = () => new Promise((wake) => requestAnimationFrame(wake));

  function draw() {
    image.data.set(module.HEAPU8.subarray(pending, pending + FRAME_BYTES));
    ctx.putImageData(image, 0, 0);
  }

  const hooks = {
    carrotFrame(pixels) {
      module = module || this; // main runs before createCarrot resolves: the module calls us as this
      const now = performance.now();
      totalFrames++;
      meter(now);
      if (benchFrames) {
        if (totalFrames === warmup) { benchStart = now; waitedAtStart = waited; yieldsAtStart = yields; }
        if (totalFrames === warmup + benchFrames) {
          window.carrotBench = { frames: benchFrames, ms: now - benchStart, fps: benchFrames * 1000 / (now - benchStart), waitMs: waited - waitedAtStart, yields: yields - yieldsAtStart };
          console.log('bench ' + JSON.stringify(window.carrotBench));
        }
      }
      pending = pixels;
      return limited || now - lastYield >= 16 ? 1 : 0;
    },
    async carrotWait() {
      const t0 = performance.now();
      yields++;
      draw();
      if (limited) {
        // the next display frame at or after the time this frame is due: 60 a second on any refresh rate
        nextDue += 1000 / NES_FPS;
        let now = performance.now();
        if (now - nextDue > 100) nextDue = now; // fell behind (tab hidden, slow machine): start over
        while (now < nextDue - 2) now = await nextDisplayFrame();
      } else {
        await nextTask(); // let the page draw and read keys, then on
        nextDue = performance.now();
      }
      lastYield = performance.now();
      waited += lastYield - t0;
    },
    carrotPad() { const bits = keys | tapped | gamepads(); tapped = 0; return bits; },
  };

  // ---- input: bit n = Optcarrot::Pad constant n (A B SELECT START UP DOWN LEFT RIGHT)
  const KEYMAP = { KeyX: 0, KeyZ: 1, ShiftLeft: 2, ShiftRight: 2, Enter: 3, ArrowUp: 4, ArrowDown: 5, ArrowLeft: 6, ArrowRight: 7 };
  let keys = 0;
  let tapped = 0; // presses shorter than a frame still reach the game once
  addEventListener('keydown', (e) => { if (e.code in KEYMAP) { keys |= 1 << KEYMAP[e.code]; tapped |= 1 << KEYMAP[e.code]; e.preventDefault(); } });
  addEventListener('keyup', (e) => { if (e.code in KEYMAP) { keys &= ~(1 << KEYMAP[e.code]); e.preventDefault(); } });
  addEventListener('blur', () => { keys = 0; });
  function gamepads() {
    if (!navigator.getGamepads) return 0;
    let bits = 0;
    for (const pad of navigator.getGamepads()) {
      if (!pad) continue;
      const b = (i) => pad.buttons[i] && pad.buttons[i].pressed;
      if (b(1) || b(3)) bits |= 1;        // A: right face button
      if (b(0) || b(2)) bits |= 2;        // B: bottom/left face button
      if (b(8)) bits |= 4;                // Select
      if (b(9)) bits |= 8;                // Start
      if (b(12) || pad.axes[1] < -0.5) bits |= 16;
      if (b(13) || pad.axes[1] > 0.5) bits |= 32;
      if (b(14) || pad.axes[0] < -0.5) bits |= 64;
      if (b(15) || pad.axes[0] > 0.5) bits |= 128;
    }
    return bits;
  }

  // ---- start
  if (typeof WebAssembly.Suspending !== 'function') {
    status.textContent = 'This browser has no JSPI (WebAssembly.Suspending). Try Chrome or Edge 137 or newer.';
    return;
  }
  const benchmarkOnly = params.get('mode') === 'benchmark'; // optcarrot --benchmark: 180 frames, no drawing
  const out = [];
  createCarrot({
    ...hooks,
    arguments: (benchmarkOnly ? [] : ['--web']).concat(params.get('args') ? params.get('args').split(',') : []),
    print: (line) => { out.push(line); console.log(line); if (benchmarkOnly) status.textContent = out.join('\n'); },
    printErr: (line) => console.warn(line),
  }).then((m) => { module = m; });
  status.textContent = benchmarkOnly ? 'Running optcarrot --benchmark ...' : '';
  window.carrotOutput = out;

  // ---- sizes and measured numbers
  fetch('build.json').then((r) => r.json()).then((b) => {
    const kb = (n) => (n / 1024).toFixed(0) + ' KB';
    document.getElementById('wasm-raw').textContent = kb(b.wasm_bytes);
    document.getElementById('wasm-gz').textContent = kb(b.wasm_gzip_bytes);
  }).catch(() => {});
  fetch('results.json').then((r) => r.json()).then(renderChart).catch(() => {});

  function renderChart(results) {
    const chart = document.getElementById('chart'), table = document.getElementById('table');
    const max = Math.max(...results.rows.map((r) => r.fps));
    for (const r of results.rows) {
      const row = document.createElement('div'); row.className = 'row';
      row.title = `${r.label}: ${r.fps.toFixed(0)} fps (${r.detail})`;
      const pct = (100 * r.fps / max).toFixed(2);
      row.innerHTML = `<div class="label">${r.label}</div><div class="track"><div class="bar ${r.kind}" style="width:${pct}%"></div>` +
        `<span class="value" style="left:calc(${Math.min(pct, 88)}% + 8px)">${r.fps.toFixed(0)}</span></div>`;
      if (pct > 88) row.querySelector('.value').style.left = 'auto', row.querySelector('.value').style.right = '8px';
      chart.appendChild(row);
    }
    table.innerHTML = '<tr><th>Build</th><th>fps</th><th>How</th></tr>' +
      results.rows.map((r) => `<tr><td>${r.label}</td><td class="n">${r.fps.toFixed(1)}</td><td>${r.detail}</td></tr>`).join('');
    document.getElementById('method').textContent = results.method;
  }
})();
