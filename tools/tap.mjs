// Drives the built web app in headless Chrome over the DevTools protocol so a
// capture can show the result of a real tap, not a seeded state.
//
// usage: node tools/tap.mjs '<json actions>'
//   actions: [{"goto":"http://..."},{"wait":6000},{"click":[195,300]},
//             {"backspaces":3},{"text":"500"},{"shot":"/downloads/x.png"}]
//
// Coordinates are CSS pixels in the 390x844 viewport.
import { spawn } from 'node:child_process';
import { mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const PORT = 9333;
const actions = JSON.parse(process.argv[2] || '[]');
const url = process.argv[3] || 'http://localhost:8099/';

// TAP_PROFILE reuses one browser profile, so a second run is a real cold
// launch on the same saved storage rather than a reload in the same session.
const prof = process.env.TAP_PROFILE || mkdtempSync(join(tmpdir(), 'tap-'));
const chrome = spawn('google-chrome', [
  '--headless=new',
  '--enable-unsafe-swiftshader',
  '--use-gl=angle',
  '--use-angle=swiftshader',
  '--no-sandbox',
  '--hide-scrollbars',
  `--remote-debugging-port=${PORT}`,
  `--user-data-dir=${prof}`,
  `--window-size=${process.env.TAP_SIZE || '390,844'}`,
  '--force-device-scale-factor=2',
  'about:blank',
], { stdio: 'ignore' });

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function target() {
  for (let i = 0; i < 100; i++) {
    try {
      const res = await fetch(`http://127.0.0.1:${PORT}/json/list`);
      const list = await res.json();
      const page = list.find((t) => t.type === 'page' && t.webSocketDebuggerUrl);
      if (page) return page.webSocketDebuggerUrl;
    } catch { /* chrome not up yet */ }
    await sleep(150);
  }
  throw new Error('no devtools target');
}

const ws = new WebSocket(await target());
await new Promise((r) => ws.addEventListener('open', r, { once: true }));

let seq = 0;
const pending = new Map();
ws.addEventListener('message', (ev) => {
  const msg = JSON.parse(ev.data);
  if (msg.method === 'Runtime.exceptionThrown') {
    const d = msg.params.exceptionDetails;
    const frames = (d.stackTrace && d.stackTrace.callFrames || [])
      .slice(0, 6)
      .map((f) => `${f.functionName || '(anon)'} @ ${f.url || ''}:${f.lineNumber}:${f.columnNumber}`)
      .join(' | ');
    console.log('EXCEPTION:', d.text, '| value:', d.exception && (d.exception.description || d.exception.value) || '', '| at', `${d.url || ''}:${d.lineNumber}:${d.columnNumber}`, '| frames:', frames);
  }
  if (msg.method === 'Runtime.consoleAPICalled') {
    console.log('CONSOLE ' + msg.params.type + ':', msg.params.args.map((a) => a.value || a.description || '').join(' ').slice(0, 1200));
  }
  if (msg.id && pending.has(msg.id)) {
    pending.get(msg.id)(msg);
    pending.delete(msg.id);
  }
});

function send(method, params = {}) {
  const id = ++seq;
  return new Promise((resolve, reject) => {
    pending.set(id, (msg) => (msg.error ? reject(new Error(`${method}: ${msg.error.message}`)) : resolve(msg.result)));
    ws.send(JSON.stringify({ id, method, params }));
  });
}

await send('Page.enable');
await send('Runtime.enable');
const [VW, VH] = (process.env.TAP_SIZE || '390,844').split(',').map(Number);
await send('Emulation.setDeviceMetricsOverride', { width: VW, height: VH, deviceScaleFactor: 2, mobile: false });
await send('Page.setDownloadBehavior', { behavior: 'allow', downloadPath: process.env.DL_DIR || '/downloads/dl' }).catch((e) => console.log('download behavior:', e.message));

// Chrome's hit space is a little larger than the painted 390x844, so a click
// lands slightly above and left of the coordinate given. CLICK_SCALE corrects
// it, letting every coordinate in a script be the painted one.
const CLICK_SCALE = parseFloat(process.env.CLICK_SCALE || '1');

async function click([px, py]) {
  const x = px * CLICK_SCALE;
  const y = py * CLICK_SCALE;
  const base = { x, y, button: 'left', clickCount: 1 };
  await send('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y });
  await send('Input.dispatchMouseEvent', { type: 'mousePressed', ...base });
  await send('Input.dispatchMouseEvent', { type: 'mouseReleased', ...base });
}

async function key(name, code, vk) {
  await send('Input.dispatchKeyEvent', { type: 'rawKeyDown', key: name, code, windowsVirtualKeyCode: vk, nativeVirtualKeyCode: vk });
  await send('Input.dispatchKeyEvent', { type: 'keyUp', key: name, code, windowsVirtualKeyCode: vk, nativeVirtualKeyCode: vk });
}

await send('Page.navigate', { url });
await sleep(7000);
const probe = await send('Runtime.evaluate', { expression: 'JSON.stringify({w:innerWidth,h:innerHeight,dpr:devicePixelRatio})', returnByValue: true });
console.log('viewport', probe.result.value);

for (const a of actions) {
  if (a.goto) { await send('Page.navigate', { url: a.goto }); await sleep(7000); }
  if (a.wait) await sleep(a.wait);
  if (a.click) { await click(a.click); await sleep(700); }
  if (a.triple) {
    const [x, y] = a.triple;
    await send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', clickCount: 1 });
    await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', clickCount: 1 });
    await send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', clickCount: 2 });
    await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', clickCount: 2 });
    await send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', clickCount: 3 });
    await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', clickCount: 3 });
    await sleep(500);
  }
  if (a.longpress) {
    const [x, y] = a.longpress;
    await send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', clickCount: 1 });
    await sleep(900);
    await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', clickCount: 1 });
    await sleep(900);
  }
  if (a.scroll) {
    const [sx, sy, dy] = a.scroll;
    await send('Input.dispatchMouseEvent', { type: 'mouseWheel', x: sx, y: sy, deltaX: 0, deltaY: dy });
    await sleep(700);
  }
  if (a.backspaces) { for (let i = 0; i < a.backspaces; i++) { await key('Backspace', 'Backspace', 8); await sleep(80); } }
  if (a.text) { await send('Input.insertText', { text: a.text }); await sleep(300); }
  if (a.eval) {
    const r = await send('Runtime.evaluate', { expression: a.eval, returnByValue: true });
    console.log('EVAL', JSON.stringify(r.result ? r.result.value : null));
  }
  if (a.shot) {
    const { data } = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
    writeFileSync(a.shot, Buffer.from(data, 'base64'));
    console.log(a.shot, Buffer.from(data, 'base64').length);
  }
}

ws.close();
// SIGTERM and a short wait, so Chrome flushes localStorage to the profile
// before it exits; a SIGKILL drops the writes and the profile comes back empty.
chrome.kill('SIGTERM');
await sleep(2500);
chrome.kill('SIGKILL');
process.exit(0);
