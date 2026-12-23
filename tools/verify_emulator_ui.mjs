import {spawn} from 'node:child_process';
import {setTimeout as delay} from 'node:timers/promises';
import {writeFile,mkdir} from 'node:fs/promises';
import {resolve} from 'node:path';
import assert from 'node:assert/strict';

const browser=spawn('C:/Program Files/Google/Chrome/Application/chrome.exe',['--headless=new','--disable-gpu','--no-first-run','--remote-debugging-port=9225',`--user-data-dir=${resolve('build/verified-ui-profile')}`],{windowsHide:true,stdio:'ignore'});
let ws;
try{
  let tab;for(let i=0;i<60;i++){try{tab=(await(await fetch('http://127.0.0.1:9225/json/list')).json()).find(t=>t.type==='page');if(tab)break;}catch{}await delay(200);}
  if(!tab)throw Error('Chrome did not start');
  ws=new WebSocket(tab.webSocketDebuggerUrl);await new Promise(r=>ws.addEventListener('open',r,{once:true}));let n=0;const pending=new Map();
  ws.addEventListener('message',e=>{const m=JSON.parse(e.data);if(pending.has(m.id)){const cb=pending.get(m.id);pending.delete(m.id);m.error?cb.reject(m.error):cb.resolve(m.result);}});
  const call=(method,params={})=>new Promise((resolve,reject)=>{pending.set(++n,{resolve,reject});ws.send(JSON.stringify({id:n,method,params}));});
  const evaluate=async expression=>(await call('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true})).result.value;
  const helpers=`function all(root=document){const out=[];for(const e of root.querySelectorAll('*')){out.push(e);if(e.shadowRoot)out.push(...all(e.shadowRoot));}return out;}`;
  const text=()=>evaluate(`(()=>{${helpers}return all().filter(e=>e.tagName==='FLT-SEMANTICS-HOST').map(e=>e.textContent).join(' ');})()`);
  const click=async label=>{const box=await evaluate(`(()=>{${helpers}const e=all().find(e=>e.getAttribute('role')&&(e.textContent.trim()===${JSON.stringify(label)}||e.getAttribute('aria-label')===${JSON.stringify(label)}));return e?e.getBoundingClientRect().toJSON():null;})()`);assert.ok(box,`Control missing: ${label}. ${await text()}`);await call('Input.dispatchMouseEvent',{type:'mousePressed',x:box.x+box.width/2,y:box.y+box.height/2,button:'left',clickCount:1});await call('Input.dispatchMouseEvent',{type:'mouseReleased',x:box.x+box.width/2,y:box.y+box.height/2,button:'left',clickCount:1});await delay(200);};
  const fill=async(label,value)=>{const found=await evaluate(`(()=>{${helpers}const e=all().find(e=>e.tagName==='INPUT'&&e.getAttribute('aria-label')===${JSON.stringify(label)});if(!e)return null;return e.getBoundingClientRect().toJSON();})()`);assert.ok(found,`Input missing: ${label}`);await call('Input.dispatchMouseEvent',{type:'mousePressed',x:found.x+20,y:found.y+found.height/2,button:'left',clickCount:1});await call('Input.dispatchMouseEvent',{type:'mouseReleased',x:found.x+20,y:found.y+found.height/2,button:'left',clickCount:1});await delay(300);await call('Input.insertText',{text:value});await delay(200);};
  await mkdir('docs/previews',{recursive:true});
  for(const [role,email,expected]of[['patient','patient1@mediflow.test','YOUR HEALTH'],['doctor','doctor1@mediflow.test','In consultation'],['admin','admin1@mediflow.test','Hospital doctors']]){
    await call('Emulation.setDeviceMetricsOverride',{width:1440,height:1100,deviceScaleFactor:1,mobile:false});
    await call('Storage.clearDataForOrigin',{origin:'http://127.0.0.1:4173',storageTypes:'all'});
    await call('Page.navigate',{url:`http://127.0.0.1:4173/?verify=${Date.now()}#/login`});await delay(6000);
    await evaluate(`(()=>{${helpers}all().find(e=>e.tagName==='FLT-SEMANTICS-PLACEHOLDER')?.click();})()`);await delay(1000);
    await fill('Email address',email);await fill('Password','MediFlow123!');await click('Sign in');
    let body='';for(let i=0;i<30;i++){body=await text();if(body.includes(expected))break;await delay(1000);}
    assert.ok(body.includes(expected),`${role} sign-in failed: ${body.slice(0,1200)}`);
    await delay(2000);
    let shot=await call('Page.captureScreenshot',{format:'png'});await writeFile(`docs/previews/${role}-connected.png`,Buffer.from(shot.data,'base64'));
    console.log(`${role}: real sign-in, role redirect and Firestore dashboard verified`);
    await call('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:1,mobile:true});await delay(1000);
    shot=await call('Page.captureScreenshot',{format:'png'});await writeFile(`docs/previews/${role}-phone.png`,Buffer.from(shot.data,'base64'));
    const routes=role==='doctor'?[['/staff/schedule','Make room for good care.'],['/staff/queue','Care, one person at a time.']]:role==='admin'?[['/staff/doctors','The people behind the care.'],['/staff/departments','Departments, connected.'],['/staff/analytics','A clearer view of care.']]:[['/appointments','Your care, all together.']];
    for(const [path,expectedPage]of routes){await evaluate(`location.hash=${JSON.stringify(path)}`);let content='';for(let i=0;i<20;i++){content=await text();if(content.includes(expectedPage)&&!content.includes('Let’s reconnect.'))break;await delay(500);}assert.ok(content.includes(expectedPage),`${role} route ${path} failed: ${content.slice(0,600)}`);assert.ok(!content.includes('Let’s reconnect.')&&!content.includes('Could not load'),`${role} route failed to load data: ${path}`);await delay(600);}
    console.log(`${role}: authenticated secondary routes verified`);
    if(role==='patient'){
      await call('Emulation.setDeviceMetricsOverride',{width:1440,height:1500,deviceScaleFactor:1,mobile:false});await delay(400);
      await evaluate("location.hash='/book/d2'");await delay(1800);
      await click('09:30 AM');await click('Continue');
      const reasonBox=await evaluate(`(()=>{${helpers}const e=all().find(e=>e.tagName==='TEXTAREA');return e?e.getBoundingClientRect().toJSON():null;})()`);assert.ok(reasonBox,'Visit note field missing');
      await call('Input.dispatchMouseEvent',{type:'mousePressed',x:reasonBox.x+20,y:reasonBox.y+30,button:'left',clickCount:1});await call('Input.dispatchMouseEvent',{type:'mouseReleased',x:reasonBox.x+20,y:reasonBox.y+30,button:'left',clickCount:1});await call('Input.insertText',{text:'Browser verification consultation'});await click('Continue');await click('Confirm appointment');
      for(let i=0;i<20;i++){if((await text()).includes('Appointment confirmed'))break;await delay(500);}assert.ok((await text()).includes('Appointment confirmed'),'Server confirmation did not appear');
      await click('Reschedule');await delay(1200);await click('10:00 AM');await click('Confirm new time');await delay(1800);assert.ok((await text()).includes('10:00 AM'),'Rescheduled time did not appear');
      await click('Cancel appointment');await delay(300);await click('Cancel visit');await delay(1500);assert.ok((await text()).includes('Appointment cancelled'),'Cancellation did not appear');
      console.log('patient: server booking, atomic rescheduling and cancellation verified through the real GUI');
    }
  }
  await call('Browser.close');
}finally{ws?.close();browser.kill();}
