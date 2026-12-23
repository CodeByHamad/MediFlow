'use strict';
const { db, actor, scope, id, text, fail, audit, notify, stamp } = require('./common');

async function bookAppointment(request) {
  const who = await actor(request, ['patient']);
  const data = request.data || {};
  return reserve(who,data);
}

async function reserve(who,data,operator=who) {
  const appointmentId = id(data.requestId, 'Request ID');
  const slotId = id(data.slotId, 'Slot ID');
  const reason = text(data.reason, 'Visit reason', 5, 300);
  const result = await db.runTransaction(async tx => {
    const appointmentRef = db.doc(`appointments/${appointmentId}`);
    const existing = await tx.get(appointmentRef);
    if (existing.exists) {
      const a = existing.data();
      if (a.patientId !== who.uid || a.slotId !== slotId || a.reason !== reason) fail('already-exists', 'This request ID has already been used.');
      return { appointmentId, status: a.status };
    }
    const slotRef = db.doc(`time_slots/${slotId}`);
    const slot = await tx.get(slotRef);
    if (!slot.exists || slot.data().bookedBy || slot.data().blocked) fail('already-exists', 'This appointment time is no longer available.');
    const s = slot.data();
    if(operator.role==='admin') scope(operator,s.hospitalId);
    if (s.startsAt.toMillis() <= Date.now()) fail('failed-precondition', 'Choose a future appointment time.');
    const [doctor, hospital] = await Promise.all([tx.get(db.doc(`doctors/${s.doctorId}`)), tx.get(db.doc(`hospitals/${s.hospitalId}`))]);
    if (!doctor.exists || doctor.data().active !== true || !hospital.exists || hospital.data().active !== true) fail('failed-precondition', 'This doctor or hospital is currently unavailable.');
    const d = doctor.data();
    if (d.hospitalId !== s.hospitalId || d.departmentId !== s.departmentId) fail('failed-precondition', 'This schedule is no longer valid.');
    tx.set(appointmentRef, { patientId: who.uid, patientName: who.name, doctorId: s.doctorId, doctorName: d.name, hospitalId: s.hospitalId, departmentId: s.departmentId, slotId, sessionId: s.sessionId, appointmentDate: s.date, startsAt: s.startsAt, endsAt: s.endsAt, consultationFee: d.fee, currency: d.currency || 'PKR', reason, status: 'confirmed', createdAt: stamp(), updatedAt: stamp() });
    tx.update(slotRef, { bookedBy: appointmentId, updatedAt: stamp() });
    notify(tx, who.uid, 'confirmation', appointmentId, 'Your appointment is confirmed. Open MediFlow for details.');
    audit(tx, operator, 'appointment.booked', appointmentId, s.hospitalId);
    return { appointmentId, status: 'confirmed' };
  });
  return result;
}

async function changeAppointment(request) {
  const who = await actor(request, ['patient', 'admin']);
  const { appointmentId: rawId, action, newSlotId: rawSlot } = request.data || {};
  const appointmentId = id(rawId);
  if (!['cancel', 'reschedule'].includes(action)) fail('invalid-argument', 'Unknown appointment action.');
  const newSlotId = action === 'reschedule' ? id(rawSlot, 'New slot ID') : null;
  return db.runTransaction(async tx => {
    const ref = db.doc(`appointments/${appointmentId}`);
    const snap = await tx.get(ref);
    if (!snap.exists) fail('not-found', 'Appointment not found.');
    const a = snap.data();
    scope(who, a.hospitalId);
    if (who.role === 'patient' && a.patientId !== who.uid) fail('permission-denied', 'This is not your appointment.');
    if (a.status !== 'confirmed') fail('failed-precondition', 'Only confirmed appointments can be cancelled or rescheduled.');
    if (who.role === 'patient' && a.startsAt.toMillis() <= Date.now()) fail('failed-precondition', 'Contact the hospital to change a past appointment.');
    const oldSlot = await tx.get(db.doc(`time_slots/${a.slotId}`));
    if (!oldSlot.exists || oldSlot.data().bookedBy !== appointmentId) fail('failed-precondition', 'Appointment slot is inconsistent. Contact the hospital.');
    if (action === 'reschedule') {
      if (newSlotId === a.slotId) fail('invalid-argument', 'Choose a different time.');
      const nextRef = db.doc(`time_slots/${newSlotId}`);
      const next = await tx.get(nextRef);
      if (!next.exists || next.data().bookedBy || next.data().blocked) fail('already-exists', 'The new time is unavailable.');
      const n = next.data();
      if (n.doctorId !== a.doctorId || n.hospitalId !== a.hospitalId || n.startsAt.toMillis() <= Date.now()) fail('invalid-argument', 'Choose a future slot with the same doctor.');
      const doctor = await tx.get(db.doc(`doctors/${a.doctorId}`));
      if (!doctor.exists || doctor.data().active !== true) fail('failed-precondition', 'This doctor is unavailable.');
      tx.update(nextRef, { bookedBy: appointmentId, updatedAt: stamp() });
      tx.update(ref, { slotId: newSlotId, sessionId: n.sessionId, appointmentDate: n.date, startsAt: n.startsAt, endsAt: n.endsAt, updatedAt: stamp() });
    } else {
      tx.update(ref, { status: 'cancelled', updatedAt: stamp() });
    }
    tx.update(oldSlot.ref, { bookedBy: null, updatedAt: stamp() });
    notify(tx, a.patientId, action, appointmentId, action === 'cancel' ? 'Your appointment was cancelled. Open MediFlow for details.' : 'Your appointment was rescheduled. Open MediFlow for details.');
    audit(tx, who, `appointment.${action}`, appointmentId, a.hospitalId);
    return { appointmentId };
  });
}
async function createWalkIn(request){
  const who=await actor(request,['admin']);
  const {getAuth}=require('firebase-admin/auth');
  const email=text(request.data?.patientEmail,'Patient email',5,120);
  let user;try{user=await getAuth().getUserByEmail(email);}catch(_){fail('not-found','No registered patient matches that email. Ask the patient to register first.');}
  const profile=await db.doc(`users/${user.uid}`).get();
  if(!user.emailVerified||profile.data()?.role!=='patient'||profile.data()?.active!==true) fail('failed-precondition','This patient must verify and complete their account first.');
  return reserve({uid:user.uid,role:'patient',name:profile.data().name},request.data,who);
}
async function markAppointmentNoShow(request){
  const who=await actor(request,['doctor','admin']);const appointmentId=id(request.data?.appointmentId);
  return db.runTransaction(async tx=>{const ref=db.doc(`appointments/${appointmentId}`);const snapshot=await tx.get(ref);if(!snapshot.exists)fail('not-found','Appointment not found.');const a=snapshot.data();scope(who,a.hospitalId);if(who.role==='doctor'&&a.doctorId!==who.doctorId)fail('permission-denied','This visit is assigned to another doctor.');if(a.status!=='confirmed'||a.startsAt.toMillis()>Date.now())fail('failed-precondition','Only an unvisited appointment whose start time has passed can be marked no-show.');tx.update(ref,{status:'no_show',updatedAt:stamp()});audit(tx,who,'appointment.no_show',appointmentId,a.hospitalId);return {success:true};});
}
module.exports = { bookAppointment, changeAppointment, createWalkIn, markAppointmentNoShow };
