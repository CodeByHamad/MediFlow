'use strict';
// Deletes only the isolated tenant/accounts created by native_hospital_smoke.
const {cloudClient,projectId}=require('./firebase_project_admin.cjs');
const base=`projects/${projectId}/databases/(default)/documents`;
async function main(){
 const [hospitalUid,doctorUid,patientUid]=process.argv.slice(2);
 if(!hospitalUid||![hospitalUid,doctorUid,patientUid].filter(Boolean).every(id=>/^[a-zA-Z0-9_-]{1,128}$/.test(id)))throw new Error('Supply the QA hospital, doctor and patient UIDs.');
 const identity=await cloudClient('https://identitytoolkit.googleapis.com'),firestore=await cloudClient('https://firestore.googleapis.com');
 const ids=[hospitalUid,doctorUid,patientUid].filter(Boolean);
 const lookup=(await identity.post(`/v1/projects/${projectId}/accounts:lookup`,{localId:ids},{skipLog:{reqBody:true,resBody:true}})).body.users||[];
 for(const uid of ids){const user=lookup.find(u=>u.localId===uid);if(!user||!/^mediflow-hospital-(admin|doctor|patient)-qa-\d+@example\.invalid$/.test(user.email))throw new Error('Refusing to touch a non-QA account.');}
 const hospital=(await firestore.get(`/v1/${base}/hospitals/${hospitalUid}`,{skipLog:{resBody:true}})).body;
 if(hospital.fields.ownerUid.stringValue!==hospitalUid||hospital.fields.name.stringValue!=='MediFlow QA Hospital')throw new Error('Unexpected hospital.');
 const records=[];
 for(const collection of ['appointments','queue_entries','queues','time_slots','doctor_schedules','doctor_requests','doctors','departments','audit_logs']){
  const response=await firestore.post(`/v1/${base}:runQuery`,{structuredQuery:{from:[{collectionId:collection}],where:{fieldFilter:{field:{fieldPath:'hospitalId'},op:'EQUAL',value:{stringValue:hospitalUid}}},limit:1000}},{skipLog:{reqBody:true,resBody:true}});
  for(const item of response.body){const d=item.document;if(!d)continue;
   if(collection==='appointments'&&(!d.name.split('/').pop().startsWith('qa_hospital_')||d.fields.patientId.stringValue!==patientUid))throw new Error('Non-QA appointment found; refusing cleanup.');
   if(collection==='doctor_requests'&&d.name.split('/').pop()!==doctorUid)throw new Error('Unexpected doctor request; refusing cleanup.');
   records.push(d);
  }
 }
 for(const a of records.filter(d=>d.name.includes('/appointments/'))){
  const aid=a.name.split('/').pop();
  const response=await firestore.post(`/v1/${base}:runQuery`,{structuredQuery:{from:[{collectionId:'notifications'}],where:{fieldFilter:{field:{fieldPath:'appointmentId'},op:'EQUAL',value:{stringValue:aid}}},limit:100}},{skipLog:{reqBody:true,resBody:true}});
  for(const item of response.body)if(item.document){if(item.document.fields.ownerId.stringValue!==patientUid)throw new Error('Unexpected notification owner.');records.push(item.document);}
 }
 for(const uid of ids){const p=(await firestore.get(`/v1/${base}/users/${uid}`,{skipLog:{resBody:true}})).body;records.push(p);}
 records.push(hospital);
 const unique=[...new Map(records.map(d=>[d.name,d])).values()];
 for(let i=0;i<unique.length;i+=350)await firestore.post(`/v1/${base}:commit`,{writes:unique.slice(i,i+350).map(d=>({delete:d.name,currentDocument:{updateTime:d.updateTime}}))},{skipLog:{reqBody:true,resBody:true}});
 for(const uid of ids)await identity.post(`/v1/projects/${projectId}/accounts:delete`,{localId:uid},{skipLog:{reqBody:true,resBody:true}});
 console.log(`Removed ${unique.length} QA records and ${ids.length} QA accounts from the isolated test hospital. Other hospitals and accounts are unchanged.`);
}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
