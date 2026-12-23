'use strict';
const {test,before,after}=require('node:test');
const {readFileSync}=require('node:fs');
const {initializeTestEnvironment,assertSucceeds,assertFails}=require('@firebase/rules-unit-testing');
const {doc,setDoc,getDoc,updateDoc,getDocs,collection,query,where}=require('firebase/firestore');
const {ref,uploadBytes}=require('firebase/storage');
let env;
before(async()=>{
  env=await initializeTestEnvironment({projectId:'demo-mediflow-rules',firestore:{host:'127.0.0.1',port:8080,rules:readFileSync('../firestore.rules','utf8')},storage:{host:'127.0.0.1',port:9199,rules:readFileSync('../storage.rules','utf8')}});
  await env.withSecurityRulesDisabled(async context=>{
    const db=context.firestore();for(const [id,role,hospitalId]of[['p1','patient',null],['p2','patient',null],['d1','doctor','h1'],['admin1','admin','h1'],['admin2','admin','h2']])await setDoc(doc(db,'users',id),{name:'Test User',role,active:true,hospitalId,phone:'',notifications:true,darkMode:false});
    for(const [id,patientId,doctorId,hospitalId]of[['a1','p1','d1','h1'],['a2','p2','d2','h2']]){await setDoc(doc(db,'appointments',id),{patientId,doctorId,hospitalId,status:'confirmed'});await setDoc(doc(db,'queue_entries',id),{patientId,doctorId,hospitalId});}
    await setDoc(doc(db,'doctors','private'),{hospitalId:'h2',isPublished:false});await setDoc(doc(db,'doctors','public'),{hospitalId:'h2',isPublished:true});
  });
});
after(async()=>{await env?.cleanup();});
const client=(uid,role='patient',hospitalId,doctorId)=>env.authenticatedContext(uid,{email_verified:true,role,...(hospitalId?{hospitalId}:{}),...(doctorId?{doctorId}:{})});
test('patient privacy and immutable server-owned booking lifecycle',async()=>{const db=client('p1').firestore();await assertSucceeds(getDoc(doc(db,'appointments','a1')));await assertFails(getDoc(doc(db,'appointments','a2')));await assertFails(updateDoc(doc(db,'appointments','a1'),{status:'completed'}));await assertFails(getDocs(collection(db,'appointments')));await assertSucceeds(getDocs(query(collection(db,'appointments'),where('patientId','==','p1'))));await assertFails(getDoc(doc(db,'queue_entries','a2')));});
test('role assignment and hospital ownership are immutable',async()=>{const db=client('p1').firestore();await assertFails(updateDoc(doc(db,'users','p1'),{role:'admin',hospitalId:'h1'}));await assertSucceeds(updateDoc(doc(db,'users','p1'),{name:'Updated Name'}));await assertFails(getDocs(collection(db,'users')));});
test('doctors see only their authorized visits; admins stay in their hospital',async()=>{const doctor=client('d1','doctor','h1','d1').firestore();await assertSucceeds(getDoc(doc(doctor,'appointments','a1')));await assertFails(getDoc(doc(doctor,'appointments','a2')));const admin=client('admin1','admin','h1').firestore();await assertSucceeds(getDoc(doc(admin,'appointments','a1')));await assertFails(getDoc(doc(admin,'appointments','a2')));await assertFails(setDoc(doc(admin,'appointments','forged'),{hospitalId:'h1'}));});
test('public catalog contains only published profiles',async()=>{const db=env.unauthenticatedContext().firestore();await assertSucceeds(getDoc(doc(db,'doctors','public')));await assertFails(getDoc(doc(db,'doctors','private')));});
test('doctor list queries must explicitly constrain hospital and doctor',async()=>{const db=client('d1','doctor','h1','d1').firestore();await assertFails(getDocs(query(collection(db,'appointments'),where('doctorId','==','d1'))));await assertSucceeds(getDocs(query(collection(db,'appointments'),where('doctorId','==','d1'),where('hospitalId','==','h1'))));});
test('avatar uploads enforce ownership, content type and size',async()=>{const storage=client('p1').storage('gs://demo-mediflow-rules.appspot.com');await assertSucceeds(uploadBytes(ref(storage,'avatars/p1/profile.jpg'),new Uint8Array([255,216,255]),{contentType:'image/jpeg'}));await assertFails(uploadBytes(ref(storage,'avatars/p2/profile.jpg'),new Uint8Array([1]),{contentType:'image/jpeg'}));await assertFails(uploadBytes(ref(storage,'avatars/p1/profile.jpg'),new Uint8Array([1]),{contentType:'application/pdf'}));await assertFails(uploadBytes(ref(storage,'avatars/p1/profile.jpg'),new Uint8Array(5*1024*1024),{contentType:'image/jpeg'}));});
