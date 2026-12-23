'use strict';
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
process.env.GCLOUD_PROJECT='demo-mediflow';
process.env.FIRESTORE_EMULATOR_HOST='127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST='127.0.0.1:9099';
const {db,Timestamp,pkDate}=require('../src/common');
const {scheduleSlots}=require('../src/management');
const prefix=`qa_${Date.now()}`;
const cleanup=[];
const tokens={};
async function token(email){if(!tokens[email]){const response=await fetch('http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-key',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({email,password:'MediFlow123!',returnSecureToken:true})});const body=await response.json();assert.ok(body.idToken,JSON.stringify(body.error));tokens[email]=body.idToken;}return tokens[email];}
async function call(name,data,email='patient1@mediflow.test'){
  const response=await fetch(`http://127.0.0.1:5001/demo-mediflow/us-central1/${name}`,{method:'POST',headers:{'Content-Type':'application/json',...(email?{Authorization:`Bearer ${await token(email)}`}:{})},body:JSON.stringify({data}),signal:AbortSignal.timeout(60000)});
  const body=await response.json();if(body.error){const e=new Error(body.error.message);e.code=body.error.status;throw e;}return body.result;
}
async function slot(suffix,offset=10){const id=`${prefix}_${suffix}`;const starts=Date.now()+offset*60000;const data={doctorId:'d1',hospitalId:'h1',departmentId:'h1_s0',sessionId:`${prefix}_session`,date:pkDate(starts),startsAt:Timestamp.fromMillis(starts),endsAt:Timestamp.fromMillis(starts+1800000),blocked:false,bookedBy:null};await db.doc(`time_slots/${id}`).set(data);cleanup.push(`time_slots/${id}`);return id;}
async function book(suffix,slotId,email){const requestId=`${prefix}_${suffix}`;cleanup.push(`appointments/${requestId}`,`queue_entries/${requestId}`);await call('bookAppointment',{requestId,slotId,reason:'Fictional test consultation'},email);return requestId;}
after(async()=>{cleanup.push(`queues/${prefix}_session`);for(const path of cleanup)await db.doc(path).delete();const notifications=await db.collection('notifications').get();for(const n of notifications.docs)if(n.data().appointmentId?.startsWith(prefix))await n.ref.delete();const logs=await db.collection('audit_logs').get();for(const a of logs.docs)if(a.data().targetId?.startsWith(prefix))await a.ref.delete();});

