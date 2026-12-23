'use strict';
const {test,before,beforeEach,after}=require('node:test');
const assert=require('node:assert/strict');
const {readFileSync}=require('node:fs');
const {initializeTestEnvironment,assertSucceeds,assertFails}=require('@firebase/rules-unit-testing');
const {doc,setDoc,getDoc,getDocs,collection,where,query,updateDoc,writeBatch,serverTimestamp,Timestamp,deleteDoc}=require('firebase/firestore');
let env;
const client=uid=>env.authenticatedContext(uid,{email:`${uid}@mediflow.test`,email_verified:false}).firestore();
const profile=(uid,role='patient',extra={})=>({name:`Test ${uid}`,email:`${uid}@mediflow.test`,role,active:true,phone:'',notifications:true,darkMode:false,createdAt:serverTimestamp(),updatedAt:serverTimestamp(),...extra});
const clinic=uid=>({name:'Independent Hospital',area:'Karachi',description:'A hospital workspace for functional testing.',ownerUid:uid,active:true,isPublished:true,specialties:[],facilities:[],phone:'',hours:'9 AM–5 PM',createdAt:serverTimestamp(),updatedAt:serverTimestamp()});
const physician=(hospitalId='h1',extra={})=>({uid:'',name:'Test Specialist',hospitalId,departmentId:`${hospitalId}_general`,specialty:'General',fee:2000,currency:'PKR',experience:10,bio:'A fictional specialist profile for testing.',qualifications:'MBBS',active:true,isPublished:true,consultationMinutes:30,updatedAt:serverTimestamp(),...extra});
const slot=(hospitalId='h1',doctorId='d1',extra={})=>({hospitalId,doctorId,departmentId:`${hospitalId}_general`,date:'2030-01-01',sessionId:`${doctorId}_2030-01-01`,minute:540,startsAt:Timestamp.fromMillis(Date.now()+2*86400000),endsAt:Timestamp.fromMillis(Date.now()+2*86400000+1800000),bookedBy:null,blocked:false,updatedAt:serverTimestamp(),...extra});
before(async()=>{const [host,port]=(process.env.FIRESTORE_EMULATOR_HOST||'127.0.0.1:8080').split(':');env=await initializeTestEnvironment({projectId:'demo-mediflow-hospital-rules',firestore:{host,port:Number(port),rules:readFileSync('../firestore.spark.rules','utf8')}});});
beforeEach(async()=>{
 await env.clearFirestore();
 await env.withSecurityRulesDisabled(async context=>{
  const db=context.firestore();
  for(const [id,uid]of[['h1','admin1'],['h2','admin2']]){
   await setDoc(doc(db,`hospitals/${id}`),clinic(uid));
   await setDoc(doc(db,`users/${uid}`),profile(uid,'admin',{hospitalId:id}));
   await setDoc(doc(db,`departments/${id}_general`),{hospitalId:id,name:'General',active:true,isPublished:true,updatedAt:serverTimestamp()});
  }
  await setDoc(doc(db,'users/p1'),profile('p1'));await setDoc(doc(db,'users/p2'),profile('p2'));
  await setDoc(doc(db,'doctors/d1'),physician());await setDoc(doc(db,'doctors/d2'),physician('h2'));
  await setDoc(doc(db,'time_slots/s1'),slot());await setDoc(doc(db,'time_slots/s2'),slot());
  const start=Timestamp.fromMillis(Date.now()+10*60000),end=Timestamp.fromMillis(Date.now()+40*60000);
  await setDoc(doc(db,'time_slots/held'),slot('h1','d1',{startsAt:start,endsAt:end,bookedBy:'a1'}));
  await setDoc(doc(db,'appointments/a1'),{patientId:'p1',patientName:'Test p1',doctorId:'d1',doctorName:'Test Specialist',hospitalId:'h1',departmentId:'h1_general',slotId:'held',sessionId:'d1_2030-01-01',appointmentDate:'2030-01-01',startsAt:start,endsAt:end,consultationFee:2000,currency:'PKR',reason:'Routine consultation',status:'confirmed',createdAt:Timestamp.now(),updatedAt:Timestamp.now()});
 });
});
after(async()=>{await env?.cleanup();});

