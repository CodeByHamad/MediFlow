'use strict';
// Restricted to accounts created by native_cloud_patient_smoke.dart.
// Never reads email action codes, passwords or tokens, or modifies normal users.
const {cloudClient, projectId} = require('./firebase_project_admin.cjs');
const base=`projects/${projectId}/databases/(default)/documents`;
async function main() {
  const [action,uid]=process.argv.slice(2);
  if(!['verify','cleanup'].includes(action)||!uid||!/^[a-zA-Z0-9_-]{1,128}$/.test(uid)) throw new Error('Usage: node tools/firebase_cloud_fixture.cjs verify|cleanup <QA UID>');
  const identity=await cloudClient('https://identitytoolkit.googleapis.com');
  const firestore=await cloudClient('https://firestore.googleapis.com');
  const result=await identity.post(`/v1/projects/${projectId}/accounts:lookup`,{localId:[uid]},{skipLog:{reqBody:true,resBody:true}});
  const user=result.body.users?.[0];
  if(!user||user.localId!==uid||!/^mediflow-native-qa-\d+@example\.invalid$/.test(user.email)||user.displayName!=='MediFlow Native Cloud QA') throw new Error('This is not a disposable native QA account. Refusing.');
  const profile=(await firestore.get(`/v1/${base}/users/${uid}`,{skipLog:{resBody:true}})).body;
  if(profile.fields.name.stringValue!=='MediFlow Native Cloud QA'||profile.fields.role.stringValue!=='patient') throw new Error('Unexpected QA profile. Refusing.');
  if(action==='verify') {
    await identity.post(`/v1/projects/${projectId}/accounts:update`,{localId:uid,emailVerified:true},{skipLog:{reqBody:true,resBody:true}});
    console.log('Verified only the disposable native QA fixture. Normal account verification is unchanged.');
    return;
  }
  const writes=[];
  for(const [collection,field] of [['appointments','patientId'],['notifications','ownerId']]) {
    const queried=await firestore.post(`/v1/${base}:runQuery`,{structuredQuery:{from:[{collectionId:collection}],where:{fieldFilter:{field:{fieldPath:field},op:'EQUAL',value:{stringValue:uid}}},limit:100}},{skipLog:{reqBody:true,resBody:true}});
    for(const entry of queried.body) {
      const record=entry.document;
      if(!record) continue;
      if(collection==='appointments') {
        if(!record.name.split('/').pop().startsWith('qa_cloud_')) throw new Error('Unexpected QA appointment. Refusing cleanup.');
        const slotId=record.fields.slotId.stringValue;
        const slot=(await firestore.get(`/v1/${base}/time_slots/${slotId}`,{skipLog:{resBody:true}})).body;
        if(slot.fields.bookedBy.stringValue===record.name.split('/').pop()) {
          writes.push({update:{name:slot.name,fields:{bookedBy:{nullValue:null}}},updateMask:{fieldPaths:['bookedBy']},currentDocument:{updateTime:slot.updateTime}});
        }
      }
      writes.push({delete:record.name,currentDocument:{updateTime:record.updateTime}});
    }
  }
  writes.push({delete:profile.name,currentDocument:{updateTime:profile.updateTime}});
  await firestore.post(`/v1/${base}:commit`,{writes},{skipLog:{reqBody:true,resBody:true}});
  await identity.post(`/v1/projects/${projectId}/accounts:delete`,{localId:uid},{skipLog:{reqBody:true,resBody:true}});
  console.log('Removed only the disposable QA account, its profile, appointments and notifications; released any QA-owned slot.');
}
main().catch(error=>{console.error(error.message);process.exitCode=1;});
