// Headless Chromium checks of site/:  node tools/check.js [shot.png]
//  1. ?mode=benchmark  -> optcarrot --benchmark output (checksum must be 59662)
//  2. the game, limited to 60 fps: press Start, play a little, screenshot, fps meter
const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
const site = process.env.SITE || path.join(__dirname, '../site');
(async () => {
  const port = 8900 + Math.floor(Math.random() * 90);
  const server = spawn('python3', [path.join(__dirname, 'serve.py'), site, String(port)], { stdio: 'inherit' });
  await new Promise((r) => setTimeout(r, 500));
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1200, height: 900 } });
  page.on('console', (m) => { if (process.env.VERBOSE) console.error('console:', m.text()); });
  page.on('pageerror', (e) => console.error('pageerror:', e.message));
  const url = `http://127.0.0.1:${port}/`;
  await page.goto(url + '?mode=benchmark');
  await page.waitForFunction(() => (window.carrotOutput || []).some((l) => l.startsWith('checksum')), null, { timeout: 120000 });
  console.log('benchmark mode:', (await page.evaluate(() => window.carrotOutput)).join(' | '));
  await page.goto(url);
  await page.waitForTimeout(3000);
  for (let i = 0; i < 3; i++) { await page.keyboard.press('Enter', { delay: 200 }); await page.waitForTimeout(1500); }
  await page.keyboard.down('ArrowRight'); await page.waitForTimeout(1500); await page.keyboard.up('ArrowRight');
  await page.waitForTimeout(1000);
  console.log('limited fps meter:', await page.textContent('#fps'), await page.textContent('#speed'));
  await page.screenshot({ path: process.argv[2] || path.join(__dirname, '../media/screenshot.png'), fullPage: true });
  await browser.close(); server.kill();
})().catch((e) => { console.error(e); process.exit(1); });
