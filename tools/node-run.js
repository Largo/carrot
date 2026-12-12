// node --experimental-wasm-jspi tools/node-run.js build/oc.js [args...]: errors without the one-line source dump
process.on('uncaughtException', (e) => { console.error(String(e && e.stack || e).slice(0, 2000)); process.exit(1); });
process.on('unhandledRejection', (e) => { console.error(String(e && e.stack || e).slice(0, 2000)); process.exit(1); });
const script = require('path').resolve(process.argv[2]);
process.argv.splice(1, 2, script);
require(script);