test('missed visits require the scheduled end time and hospital scope',async()=>{
 const patch={status:'no_show',updatedAt:serverTimestamp()};
 await assertFails(updateDoc(doc(client('admin1'),'appointments/a1'),patch));
 await env.withSecurityRulesDisabled(async context=>{
   await updateDoc(doc(context.firestore(),'appointments/a1'),{
     startsAt:Timestamp.fromMillis(Date.now()-7200000),endsAt:Timestamp.fromMillis(Date.now()-3600000),
   });
 });
 await assertFails(updateDoc(doc(client('admin2'),'appointments/a1'),patch));
 await assertFails(updateDoc(doc(client('p1'),'appointments/a1'),patch));
 await assertSucceeds(updateDoc(doc(client('admin1'),'appointments/a1'),patch));
});

test('only the assigned doctor can recommend a bounded follow-up after completion',async()=>{
 await env.withSecurityRulesDisabled(async context=>{
   const db=context.firestore();
   await setDoc(doc(db,'users/doctor1'),profile('doctor1','doctor',{hospitalId:'h1',doctorId:'d1'}));
   await updateDoc(doc(db,'doctors/d1'),{uid:'doctor1'});
 });
 const reference=uid=>doc(client(uid),'appointments/a1');
 const patch=days=>({followUpDays:days,followUpAt:Timestamp.fromMillis(Date.now()+days*86400000),updatedAt:serverTimestamp()});
 await assertFails(updateDoc(reference('doctor1'),patch(14)));
 await env.withSecurityRulesDisabled(async context=>{
   await updateDoc(doc(context.firestore(),'appointments/a1'),{status:'completed'});
 });
 await assertFails(updateDoc(reference('admin1'),patch(14)));
 await assertFails(updateDoc(reference('p1'),patch(14)));
 await assertFails(updateDoc(reference('doctor1'),patch(0)));
 await assertFails(updateDoc(reference('doctor1'),patch(366)));
 await assertFails(updateDoc(reference('doctor1'),{...patch(14),consultationFee:0}));
 await assertSucceeds(updateDoc(reference('doctor1'),patch(14)));
});
async function registerHospital(uid,{hospitalId=uid,ownerUid=uid}={}) {
 const db=client(uid),batch=writeBatch(db);
 batch.set(doc(db,`hospitals/${hospitalId}`),{...clinic(ownerUid),ownerUid});
 batch.set(doc(db,`users/${uid}`),profile(uid,'admin',{hospitalId}));
 return batch.commit();
}
async function requestDoctor(uid,hospitalId='h1',active=false) {
 const db=client(uid),batch=writeBatch(db);
 batch.set(doc(db,`users/${uid}`),profile(uid,'doctor',{active,hospitalId,doctorId:uid}));
 batch.set(doc(db,`doctor_requests/${uid}`),{name:`Test ${uid}`,email:`${uid}@mediflow.test`,hospitalId,status:'pending',createdAt:serverTimestamp(),updatedAt:serverTimestamp()});
 return batch.commit();
}
async function approve(db,uid,hospitalId='h1') {
 const batch=writeBatch(db);
 batch.set(doc(db,`doctors/${uid}`),physician(hospitalId,{uid}));
 batch.update(doc(db,`users/${uid}`),{active:true,updatedAt:serverTimestamp()});
 batch.update(doc(db,`doctor_requests/${uid}`),{status:'approved',updatedAt:serverTimestamp()});
 return batch.commit();
}
async function checkIn(db) {
 const batch=writeBatch(db),now=serverTimestamp();
 batch.set(doc(db,'queues/d1_2030-01-01'),{hospitalId:'h1',doctorId:'d1',date:'2030-01-01',lastToken:1,currentToken:0,currentAppointmentId:null,consultationMinutes:30,waitingIds:['a1'],updatedAt:now});
 batch.set(doc(db,'queue_entries/a1'),{appointmentId:'a1',hospitalId:'h1',doctorId:'d1',patientId:'p1',sessionId:'d1_2030-01-01',token:1,status:'waiting',createdAt:now,updatedAt:now});
 batch.update(doc(db,'appointments/a1'),{status:'waiting',queueToken:1,checkedInAt:now,updatedAt:now});
 batch.set(doc(db,'notifications/checkin'),{ownerId:'p1',appointmentId:'a1',type:'check_in',message:'You are checked in. Your queue is ready in MediFlow.',read:false,createdAt:now});
 batch.set(doc(db,'audit_logs/checkin'),{actorId:'admin1',hospitalId:'h1',action:'appointment.checked_in',targetId:'a1',createdAt:now});
 return batch.commit();
}
test('hospital signup atomically creates only its own workspace and administrator',async()=>{
 await assertSucceeds(registerHospital('newHospital'));
 assert.equal((await getDoc(doc(client('newHospital'),'users/newHospital'))).data().role,'admin');
 await assertFails(registerHospital('attacker',{hospitalId:'h1'}));
 await assertFails(registerHospital('wrongOwner',{ownerUid:'admin1'}));
 await assertFails(setDoc(doc(client('orphan'),'users/orphan'),profile('orphan','admin',{hospitalId:'orphan'})));
});
test('existing patients cannot promote themselves or take over another hospital',async()=>{
 await assertFails(updateDoc(doc(client('p1'),'users/p1'),{role:'admin',hospitalId:'h1',updatedAt:serverTimestamp()}));
 await assertFails(registerHospital('p1'));
 await assertFails(updateDoc(doc(client('admin2'),'hospitals/h1'),{name:'Taken Over',updatedAt:serverTimestamp()}));
 await assertFails(updateDoc(doc(client('admin1'),'hospitals/h1'),{ownerUid:'admin2',updatedAt:serverTimestamp()}));
});
test('hospital settings and departments stay inside the administrator scope',async()=>{
 const db=client('admin1');
 await assertSucceeds(updateDoc(doc(db,'hospitals/h1'),{name:'Updated Hospital',updatedAt:serverTimestamp()}));
 await assertSucceeds(setDoc(doc(db,'departments/new'),{hospitalId:'h1',name:'Cardiology',active:true,isPublished:true,updatedAt:serverTimestamp()}));
 await assertFails(setDoc(doc(db,'departments/cross'),{hospitalId:'h2',name:'Cardiology',active:true,isPublished:true,updatedAt:serverTimestamp()}));
 await assertFails(updateDoc(doc(db,'departments/h2_general'),{name:'Changed',updatedAt:serverTimestamp()}));
});
test('doctor registration requires hospital approval and cannot self-activate',async()=>{
 await assertSucceeds(requestDoctor('joining'));
 await assertFails(requestDoctor('selfActive','h1',true));
 await assertFails(updateDoc(doc(client('joining'),'users/joining'),{active:true,updatedAt:serverTimestamp()}));
 await assertFails(updateDoc(doc(client('joining'),'doctor_requests/joining'),{status:'approved',updatedAt:serverTimestamp()}));
 await assertFails(getDocs(query(collection(client('admin2'),'doctor_requests'),where('hospitalId','==','h1'))));
});
test('only the receiving hospital can atomically approve a doctor',async()=>{
 await requestDoctor('joining');
 await assertFails(approve(client('admin2'),'joining'));
 await assertSucceeds(approve(client('admin1'),'joining'));
 assert.equal((await getDoc(doc(client('joining'),'users/joining'))).data().active,true);
 await assertFails(updateDoc(doc(client('admin1'),'users/p1'),{active:true,updatedAt:serverTimestamp()}));
});
test('doctor profile validation protects hospital assignment and fees',async()=>{
 const db=client('admin1');
 await assertSucceeds(setDoc(doc(db,'doctors/new'),physician()));
 await assertFails(setDoc(doc(db,'doctors/negative'),physician('h1',{fee:-1})));
 await assertFails(setDoc(doc(db,'doctors/cross'),physician('h2')));
 await assertFails(updateDoc(doc(db,'doctors/d1'),{hospitalId:'h2',updatedAt:serverTimestamp()}));
 await assertFails(updateDoc(doc(db,'doctors/d1'),{uid:'p1',updatedAt:serverTimestamp()}));
});
test('availability edits cannot overwrite or delete a held slot',async()=>{
 const db=client('admin1');
 await assertSucceeds(setDoc(doc(db,'time_slots/new'),slot()));
 await assertFails(setDoc(doc(db,'time_slots/other'),slot('h2','d2')));
 await assertFails(updateDoc(doc(db,'time_slots/held'),{blocked:true,updatedAt:serverTimestamp()}));
 await assertFails(deleteDoc(doc(db,'time_slots/held')));
 await assertSucceeds(deleteDoc(doc(db,'time_slots/s2')));
});
test('a full schedule batch can publish availability without exceeding rule limits',async()=>{
 const db=client('admin1'),batch=writeBatch(db);
 for(let i=0;i<180;i++) batch.set(doc(db,`time_slots/generated_${i}`),slot());
 await assertSucceeds(batch.commit());
});
test('hospital appointment queries must be scoped; unrelated patients and hospitals are denied',async()=>{
 await assertSucceeds(getDocs(query(collection(client('admin1'),'appointments'),where('hospitalId','==','h1'))));
 await assertFails(getDocs(collection(client('admin1'),'appointments')));
 await assertFails(getDoc(doc(client('admin2'),'appointments/a1')));
 await assertFails(getDoc(doc(client('p2'),'appointments/a1')));
});
test('hospital cancellation releases the slot in the same atomic write',async()=>{
 const db=client('admin1');
 await assertFails(updateDoc(doc(db,'appointments/a1'),{status:'cancelled',cancelledAt:serverTimestamp(),updatedAt:serverTimestamp()}));
 const batch=writeBatch(db);batch.update(doc(db,'appointments/a1'),{status:'cancelled',cancelledAt:serverTimestamp(),updatedAt:serverTimestamp()});batch.update(doc(db,'time_slots/held'),{bookedBy:null,updatedAt:serverTimestamp()});
 await assertSucceeds(batch.commit());
});
test('check-in writes the appointment, queue and private entry atomically',async()=>{
 await assertSucceeds(getDoc(doc(client('admin1'),'queues/missing')));
 await assertFails(checkIn(client('admin2')));
 await assertSucceeds(checkIn(client('admin1')));
 assert.equal((await getDoc(doc(client('p1'),'queue_entries/a1'))).data().token,1);
 await assertFails(getDoc(doc(client('p2'),'queue_entries/a1')));
 await assertFails(checkIn(client('admin1')));
 const current=(await getDoc(doc(client('admin1'),'queues/d1_2030-01-01'))).data();
 await assertFails(setDoc(doc(client('admin2'),'queues/d1_2030-01-01'),{...current,hospitalId:'h2',doctorId:'d2',updatedAt:serverTimestamp()}));
});
test('queue lifecycle requires valid transitions and synchronized private entries',async()=>{
 const db=client('admin1');await checkIn(db);
 await assertFails(updateDoc(doc(db,'appointments/a1'),{status:'completed',completedAt:serverTimestamp(),updatedAt:serverTimestamp()}));
 let batch=writeBatch(db);batch.update(doc(db,'appointments/a1'),{status:'checked_in',updatedAt:serverTimestamp()});batch.update(doc(db,'queue_entries/a1'),{status:'called',updatedAt:serverTimestamp()});batch.update(doc(db,'queues/d1_2030-01-01'),{currentAppointmentId:'a1',currentToken:1,waitingIds:[],updatedAt:serverTimestamp()});await assertSucceeds(batch.commit());
 batch=writeBatch(db);batch.update(doc(db,'appointments/a1'),{status:'in_consultation',startedAt:serverTimestamp(),updatedAt:serverTimestamp()});batch.update(doc(db,'queue_entries/a1'),{status:'in_consultation',updatedAt:serverTimestamp()});await assertSucceeds(batch.commit());
 batch=writeBatch(db);batch.update(doc(db,'appointments/a1'),{status:'completed',completedAt:serverTimestamp(),updatedAt:serverTimestamp()});batch.update(doc(db,'queue_entries/a1'),{status:'completed',updatedAt:serverTimestamp()});batch.update(doc(db,'queues/d1_2030-01-01'),{currentAppointmentId:null,updatedAt:serverTimestamp()});await assertSucceeds(batch.commit());
});
test('care notifications and audit records cannot cross hospital boundaries',async()=>{
 const notification={ownerId:'p1',appointmentId:'a1',type:'hospital_reminder',message:'Please review your upcoming appointment.',read:false,createdAt:serverTimestamp()};
 await assertSucceeds(setDoc(doc(client('admin1'),'notifications/n1'),notification));
 await assertFails(setDoc(doc(client('admin2'),'notifications/n2'),notification));
 await assertFails(setDoc(doc(client('admin1'),'notifications/n3'),{...notification,ownerId:'p2'}));
 await assertSucceeds(setDoc(doc(client('admin1'),'audit_logs/e1'),{actorId:'admin1',hospitalId:'h1',action:'hospital.updated',targetId:'h1',createdAt:serverTimestamp()}));
 await assertFails(setDoc(doc(client('admin1'),'audit_logs/e2'),{actorId:'admin2',hospitalId:'h2',action:'hospital.updated',targetId:'h2',createdAt:serverTimestamp()}));
});
