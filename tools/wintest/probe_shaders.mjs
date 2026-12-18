import { chromium } from 'playwright';
const names = process.argv.slice(2);
const b = await chromium.launch({ channel: 'msedge', headless: false, args: ['--ignore-gpu-blocklist'] });
for (const n of names) {
  const p = await b.newPage();
  const t0 = Date.now();
  let done = null;
  p.on('console', m => { const t = m.text(); if (t.includes('PROBE_DONE')) done = t; if (/error|LOST/i.test(t)) console.log('  ' + n + ': ' + t.slice(0, 200)); });
  await p.goto('http://localhost:8766/index.html?s=' + n);
  while (!done && Date.now() - t0 < 120000) await new Promise(r => setTimeout(r, 500));
  console.log(`RESULT ${n}: ${done || 'TIMEOUT'} wall=${((Date.now() - t0) / 1000).toFixed(1)}s`);
  await p.close().catch(() => {});
}
await b.close();
