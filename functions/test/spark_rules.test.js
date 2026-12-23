'use strict';
const {test, before, beforeEach, after} = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {initializeTestEnvironment, assertSucceeds, assertFails} = require('@firebase/rules-unit-testing');
const {doc, collection, getDoc, getDocs, setDoc, updateDoc, deleteDoc, query, where, runTransaction, writeBatch, serverTimestamp, Timestamp} = require('firebase/firestore');
let env;
const future = Timestamp.fromMillis(Date.now() + 2 * 86400000);
const slotData = (id, extra = {}) => ({doctorId:'d1', hospitalId:'h1', departmentId:'h1_s0', date:'2030-01-02', sessionId:'d1_2030-01-02', startsAt:Timestamp.fromMillis(future.toMillis() + id * 1800000), endsAt:Timestamp.fromMillis(future.toMillis() + (id + 1) * 1800000), bookedBy:null, blocked:false, ...extra});
const client = (id = 'p1', verified = true) => env.authenticatedContext(id, {email_verified:verified, email:`${id}@mediflow.test`}).firestore();
const ownProfile = (id, extra = {}) => ({name:`Patient ${id}`, email:`${id}@mediflow.test`, role:'patient', active:true, phone:'', notifications:true, darkMode:false, createdAt:serverTimestamp(), updatedAt:serverTimestamp(), ...extra});

before(async () => {
  const [host,port]=(process.env.FIRESTORE_EMULATOR_HOST||'127.0.0.1:8080').split(':');
  env = await initializeTestEnvironment({projectId:'demo-mediflow-spark-rules', firestore:{host,port:Number(port),rules:readFileSync('../firestore.spark.rules','utf8')}});
});
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async context => {
    const db = context.firestore();
    await setDoc(doc(db,'hospitals/h1'), {name:'Sample Hospital', active:true, isPublished:true});
    await setDoc(doc(db,'doctors/d1'), {name:'Sample Doctor', fee:2000, currency:'PKR', hospitalId:'h1', departmentId:'h1_s0', active:true, isPublished:true});
    for (const id of ['p1','p2']) await setDoc(doc(db,`users/${id}`), ownProfile(id));
    for (let i=1;i<=3;i++) await setDoc(doc(db,`time_slots/s${i}`), slotData(i));
    await setDoc(doc(db,'time_slots/blocked'), slotData(4,{blocked:true}));
    await setDoc(doc(db,'time_slots/past'), slotData(5,{startsAt:Timestamp.fromMillis(Date.now()-60000)}));
  });
});
after(async () => { await env?.cleanup(); });

async function reserve(db, appointmentId, slotId, patientId = 'p1', extra = {}, {skipSlot = false, notify = false} = {}) {
  return runTransaction(db, async tx => {
    const slotRef = doc(db,`time_slots/${slotId}`);
    const slot = await tx.get(slotRef);
    const s = slot.data();
    if (s.bookedBy) throw new Error('Slot taken');
    const a = {patientId, patientName:`Patient ${patientId}`, doctorId:s.doctorId, doctorName:'Sample Doctor', hospitalId:s.hospitalId, departmentId:s.departmentId, slotId, sessionId:s.sessionId, appointmentDate:s.date, startsAt:s.startsAt, endsAt:s.endsAt, consultationFee:2000, currency:'PKR', reason:'Routine consultation', status:'confirmed', createdAt:serverTimestamp(), updatedAt:serverTimestamp(), ...extra};
    tx.set(doc(db,`appointments/${appointmentId}`), a);
    if (!skipSlot) tx.update(slotRef, {bookedBy:appointmentId, updatedAt:serverTimestamp()});
    if (notify) tx.set(doc(db,`notifications/${appointmentId}`), {ownerId:patientId, appointmentId, type:'confirmation', message:'Your appointment is confirmed. Open MediFlow for details.', read:false, createdAt:serverTimestamp()});
  });
}

