'use strict';
const { onCall } = require('firebase-functions/v2/https');
const { onDocumentCreated, onDocumentWritten } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { getMessaging } = require('firebase-admin/messaging');
const { db, stamp } = require('./common');
const appointments = require('./appointments');
const queues = require('./queues');
const management = require('./management');
const {createReminders,sendHospitalReminders}=require('./reminders');
const images=require('./hospital_images');
for (const [name, handler] of Object.entries({ ...appointments, ...queues, ...management,...images,sendHospitalReminders })) {
  if (name !== 'scheduleSlots') exports[name] = onCall({ region: 'us-central1', maxInstances: 10, timeoutSeconds: 60 }, handler);
}

exports.deliverNotification = onDocumentCreated('notifications/{id}', async event => {
  if (process.env.FUNCTIONS_EMULATOR === 'true') return;
  const notification = event.data?.data();
  if (!notification) return;
  const profile = await db.doc(`users/${notification.ownerId}`).get();
  if (profile.data()?.notifications !== true) return;
  const devices = await db.collection(`users/${notification.ownerId}/devices`).limit(100).get();
  if (devices.empty) return;
  const result = await getMessaging().sendEachForMulticast({ tokens: devices.docs.map(d => d.data().token), notification: { title: 'MediFlow', body: 'You have a new care update. Open MediFlow to view it.' }, data: { appointmentId: notification.appointmentId || '' } });
  await Promise.all(result.responses.map((r,i) => !r.success && ['messaging/invalid-registration-token', 'messaging/registration-token-not-registered'].includes(r.error?.code) ? devices.docs[i].ref.delete() : Promise.resolve()));
});

exports.updateQueuePositions = onDocumentWritten('queues/{sessionId}', async event => {
  if(!event.data?.after.exists) return;
  await db.runTransaction(async tx=>{
    const queue=await tx.get(event.data.after.ref);
    if(!queue.exists) return;
    const waiting=await tx.get(db.collection('queue_entries').where('sessionId','==',event.params.sessionId).where('status','==','waiting').orderBy('token'));
    waiting.docs.forEach((entry,index)=>tx.update(entry.ref,{patientsAhead:index+(queue.data().currentAppointmentId?1:0),positionUpdatedAt:stamp()}));
  });
});

exports.recommendFollowUp = onCall(async request=>{
  const {actor,id,fail,audit,notify}=require('./common');const who=await actor(request,['doctor']);
  const appointmentId=id(request.data?.appointmentId);const days=request.data?.days;
  if(!Number.isInteger(days)||days<1||days>180) fail('invalid-argument','Choose between 1 and 180 days.');
  await db.runTransaction(async tx=>{const ref=db.doc(`appointments/${appointmentId}`);const snap=await tx.get(ref);if(!snap.exists||snap.data().doctorId!==who.doctorId||snap.data().hospitalId!==who.hospitalId) fail('permission-denied','This visit is not assigned to you.');if(snap.data().status!=='completed') fail('failed-precondition','Complete the consultation first.');tx.update(ref,{followUpDays:days,updatedAt:stamp()});notify(tx,snap.data().patientId,'follow_up',appointmentId,`A follow-up was recommended in ${days} days. Open MediFlow to book a time.`);audit(tx,who,'appointment.follow_up',appointmentId,who.hospitalId);});return {success:true};
});

exports.appointmentReminders = onSchedule({ schedule: 'every 15 minutes', timeZone: 'Asia/Karachi' }, async () => {
  await createReminders();
});
