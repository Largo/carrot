// Unthrottled carrot.wasm in headless Chromium:  node tools/bench-wasm.js [runs=3]
//  turbo:     the playable page with "Limit to 60 fps" off (draws ~60 times a second, reads input),
//             600 frames timed after 120 frames of warm-up (?bench=600&warmup=120)
//  benchmark: optcarrot --benchmark inside the page (no drawing): fps of the last 10 of 180 frames
const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
const median = (a) => [...a].sort((x, y) => x - y)[Math.floor(a.length / 2)];
(async () => {
  const runs = Number(process.argv[2] || 3);
  const port = 8900 + Math.floor(Math.random() * 90);
  const server = spawn('python3', [path.join(__dirname, 'serve.py'), process.env.SITE || path.join(__dirname, '../site'), String(port)], { stdio: 'inherit' });
  await new Promise((r) => setTimeout(r, 500));
  const browser = await chromium.launch();
  const turbo = [], bench = [];
  for (let i = 0; i < runs; i++) {
    const page = await browser.newPage();
    await page.goto(`http://127.0.0.1:${port}/?bench=600&warmup=120`);
    await page.waitForFunction(() => window.carrotBench, null, { timeout: 300000, polling: 200 });
    const tb = await page.evaluate(() => window.carrotBench); if (process.env.VERBOSE) console.error(tb); turbo.push(tb.fps);
    await page.close();
    const p2 = await browser.newPage();
    await p2.goto(`http://127.0.0.1:${port}/?mode=benchmark`);
    await p2.waitForFunction(() => (window.carrotOutput || []).some((l) => l.startsWith('checksum')), null, { timeout: 300000 });
    const out = await p2.evaluate(() => window.carrotOutput);
    bench.push(parseFloat(out.find((l) => l.startsWith('fps')).split(' ')[1]));
    console.error(`run ${i + 1}: turbo ${turbo[i].toFixed(1)} fps, --benchmark ${bench[i].toFixed(1)} fps, ${out.find((l) => l.startsWith('checksum'))}`);
    await p2.close();
  }
  console.log(JSON.stringify({ chromium: browser.version(), turbo, bench, turbo_median: median(turbo), bench_median: median(bench) }));
  await browser.close(); server.kill();
})().catch((e) => { console.error(e); process.exit(1); });
