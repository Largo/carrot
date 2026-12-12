// optcarrot --benchmark with extra args in headless Chromium:  SITE=dir node tools/checksum.js --frames 3000
const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
(async () => {
  const port = 8900 + Math.floor(Math.random() * 90);
  const server = spawn('python3', [path.join(__dirname, 'serve.py'), process.env.SITE || path.join(__dirname, '../site'), String(port)], { stdio: 'inherit' });
  await new Promise((r) => setTimeout(r, 500));
  const browser = await chromium.launch();
  const page = await browser.newPage();
  await page.goto(`http://127.0.0.1:${port}/?mode=benchmark&args=${process.argv.slice(2).join(',')}`);
  await page.waitForFunction(() => (window.carrotOutput || []).some((l) => l.startsWith('checksum')), null, { timeout: 600000 });
  console.log((await page.evaluate(() => window.carrotOutput)).join(' | '));
  await browser.close(); server.kill();
})().catch((e) => { console.error(e); process.exit(1); });
