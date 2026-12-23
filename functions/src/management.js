'use strict';
const { getAuth } = require('firebase-admin/auth');
const { db, actor, scope, id, text, fail, audit, stamp, Timestamp, pkDate, sessionId } = require('./common');

async function completePatientProfile(request) {
  if (!request.auth) fail('unauthenticated', 'Sign in first.');
  if (request.auth.token.role && request.auth.token.role !== 'patient') fail('permission-denied', 'Staff profiles are managed by the hospital.');
  const name = text(request.data?.name, 'Full name', 2, 60);
  await db.runTransaction(async tx => {
    const ref = db.doc(`users/${request.auth.uid}`);
    const existing = await tx.get(ref);
    if (existing.exists && existing.data().role !== 'patient') fail('permission-denied', 'Cannot change account role.');
    if(existing.exists) return; // Registration retries must not reactivate or reset an account.
    tx.set(ref, { name, role: 'patient', active: true, phone: '', notifications: true, darkMode: false, ...(existing.exists ? {} : { createdAt: stamp() }), updatedAt: stamp() }, { merge: true });
  });
  return { success: true };
}

function scheduleSlots(doctorId, hospitalId, departmentId, schedule, now = Date.now()) {
  const { days, startMinute, endMinute, duration, breakStart, breakEnd, leaveDates = [] } = schedule;
  if (!Array.isArray(days) || days.length < 1 || days.some(d => !Number.isInteger(d) || d < 0 || d > 6)) fail('invalid-argument', 'Choose valid working days.');
  if (![startMinute, endMinute, duration, breakStart, breakEnd].every(Number.isInteger) || startMinute < 0 || endMinute > 1440 || endMinute <= startMinute || endMinute - startMinute > 720 || ![15, 20, 30, 45, 60].includes(duration) || breakStart < startMinute || breakEnd > endMinute || breakEnd < breakStart) fail('invalid-argument', 'Check working hours, break, and consultation duration.');
  if (!Array.isArray(leaveDates) || leaveDates.length > 30 || leaveDates.some(d => typeof d !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(d))) fail('invalid-argument', 'Check unavailable dates.');
  const result = [];
  for (let day = 0; day <= 14; day++) {
    const date = pkDate(now + day * 86400000);
    if (!days.includes(new Date(`${date}T12:00:00+05:00`).getUTCDay()) || leaveDates.includes(date)) continue;
    for (let minute = startMinute; minute + duration <= endMinute; minute += duration) {
      if (minute < breakEnd && minute + duration > breakStart) continue;
      const starts = new Date(`${date}T00:00:00+05:00`).getTime() + minute * 60000;
      if (starts <= now) continue;
      result.push({ id: `${doctorId}_${date}_${minute}`, doctorId, hospitalId, departmentId, sessionId: sessionId(doctorId, date), date, minute, startsAt: Timestamp.fromMillis(starts), endsAt: Timestamp.fromMillis(starts + duration * 60000), bookedBy: null, blocked: false });
    }
  }
  if (result.length > 450) fail('invalid-argument', 'This schedule creates too many slots. Shorten the working day or increase the visit duration.');
  return result;
}

