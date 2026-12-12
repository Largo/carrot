// Runs an Emscripten build in headless Chromium (JSPI needs a browser engine; node 22 lacks
// WebAssembly.Suspending) and prints its stdout:  node tools/headless.js DIR SCRIPT.js [args...]
const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
(async () => {
  const [dir, script, ...args] = process.argv.slice(2);
  const port = 8700 + Math.floor(Math.random() * 200);
  const server = spawn('python3', [path.join(__dirname, 'serve.py'), dir, String(port)], { stdio: 'inherit' });
  await new Promise((r) => setTimeout(r, 500));
  console.error('serving', port); const browser = await chromium.launch(); console.error('launched');
  const page = await browser.newPage();
  if (process.env.VERBOSE) page.on('console', (m) => console.error('console:', m.text()));
  await page.goto(`http://127.0.0.1:${port}/${script}`.replace(/[^/]*$/, '') + 'nonexistent').catch(() => {});
  console.error('loaded');
  const out = await page.evaluate(async ({ script, args }) => {
    const lines = [];
    return await new Promise((resolve) => {
      window.Module = {
        arguments: args, print: (t) => { lines.push(t); console.log(t); clearTimeout(window.idle); window.idle = setTimeout(() => resolve(lines.concat(['(idle 3 s, done)'])), 3000); }, printErr: (t) => { lines.push('ERR ' + t); console.log('ERR ' + t); },
        onExit: (code) => resolve(lines.concat(['exit ' + code])),
        onAbort: (what) => resolve(lines.concat(['abort ' + what])),
      };
      window.addEventListener('error', (e) => resolve(lines.concat(['error ' + e.message])));
      window.addEventListener('unhandledrejection', (e) => resolve(lines.concat(['rejection ' + (e.reason && e.reason.stack || e.reason)])));
      const s = document.createElement('script'); s.src = '/' + script; document.body.appendChild(s);
    });
  }, { script, args });
  console.log(out.join('\n'));
  await browser.close(); server.kill();
})();
