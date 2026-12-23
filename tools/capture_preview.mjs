import { spawn } from 'node:child_process';
import { mkdir, writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';

const chrome = process.env.CHROME_PATH ?? 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const processHandle = spawn(chrome, ['--headless=new', '--disable-gpu', '--no-first-run', '--hide-scrollbars', '--remote-debugging-port=9223', `--user-data-dir=${resolve('build/capture-profile')}`], { windowsHide: true, stdio: 'ignore' });
let socket;
try {
  let target;
  for (let i = 0; i < 50; i++) {
    try { const tabs = await (await fetch('http://127.0.0.1:9223/json/list')).json(); target = tabs.find(t => t.type === 'page'); if (target) break; } catch {}
    await delay(200);
  }
  if (!target) throw new Error('Chrome DevTools did not start.');
  socket = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((res, rej) => { socket.addEventListener('open', res, { once: true }); socket.addEventListener('error', rej, { once: true }); });
  let id = 0;
  const waiting = new Map();
  socket.addEventListener('message', e => { const m = JSON.parse(e.data); if (m.id && waiting.has(m.id)) { const { res, rej } = waiting.get(m.id); waiting.delete(m.id); m.error ? rej(m.error) : res(m.result); } });
  const call = (method, params = {}) => new Promise((res, rej) => { const key = ++id; waiting.set(key, { res, rej }); socket.send(JSON.stringify({ id: key, method, params })); });
  await mkdir('docs/previews', { recursive: true });
  for (const [name, width, height, mobile] of [['desktop', 1440, 1200, false], ['iphone', 390, 844, true]]) {
    await call('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile });
    await call('Page.navigate', { url: 'http://127.0.0.1:4173' });
    await delay(8000);
    const shot = await call('Page.captureScreenshot', { format: 'png' });
    await writeFile(`docs/previews/${name}.png`, Buffer.from(shot.data, 'base64'));
    console.log(`Captured ${name}`);
  }
  await call('Browser.close');
} finally { socket?.close(); processHandle.kill(); }