test('trusted healthcare workflows in Firebase emulators',async t=>{
  await t.test('unauthenticated mutations are denied',async()=>{await assert.rejects(call('bookAppointment',{},null),{code:'UNAUTHENTICATED'});});
  let first,firstSlot;
  await t.test('concurrent bookings cannot claim the same slot',async()=>{
    firstSlot=await slot('concurrent_slot');const ids=[`${prefix}_concurrent_a`,`${prefix}_concurrent_b`];ids.forEach(id=>cleanup.push(`appointments/${id}`));
    const results=await Promise.allSettled(ids.map((requestId,i)=>call('bookAppointment',{requestId,slotId:firstSlot,reason:'Fictional test consultation'},`patient${i+1}@mediflow.test`)));
    assert.equal(results.filter(r=>r.status==='fulfilled').length,1);assert.equal(results.filter(r=>r.status==='rejected')[0].reason.code,'ALREADY_EXISTS');
    const saved=await db.doc(`time_slots/${firstSlot}`).get();first=saved.data().bookedBy;assert.ok(ids.includes(first));
  });
  await t.test('other patients and other hospitals cannot cancel a visit',async()=>{
    const a=(await db.doc(`appointments/${first}`).get()).data();const other=a.patientId==='patient1'?'patient2@mediflow.test':'patient1@mediflow.test';
    await assert.rejects(call('changeAppointment',{appointmentId:first,action:'cancel'},other),{code:'PERMISSION_DENIED'});
    await assert.rejects(call('changeAppointment',{appointmentId:first,action:'cancel'},'admin2@mediflow.test'),{code:'PERMISSION_DENIED'});
  });
  await t.test('rescheduling is atomic and keeps the old slot on conflict',async()=>{
    const old=await slot('reschedule_old',20),next=await slot('reschedule_next',25),busy=await slot('reschedule_busy',30);
    const a=await book('reschedule',old,'patient1@mediflow.test');await book('reserved',busy,'patient2@mediflow.test');
    await assert.rejects(call('changeAppointment',{appointmentId:a,action:'reschedule',newSlotId:busy}),{code:'ALREADY_EXISTS'});
    assert.equal((await db.doc(`time_slots/${old}`).get()).data().bookedBy,a);
    await call('changeAppointment',{appointmentId:a,action:'reschedule',newSlotId:next});
    assert.equal((await db.doc(`time_slots/${old}`).get()).data().bookedBy,null);assert.equal((await db.doc(`time_slots/${next}`).get()).data().bookedBy,a);
    await call('changeAppointment',{appointmentId:a,action:'cancel'});assert.equal((await db.doc(`time_slots/${next}`).get()).data().bookedBy,null);
    await book('released_slot',next,'patient2@mediflow.test');
  });
  await t.test('QR check-in validates hospital, time window and duplicates',async()=>{
    const a=await book('checkin_a',await slot('checkin_slot_a',5),'patient1@mediflow.test');const b=await book('checkin_b',await slot('checkin_slot_b',10),'patient2@mediflow.test');
    await assert.rejects(call('checkIn',{appointmentId:a},'admin2@mediflow.test'),{code:'PERMISSION_DENIED'});
    await assert.rejects(call('checkIn',{appointmentId:a},'patient1@mediflow.test'),{code:'PERMISSION_DENIED'});
    const checked=await Promise.all([call('checkIn',{appointmentId:a},'admin1@mediflow.test'),call('checkIn',{appointmentId:b},'admin1@mediflow.test')]);assert.equal(new Set(checked.map(r=>r.token)).size,2);
    await assert.rejects(call('checkIn',{appointmentId:a},'admin1@mediflow.test'),{code:'FAILED_PRECONDITION'});
    const future=await book('too_early',await slot('tomorrow',1440),'patient1@mediflow.test');await assert.rejects(call('checkIn',{appointmentId:future},'admin1@mediflow.test'),{code:'FAILED_PRECONDITION'});
  });
  await t.test('queue calls serialize and enforce consultation lifecycle',async()=>{
    const sessionId=`${prefix}_session`;const actions=await Promise.allSettled([call('queueAction',{sessionId,action:'call_next'},'doctor1@mediflow.test'),call('queueAction',{sessionId,action:'call_next'},'doctor1@mediflow.test')]);
    assert.equal(actions.filter(r=>r.status==='fulfilled').length,1);assert.equal(actions.filter(r=>r.status==='rejected')[0].reason.code,'FAILED_PRECONDITION');
    await assert.rejects(call('queueAction',{sessionId,action:'complete'},'doctor1@mediflow.test'),{code:'FAILED_PRECONDITION'});
    await assert.rejects(call('queueAction',{sessionId,action:'start'},'doctor2@mediflow.test'),{code:'PERMISSION_DENIED'});
    await call('queueAction',{sessionId,action:'start'},'doctor1@mediflow.test');const before=(await db.doc(`queues/${sessionId}`).get()).data();
    await call('queueAction',{sessionId,action:'complete'},'doctor1@mediflow.test');assert.equal((await db.doc(`appointments/${before.currentAppointmentId}`).get()).data().status,'completed');
    await call('queueAction',{sessionId,action:'call_next'},'doctor1@mediflow.test');await call('queueAction',{sessionId,action:'defer'},'doctor1@mediflow.test');assert.equal((await db.doc(`queues/${sessionId}`).get()).data().currentAppointmentId,null);
  });
  await t.test('schedule generation respects breaks and refuses booked conflicts',async()=>{
    const schedule={days:[0,1,2,3,4,5,6],startMinute:540,endMinute:960,duration:30,breakStart:720,breakEnd:780,leaveDates:[]};
    const generated=scheduleSlots('test','h1','h1_s0',schedule);assert.ok(generated.length>0);assert.ok(generated.every(s=>s.minute<720||s.minute>=780));
    await assert.rejects(call('saveSchedule',{doctorId:'d1',schedule:{...schedule,days:[0]}},'doctor1@mediflow.test'),{code:'FAILED_PRECONDITION'});
    await assert.rejects(call('saveSchedule',{doctorId:'d1',schedule},'doctor2@mediflow.test'),{code:'PERMISSION_DENIED'});
  });
  await t.test('unverified accounts cannot book and client role input cannot elevate',async()=>{
    const {getAuth}=require('firebase-admin/auth');const email=`${prefix}@mediflow.test`;const u=await getAuth().createUser({email,password:'MediFlow123!',emailVerified:false});
    try{await call('completePatientProfile',{name:'QA Patient',role:'admin',hospitalId:'h1'},email);assert.equal((await db.doc(`users/${u.uid}`).get()).data().role,'patient');await assert.rejects(call('bookAppointment',{requestId:`${prefix}_unverified`,slotId:firstSlot,reason:'Fictional test consultation'},email),{code:'PERMISSION_DENIED'});}finally{await db.doc(`users/${u.uid}`).delete();await getAuth().deleteUser(u.uid);}
  });
  await t.test('only hospital administrators can create scoped walk-in appointments',async()=>{
    const slotId=await slot('walkin_slot',35),requestId=`${prefix}_walkin`;cleanup.push(`appointments/${requestId}`);
    await assert.rejects(call('createWalkIn',{requestId,slotId,patientEmail:'patient1@mediflow.test',reason:'Walk-in test consultation'},'doctor1@mediflow.test'),{code:'PERMISSION_DENIED'});
    await assert.rejects(call('createWalkIn',{requestId,slotId,patientEmail:'patient1@mediflow.test',reason:'Walk-in test consultation'},'admin2@mediflow.test'),{code:'PERMISSION_DENIED'});
    await call('createWalkIn',{requestId,slotId,patientEmail:'patient1@mediflow.test',reason:'Walk-in test consultation'},'admin1@mediflow.test');assert.equal((await db.doc(`appointments/${requestId}`).get()).data().patientId,'patient1');
  });
  await t.test('reminders are hospital-scoped and idempotent',async()=>{
    const first=await call('sendHospitalReminders',{},'admin1@mediflow.test');assert.ok(first.created>=1);
    const second=await call('sendHospitalReminders',{},'admin1@mediflow.test');assert.equal(second.created,0);
    await assert.rejects(call('sendHospitalReminders',{},'patient1@mediflow.test'),{code:'PERMISSION_DENIED'});
  });
  await t.test('administration cannot edit another hospital or invalidate active bookings',async()=>{
    await assert.rejects(call('manageDepartment',{departmentId:'h2_s0',name:'Wrong hospital',active:true},'admin1@mediflow.test'),{code:'PERMISSION_DENIED'});
    await assert.rejects(call('manageDepartment',{departmentId:'h1_s0',name:'Cardiology',active:false},'admin1@mediflow.test'),{code:'FAILED_PRECONDITION'});
    const d=(await db.doc('doctors/d1').get()).data();await assert.rejects(call('manageDoctor',{doctorId:'d1',name:d.name,departmentId:d.departmentId,fee:d.fee,experience:d.experience,bio:d.bio,active:false},'admin1@mediflow.test'),{code:'FAILED_PRECONDITION'});
  });
});
