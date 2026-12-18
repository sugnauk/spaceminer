// Temporary diagnostic: load the web build in Edge/Chrome on Windows and log what happens.
import { chromium } from 'playwright';
import fs from 'fs';
const [channel, angle, secs, tag] = process.argv.slice(2);
const args = ['--ignore-gpu-blocklist', '--enable-unsafe-swiftshader'];
if (angle !== 'default') args.push('--use-angle=' + angle);
const b = await chromium.launch({ channel, headless: false, args });
const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
const log = [];
const say = (s) => { const l = `[${((Date.now() - t0) / 1000).toFixed(1)}] ${s}`; console.log(l); log.push(l); };
const t0 = Date.now();
p.on('console', m => say(`console.${m.type()}: ${m.text().slice(0, 600)}`));
p.on('pageerror', e => say('pageerror: ' + e.message));
p.on('crash', () => say('PAGE CRASHED'));
await p.addInitScript(() => {
  const orig = HTMLCanvasElement.prototype.getContext;
  HTMLCanvasElement.prototype.getContext = function (...a) {
    const ctx = orig.apply(this, a);
    if (ctx && !this.__hooked) {
      this.__hooked = true;
      this.addEventListener('webglcontextlost', () => console.error('WEBGL CONTEXT LOST'));
      try { const e = ctx.getExtension && ctx.getExtension('WEBGL_debug_renderer_info'); if (e) console.log('GPU: ' + ctx.getParameter(e.UNMASKED_RENDERER_WEBGL)); } catch (x) {}
    }
    return ctx;
  };
});
await p.goto('http://localhost:8765/index.html');
for (let i = 0; i < +secs; i += 15) {
  await p.waitForTimeout(15000).catch(() => {});
  try { await p.screenshot({ path: `shots/${tag}_${String(i + 15).padStart(3, '0')}.png`, timeout: 10000 }); say('shot ' + (i + 15)); }
  catch (e) { say('screenshot failed: ' + e.message.split('\n')[0]); }
}
fs.writeFileSync(`shots/${tag}.log`, log.join('\n'));
await b.close().catch(() => {});