async function saveSchedule(request) {
  const who = await actor(request, ['doctor', 'admin']);
  const doctorId = id(request.data?.doctorId);
  if (who.role === 'doctor' && who.doctorId !== doctorId) fail('permission-denied', 'You can edit only your own schedule.');
  const schedule = request.data?.schedule || {};
  return db.runTransaction(async tx => {
    const doc = await tx.get(db.doc(`doctors/${doctorId}`));
    if (!doc.exists || doc.data().active !== true) fail('not-found', 'Active doctor not found.');
    const d = doc.data(); scope(who, d.hospitalId);
    const generated = scheduleSlots(doctorId, d.hospitalId, d.departmentId, schedule);
    const map = new Map(generated.map(s => [s.id, s]));
    const existing = await tx.get(db.collection('time_slots').where('doctorId', '==', doctorId).where('date', '>=', pkDate()));
    for (const slot of existing.docs) {
      if (slot.data().bookedBy && (!map.has(slot.id) || map.get(slot.id).endsAt.toMillis() !== slot.data().endsAt.toMillis())) fail('failed-precondition', 'This change conflicts with existing bookings. Reschedule those visits first.');
    }
    const old = new Map(existing.docs.map(s => [s.id, s]));
    const writes = generated.length + existing.docs.filter(s => !map.has(s.id) && !s.data().bookedBy).length;
    if (writes > 480) fail('failed-precondition', 'Too many schedule changes. Contact support.');
    for (const slot of generated) {
      const { id: slotId, ...fields } = slot;
      if (!old.get(slotId)?.data().bookedBy) tx.set(db.doc(`time_slots/${slotId}`), { ...fields, updatedAt: stamp() });
    }
    for (const slot of existing.docs) if (!map.has(slot.id) && !slot.data().bookedBy) tx.update(slot.ref, { blocked: true, updatedAt: stamp() });
    tx.set(db.doc(`doctor_schedules/${doctorId}`), { doctorId, hospitalId: d.hospitalId, ...Object.fromEntries(['days', 'startMinute', 'endMinute', 'duration', 'breakStart', 'breakEnd', 'leaveDates'].filter(k => schedule[k] !== undefined).map(k => [k, schedule[k]])), updatedAt: stamp() });
    tx.update(doc.ref, { consultationMinutes: schedule.duration, updatedAt: stamp() });
    audit(tx, who, 'schedule.updated', doctorId, d.hospitalId);
    return { slots: generated.length };
  });
}

async function manageDepartment(request) {
  const who = await actor(request, ['admin']);
  const departmentId = id(request.data?.departmentId || db.collection('departments').doc().id);
  const name = text(request.data?.name, 'Department name', 2, 60);
  const active = request.data?.active;
  if (typeof active !== 'boolean') fail('invalid-argument', 'Department status is required.');
  await db.runTransaction(async tx => {
    const ref = db.doc(`departments/${departmentId}`);
    const existing = await tx.get(ref);
    if (existing.exists) scope(who, existing.data().hospitalId);
    const doctors = await tx.get(db.collection('doctors').where('departmentId', '==', departmentId));
    if(!active&&doctors.docs.some(d=>d.data().active===true)) fail('failed-precondition', 'Reassign or deactivate this department’s doctors first.');
    if(doctors.size>400) fail('failed-precondition','This department requires a background migration before renaming.');
    const departments=await tx.get(db.collection('departments').where('hospitalId','==',who.hospitalId));
    const names=new Set(departments.docs.filter(d=>d.id!==departmentId&&d.data().active).map(d=>d.data().name));if(active) names.add(name);
    tx.set(ref, { name, active, isPublished: active, hospitalId: who.hospitalId, updatedAt: stamp() }, { merge: true });
    for(const d of doctors.docs)tx.update(d.ref,{specialty:name,updatedAt:stamp()});
    tx.update(db.doc(`hospitals/${who.hospitalId}`),{specialties:[...names],updatedAt:stamp()});
    audit(tx, who, 'department.updated', departmentId, who.hospitalId);
  });
  return { departmentId };
}

async function updateHospital(request) {
  const who = await actor(request, ['admin']);
  const name = text(request.data?.name, 'Hospital name', 2, 100);
  const area = text(request.data?.area, 'Location', 2, 100);
  const description = text(request.data?.description, 'Description', 10, 1000);
  const phone = text(request.data?.phone, 'Phone', 7, 24);
  const hours = text(request.data?.hours, 'Operating hours', 3, 160);
  const facilities = request.data?.facilities;
  if (!Array.isArray(facilities) || facilities.length > 20 || facilities.some(v => typeof v !== 'string' || v.length > 60)) fail('invalid-argument', 'Enter up to 20 facilities.');
  await db.runTransaction(async tx => {
    const ref = db.doc(`hospitals/${who.hospitalId}`);
    const existing = await tx.get(ref);
    if (!existing.exists) fail('not-found', 'Hospital not found.');
    tx.update(ref, { name, area, description, phone, hours, facilities, updatedAt: stamp() });
    audit(tx, who, 'hospital.updated', who.hospitalId, who.hospitalId);
  });
  return { success: true };
}

