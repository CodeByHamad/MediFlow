'use strict';
const {db,Timestamp,stamp,actor}=require('./common');
async function createReminders(hospitalId){
  const now=new Date(),end=new Date(now.getTime()+60*60000);
  let query=db.collection('appointments').where('status','==','confirmed').where('startsAt','>',Timestamp.fromDate(now)).where('startsAt','<=',Timestamp.fromDate(end));
  if(hospitalId)query=query.where('hospitalId','==',hospitalId);
  const upcoming=await query.limit(400).get();let created=0;
  for(const a of upcoming.docs){const didCreate=await db.runTransaction(async tx=>{const ref=db.doc(`notifications/reminder_${a.id}`);const old=await tx.get(ref);if(old.exists)return false;tx.set(ref,{ownerId:a.data().patientId,appointmentId:a.id,type:'reminder',message:'Your appointment is coming up. Open MediFlow for details.',read:false,createdAt:stamp()});return true;});if(didCreate)created++;}
  return {created};
}
async function sendHospitalReminders(request){const who=await actor(request,['admin']);return createReminders(who.hospitalId);}
module.exports={createReminders,sendHospitalReminders};
