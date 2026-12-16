import fs from 'node:fs';
import path from 'node:path';

const endpoint = 'http://127.0.0.1:9224';
const list = await (await fetch(`${endpoint}/json/list`)).json();
const target = list.find((item) => item.type === 'page');
if (!target) throw new Error('PDF browser target not found');
const ws = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((resolve, reject) => {
  ws.addEventListener('open', resolve, {once: true});
  ws.addEventListener('error', reject, {once: true});
});
let id = 0;
const pending = new Map();
ws.addEventListener('message', (event) => {
  const message = JSON.parse(event.data);
  if (!message.id || !pending.has(message.id)) return;
  const item = pending.get(message.id);
  pending.delete(message.id);
  if (message.error) item.reject(new Error(JSON.stringify(message.error)));
  else item.resolve(message.result);
});
const send = (method, params = {}) => new Promise((resolve, reject) => {
  const callId = ++id;
  pending.set(callId, {resolve, reject});
  ws.send(JSON.stringify({id: callId, method, params}));
});
await send('Page.enable');
await send('Emulation.setDeviceMetricsOverride', {
  width: 900, height: 1200, deviceScaleFactor: 1,
  mobile: false, screenWidth: 900, screenHeight: 1200
});
const outDir = 'E:/kuliah/Project/manual_revision_pages2';
fs.mkdirSync(outDir, {recursive: true});
await send('Page.navigate', {url: 'file:///E:/kuliah/Project/manual_revision_print.pdf#page=1&zoom=page-fit'});
await new Promise((resolve) => setTimeout(resolve, 1800));
await send('Input.dispatchMouseEvent', {type: 'mousePressed', x: 520, y: 600, button: 'left', clickCount: 1});
await send('Input.dispatchMouseEvent', {type: 'mouseReleased', x: 520, y: 600, button: 'left', clickCount: 1});
for (let page = 1; page <= 33; page++) {
  if (page > 1) {
    await send('Input.dispatchKeyEvent', {type: 'keyDown', key: 'PageDown', code: 'PageDown'});
    await send('Input.dispatchKeyEvent', {type: 'keyUp', key: 'PageDown', code: 'PageDown'});
    await new Promise((resolve) => setTimeout(resolve, 550));
  }
  const shot = await send('Page.captureScreenshot', {format: 'png', fromSurface: true, captureBeyondViewport: false});
  const file = path.join(outDir, `page-${String(page).padStart(2, '0')}.png`);
  fs.writeFileSync(file, Buffer.from(shot.data, 'base64'));
  console.log(file);
}
ws.close();