async function manageDoctor(request) {
  const who = await actor(request, ['admin']);
  const input = request.data || {};
  const name = text(input.name, 'Doctor name', 2, 80);
  const departmentId = id(input.departmentId);
  const department = await db.doc(`departments/${departmentId}`).get();
  if (!department.exists || !department.data().active) fail('not-found', 'Choose an active department.');
  scope(who, department.data().hospitalId);
  if (!Number.isInteger(input.fee) || input.fee < 0 || input.fee > 100000 || !Number.isInteger(input.experience) || input.experience < 0 || input.experience > 70) fail('invalid-argument', 'Check consultation fee and experience.');
  const bio = text(input.bio, 'Biography', 10, 1000);
  const qualifications=typeof input.qualifications==='string'?text(input.qualifications||'','Qualifications',0,200):'';
  if (typeof input.active !== 'boolean') fail('invalid-argument', 'Choose an account status.');
  let uid; let created = false;
  let doctorId = input.doctorId ? id(input.doctorId) : db.collection('doctors').doc().id;
  if (!input.doctorId) {
    const email = text(input.email, 'Email', 5, 120);
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) fail('invalid-argument', 'Enter a valid email address.');
    try { const user = await getAuth().createUser({ email, displayName: name }); uid = user.uid; created = true; }
    catch (e) { if (e.code === 'auth/email-already-exists') fail('already-exists', 'This email already has an account.'); throw e; }
    try { await getAuth().setCustomUserClaims(uid, { role: 'doctor', hospitalId: who.hospitalId, doctorId }); }
    catch (e) { await getAuth().deleteUser(uid); throw e; }
  }
  try {
    await db.runTransaction(async tx => {
      const ref = db.doc(`doctors/${doctorId}`);
      const current = await tx.get(ref);
      if (input.doctorId && !current.exists) fail('not-found', 'Doctor not found.');
      if (current.exists) { scope(who, current.data().hospitalId); uid = current.data().uid; }
      const checkedDepartment = await tx.get(department.ref);
      if (!checkedDepartment.exists || !checkedDepartment.data().active || checkedDepartment.data().hospitalId !== who.hospitalId) fail('failed-precondition', 'Department is no longer available.');
      if (current.exists && (!input.active || current.data().departmentId !== departmentId)) {
        const appointments = await tx.get(db.collection('appointments').where('doctorId', '==', doctorId).where('status', 'in', ['confirmed', 'waiting', 'checked_in', 'in_consultation']).limit(1));
        if (!appointments.empty) fail('failed-precondition', 'Resolve this doctor’s active appointments before changing department or deactivating.');
      }
      const currency=input.currency||'PKR';if(!/^[A-Z]{3}$/.test(currency))fail('invalid-argument','Choose a three-letter currency code.');
      tx.set(ref, { uid, name, hospitalId: who.hospitalId, departmentId, specialty: checkedDepartment.data().name, fee: input.fee, currency, experience: input.experience, bio, qualifications, active: input.active, isPublished: true, consultationMinutes: current.exists ? current.data().consultationMinutes || 30 : 30, updatedAt: stamp() }, { merge: true });
      tx.set(db.doc(`users/${uid}`), { name, role: 'doctor', doctorId, hospitalId: who.hospitalId, active: input.active, updatedAt: stamp() }, { merge: true });
      audit(tx, who, created ? 'doctor.provisioned' : 'doctor.updated', doctorId, who.hospitalId);
    });
  } catch (e) { if (created) await getAuth().deleteUser(uid); throw e; }
  return { doctorId, message: created ? 'Account created. The doctor can use Forgot password to set a password, then verify their email.' : 'Doctor updated.' };
}
module.exports = { completePatientProfile, scheduleSlots, saveSchedule, manageDepartment, updateHospital, manageDoctor };