async function change(db, id, newSlotId = null, {skipOld = false, skipNew = false, extra = {}} = {}) {
  return runTransaction(db, async tx => {
    const ref = doc(db,`appointments/${id}`);
    const a = (await tx.get(ref)).data();
    const newSlot = newSlotId ? (await tx.get(doc(db,`time_slots/${newSlotId}`))).data() : null;
    if (!skipOld) tx.update(doc(db,`time_slots/${a.slotId}`), {bookedBy:null, updatedAt:serverTimestamp()});
    if (newSlot) {
      if (!skipNew) tx.update(doc(db,`time_slots/${newSlotId}`), {bookedBy:id, updatedAt:serverTimestamp()});
      tx.update(ref, {slotId:newSlotId, startsAt:newSlot.startsAt, endsAt:newSlot.endsAt, sessionId:newSlot.sessionId, appointmentDate:newSlot.date, updatedAt:serverTimestamp(), rescheduledAt:serverTimestamp(), ...extra});
    } else tx.update(ref, {status:'cancelled', cancelledAt:serverTimestamp(), updatedAt:serverTimestamp(), ...extra});
  });
}

test('registration allows own patient profile and booking without email verification', async () => {
  const db = client('new',false);
  await assertSucceeds(setDoc(doc(db,'users/new'), ownProfile('new')));
  await assertFails(setDoc(doc(db,'users/other'), ownProfile('other')));
  await assertFails(setDoc(doc(client('adminFake',false),'users/adminFake'), ownProfile('adminFake',{role:'admin'})));
  await assertFails(setDoc(doc(client('extra',false),'users/extra'), ownProfile('extra',{hospitalId:'h1'})));
  await assertFails(setDoc(doc(client('wrongEmail',false),'users/wrongEmail'), ownProfile('wrongEmail',{email:'someone@mediflow.test'})));
  await assertSucceeds(reserve(db,'unverified','s1','new'));
  assert.equal((await getDoc(doc(db,'appointments/unverified'))).data().patientId,'new');
});

test('profile ownership, active state and role are protected', async () => {
  const db = client();
  await assertSucceeds(updateDoc(doc(db,'users/p1'), {name:'Updated Patient', phone:'+92 300 1234567', updatedAt:serverTimestamp()}));
  for (const update of [{role:'admin'}, {active:false}, {email:'other@mediflow.test'}, {photoUrl:'https://example.com/fake.jpg'}]) {
    await assertFails(updateDoc(doc(db,'users/p1'), {...update, updatedAt:serverTimestamp()}));
  }
  await assertFails(getDoc(doc(client('p2'),'users/p1')));
  await assertFails(getDocs(collection(db,'users')));
});

test('booking atomically reserves exactly one slot and writes its notification', async () => {
  const db = client();
  await assertSucceeds(reserve(db,'a1','s1','p1',{}, {notify:true}));
  assert.equal((await getDoc(doc(db,'appointments/a1'))).data().status,'confirmed');
  assert.equal((await getDoc(doc(db,'time_slots/s1'))).data().bookedBy,'a1');
  assert.equal((await getDoc(doc(db,'notifications/a1'))).data().ownerId,'p1');
});

test('orphan appointments and orphan slot claims are rejected', async () => {
  const db = client();
  await assertFails(reserve(db,'orphan','s1','p1',{}, {skipSlot:true}));
  await assertFails(updateDoc(doc(db,'time_slots/s1'),{bookedBy:'missing',updatedAt:serverTimestamp()}));
  assert.equal((await getDoc(doc(db,'time_slots/s1'))).data().bookedBy,null);
});

test('simultaneous bookings have one winner and preserve the slot/appointment link', async () => {
  const results = await Promise.allSettled([reserve(client(),'race1','s1'), reserve(client('p2'),'race2','s1','p2')]);
  assert.equal(results.filter(r=>r.status==='fulfilled').length,1);
  await env.withSecurityRulesDisabled(async context => {
    const db=context.firestore(), slot=(await getDoc(doc(db,'time_slots/s1'))).data();
    const records=await getDocs(collection(db,'appointments'));
    assert.equal(records.size,1);
    assert.equal(records.docs[0].id,slot.bookedBy);
  });
});

