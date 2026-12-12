// 20-second video of the page in headless Chromium: 10 s playing at 60 fps, then 10 s turbo.
//   node tools/record.js  ->  media/carrot.webm (and media/carrot.mp4 if ffmpeg is there)
const { chromium } = require('playwright');
const { spawn, execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');
const media = path.join(__dirname, '../media');
(async () => {
  const port = 8900 + Math.floor(Math.random() * 90);
  const server = spawn('python3', [path.join(__dirname, 'serve.py'), process.env.SITE || path.join(__dirname, '../site'), String(port)], { stdio: 'inherit' });
  await new Promise((r) => setTimeout(r, 500));
  const browser = await chromium.launch();
  const size = { width: 1160, height: 760 };
  const context = await browser.newContext({ viewport: size, recordVideo: { dir: media, size } });
  const page = await context.newPage();
  await page.goto(`http://127.0.0.1:${port}/`);
  await page.evaluate(() => document.querySelector('.player').scrollIntoView());
  const t0 = Date.now();
  const hold = async (key, ms) => { await page.keyboard.down(key); await page.waitForTimeout(ms); await page.keyboard.up(key); };
  await page.waitForTimeout(1500);
  await page.keyboard.press('Enter'); await page.waitForTimeout(1200);
  await page.keyboard.press('Enter'); await page.waitForTimeout(800);
  // wander the cursor and turn pieces (X = A button)
  const moves = ['ArrowLeft', 'ArrowUp', 'ArrowRight', 'ArrowDown'];
  let i = 0;
  while (Date.now() - t0 < 10000) {
    await hold(moves[i % 4], 120 + 60 * (i % 3)); await page.keyboard.press('KeyX'); await page.waitForTimeout(150); i++;
  }
  const limited = await page.textContent('#fps');
  await page.click('#limit'); // turbo
  while (Date.now() - t0 < 20000) {
    await hold(moves[i % 4], 100); await page.keyboard.press('KeyX'); await page.waitForTimeout(250); i++;
  }
  const turbo = await page.textContent('#fps');
  console.log(`meter: limited ${limited} fps, turbo ${turbo} fps`);
  const video = page.video();
  await context.close();
  const file = await video.path();
  fs.renameSync(file, path.join(media, 'carrot.webm'));
  await browser.close(); server.kill();
  try {
    execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', path.join(media, 'carrot.webm'), '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '20', '-movflags', '+faststart', path.join(media, 'carrot.mp4')]);
  } catch (e) { console.error('no mp4:', e.message); }
})().catch((e) => { console.error(e); process.exit(1); });
