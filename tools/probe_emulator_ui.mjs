import {spawn} from 'node:child_process';
import {setTimeout as delay} from 'node:timers/promises';
import {writeFile,mkdir} from 'node:fs/promises';
import {resolve} from 'node:path';
const browser=spawn('C:/Program Files/Google/Chrome/Application/chrome.exe',['--headless=new','--disable-gpu','--no-first-run','--remote-debugging-port=9224',`--user-data-dir=${resolve('build/emulator-ui-profile')}`],{windowsHide:true,stdio:'ignore'});
let ws;try{
let tab;for(let i=0;i<60;i++){try{tab=(await(await fetch('http://127.0.0.1:9224/json/list')).json()).find(t=>t.type==='page');if(tab)break;}catch{}await delay(200);}
if(!tab)throw Error('Chrome did not start');ws=new WebSocket(tab.webSocketDebuggerUrl);await new Promise(r=>ws.addEventListener('open',r,{once:true}));let n=0;const pending=new Map();ws.addEventListener('message',e=>{const m=JSON.parse(e.data);if(pending.has(m.id)){const cb=pending.get(m.id);pending.delete(m.id);m.error?cb.reject(m.error):cb.resolve(m.result);}});const call=(method,params={})=>new Promise((resolve,reject)=>{pending.set(++n,{resolve,reject});ws.send(JSON.stringify({id:n,method,params}));});
await call('Emulation.setDeviceMetricsOverride',{width:1280,height:1000,deviceScaleFactor:1,mobile:false});await call('Page.navigate',{url:'http://127.0.0.1:4173/#/login'});await delay(10000);
const inspect=await call('Runtime.evaluate',{expression:`(()=>{const nodes=[];function walk(root){for(const e of root.querySelectorAll('*')){if(e.tagName.toLowerCase().includes('semantics')||e.tagName==='INPUT'){nodes.push({tag:e.tagName,role:e.getAttribute('role'),label:e.getAttribute('aria-label'),text:e.textContent?.slice(0,100),rect:JSON.stringify(e.getBoundingClientRect().toJSON())});if(e.tagName.toLowerCase()==='flt-semantics-placeholder')e.click();}if(e.shadowRoot)walk(e.shadowRoot);}}walk(document);return JSON.stringify(nodes);})()`,returnByValue:true});console.log(inspect.result.value);await delay(2000);
await mkdir('docs/previews',{recursive:true});const shot=await call('Page.captureScreenshot',{format:'png'});await writeFile('docs/previews/emulator-login.png',Buffer.from(shot.data,'base64'));
const inspect2=await call('Runtime.evaluate',{expression:`(()=>{const nodes=[];function walk(root){for(const e of root.querySelectorAll('*')){if(e.getAttribute('role')||e.tagName==='INPUT'){nodes.push({tag:e.tagName,role:e.getAttribute('role'),label:e.getAttribute('aria-label'),text:e.textContent?.slice(0,150),rect:e.getBoundingClientRect().toJSON()});}if(e.shadowRoot)walk(e.shadowRoot);}}walk(document);return JSON.stringify(nodes);})()`,returnByValue:true});console.log(inspect2.result.value);
await call('Browser.close');
}finally{ws?.close();browser.kill();}