test('forged fees, patient identity, time, status and privileged fields are rejected', async () => {
  const db=client();
  let i=0;
  for (const extra of [{consultationFee:1},{patientId:'p2'},{patientName:'Fake Name'},{endsAt:future},{status:'completed'},{queueToken:1},{doctorName:'Fake Doctor'},{hospitalId:'other'}]) {
    await assertFails(reserve(db,`forged${++i}`,'s1','p1',extra));
  }
  await assertFails(reserve(db,'blocked','blocked'));
  await assertFails(reserve(db,'past','past'));
});

test('cancellation releases the slot atomically and another patient can reserve it', async () => {
  const db=client();
  await reserve(db,'a1','s1');
  await assertFails(change(db,'a1',null,{skipOld:true}));
  await assertSucceeds(change(db,'a1'));
  await assertSucceeds(reserve(client('p2'),'a2','s1','p2'));
  assert.equal((await getDoc(doc(db,'appointments/a1'))).data().status,'cancelled');
});

test('rescheduling requires releasing the old slot and reserving the new slot together', async () => {
  const db=client();
  await reserve(db,'a1','s1');
  await assertFails(change(db,'a1','s2',{skipOld:true}));
  await assertFails(change(db,'a1','s2',{skipNew:true}));
  await assertSucceeds(change(db,'a1','s2'));
  assert.equal((await getDoc(doc(db,'time_slots/s1'))).data().bookedBy,null);
  assert.equal((await getDoc(doc(db,'time_slots/s2'))).data().bookedBy,'a1');
  await assertSucceeds(change(db,'a1','s1'));
});

test('other patients cannot read, cancel, reschedule or release an owned booking', async () => {
  const db=client(), other=client('p2');
  await reserve(db,'a1','s1');
  await assertFails(getDoc(doc(other,'appointments/a1')));
  await assertFails(change(other,'a1'));
  await assertFails(change(other,'a1','s2'));
  await assertFails(updateDoc(doc(other,'time_slots/s1'),{bookedBy:null,updatedAt:serverTimestamp()}));
  await assertFails(getDocs(collection(db,'appointments')));
  await assertSucceeds(getDocs(query(collection(db,'appointments'),where('patientId','==','p1'))));
});

test('patients cannot alter availability/catalog, complete visits or change booking ownership', async () => {
  const db=client();
  await reserve(db,'a1','s1');
  for (const extra of [{patientId:'p2'},{consultationFee:0},{reason:'Changed reason'},{status:'completed'}]) {
    await assertFails(updateDoc(doc(db,'appointments/a1'),{...extra,updatedAt:serverTimestamp()}));
  }
  await assertFails(deleteDoc(doc(db,'appointments/a1')));
  await assertFails(updateDoc(doc(db,'time_slots/s2'),{blocked:true,updatedAt:serverTimestamp()}));
  await assertFails(updateDoc(doc(db,'doctors/d1'),{fee:1}));
  await assertFails(setDoc(doc(db,'time_slots/forged'),slotData(9)));
});

test('notifications cannot target another patient or be forged outside a booking change', async () => {
  const db=client();
  await reserve(db,'a1','s1','p1',{}, {notify:true});
  await assertSucceeds(updateDoc(doc(db,'notifications/a1'),{read:true}));
  await assertFails(updateDoc(doc(db,'notifications/a1'),{message:'Fake care update'}));
  await assertFails(getDoc(doc(client('p2'),'notifications/a1')));
  await assertFails(setDoc(doc(db,'notifications/fake'),{ownerId:'p2',appointmentId:'a1',type:'confirmation',message:'Your appointment is confirmed. Open MediFlow for details.',read:false,createdAt:serverTimestamp()}));
  await assertFails(setDoc(doc(db,'notifications/stale'),{ownerId:'p1',appointmentId:'a1',type:'confirmation',message:'Your appointment is confirmed. Open MediFlow for details.',read:false,createdAt:serverTimestamp()}));
});

test('an extra slot cannot be claimed using an existing appointment', async () => {
  const db=client();
  await reserve(db,'a1','s1');
  const batch=writeBatch(db);
  batch.update(doc(db,'time_slots/s2'),{bookedBy:'a1',updatedAt:serverTimestamp()});
  batch.update(doc(db,'time_slots/s3'),{bookedBy:'a1',updatedAt:serverTimestamp()});
  await assertFails(batch.commit());
});
