'use strict';
const { db, actor, scope, id, fail, notify, audit, stamp, pkDate } = require('./common');

async function checkIn(request) {
  const who = await actor(request, ['admin']);
  const appointmentId = id(request.data?.appointmentId);
  return db.runTransaction(async tx => {
    const aRef = db.doc(`appointments/${appointmentId}`);
    const snap = await tx.get(aRef);
    if (!snap.exists) fail('not-found', 'This QR does not match an appointment.');
    const a = snap.data();
    scope(who, a.hospitalId);
    if (a.status !== 'confirmed') fail('failed-precondition', 'Appointment is already checked in, cancelled or finished.');
    const now = Date.now();
    if (now < a.startsAt.toMillis() - 60 * 60000 || now > a.endsAt.toMillis() + 30 * 60000 || a.appointmentDate !== pkDate()) fail('failed-precondition', 'Check-in is available from 60 minutes before until 30 minutes after the visit.');
    const queueRef = db.doc(`queues/${a.sessionId}`);
    const queue = await tx.get(queueRef);
    const doctor = await tx.get(db.doc(`doctors/${a.doctorId}`));
    if (!doctor.exists || doctor.data().active !== true) fail('failed-precondition', 'Doctor is unavailable.');
    const token = (queue.exists ? queue.data().lastToken : 0) + 1;
    tx.set(queueRef, { hospitalId: a.hospitalId, doctorId: a.doctorId, date: a.appointmentDate, lastToken: token, currentToken: queue.exists ? queue.data().currentToken : 0, currentAppointmentId: queue.exists ? queue.data().currentAppointmentId : null, consultationMinutes: doctor.data().consultationMinutes || 30, updatedAt: stamp() }, { merge: true });
    tx.set(db.doc(`queue_entries/${appointmentId}`), { appointmentId, hospitalId: a.hospitalId, doctorId: a.doctorId, patientId: a.patientId, sessionId: a.sessionId, token, status: 'waiting', createdAt: stamp(), updatedAt: stamp() });
    tx.update(aRef, { status: 'waiting', queueToken: token, checkedInAt: stamp(), updatedAt: stamp() });
    notify(tx, a.patientId, 'check_in', appointmentId, 'You are checked in. Your queue is ready in MediFlow.');
    audit(tx, who, 'appointment.checked_in', appointmentId, a.hospitalId);
    return { token, sessionId: a.sessionId };
  });
}

async function queueAction(request) {
  const who = await actor(request, ['doctor', 'admin']);
  const session = id(request.data?.sessionId, 'Session');
  const action = request.data?.action;
  if (!['call_next', 'start', 'complete', 'no_show', 'defer'].includes(action)) fail('invalid-argument', 'Invalid queue action.');
  return db.runTransaction(async tx => {
    const queueRef = db.doc(`queues/${session}`);
    const snapshot = await tx.get(queueRef);
    if (!snapshot.exists) fail('not-found', 'No checked-in patients in this session.');
    const q = snapshot.data();
    scope(who, q.hospitalId);
    if (who.role === 'doctor' && q.doctorId !== who.doctorId) fail('permission-denied', 'This queue is assigned to another doctor.');
    if (action === 'call_next') {
      if (q.currentAppointmentId) fail('failed-precondition', 'Finish the current consultation before calling the next patient.');
      const waiting = await tx.get(db.collection('queue_entries').where('sessionId', '==', session).where('status', '==', 'waiting').orderBy('token').limit(1));
      if (waiting.empty) fail('failed-precondition', 'No patients are waiting.');
      const entry = waiting.docs[0];
      const a = await tx.get(db.doc(`appointments/${entry.id}`));
      if (!a.exists || a.data().status !== 'waiting') fail('failed-precondition', 'Queue entry is inconsistent.');
      tx.update(queueRef, { currentAppointmentId: entry.id, currentToken: entry.data().token, updatedAt: stamp() });
      tx.update(entry.ref, { status: 'called', updatedAt: stamp() });
      tx.update(a.ref, { status: 'checked_in', updatedAt: stamp() });
      notify(tx, entry.data().patientId, 'queue_turn', entry.id, 'Your turn is approaching. Please open MediFlow.');
    } else {
      if (!q.currentAppointmentId) fail('failed-precondition', 'Call a patient first.');
      const ref = db.doc(`appointments/${q.currentAppointmentId}`);
      const a = await tx.get(ref);
      if (!a.exists) fail('not-found', 'Current appointment not found.');
      const current = a.data();
      if (action === 'start' && current.status !== 'checked_in') fail('failed-precondition', 'This consultation has already started.');
      if (action === 'complete' && current.status !== 'in_consultation') fail('failed-precondition', 'Start the consultation first.');
      if (['defer', 'no_show'].includes(action) && current.status !== 'checked_in') fail('failed-precondition', 'Only a called patient can be deferred or marked absent.');
      const next = action === 'start' ? 'in_consultation' : action === 'complete' ? 'completed' : action === 'no_show' ? 'no_show' : 'waiting';
      tx.update(ref, { status: next, updatedAt: stamp(), ...(next === 'completed' ? { completedAt: stamp() } : {}), ...(next === 'in_consultation' ? { startedAt: stamp() } : {}) });
      tx.update(db.doc(`queue_entries/${ref.id}`), { status: next, ...(action === 'defer' ? { token: q.lastToken + 1 } : {}), updatedAt: stamp() });
      if (action !== 'start') tx.update(queueRef, { currentAppointmentId: null, ...(action === 'defer' ? { lastToken: q.lastToken + 1 } : {}), updatedAt: stamp() });
      if (action === 'defer') tx.update(ref, { queueToken: q.lastToken + 1 });
      if (action === 'complete') notify(tx, current.patientId, 'completed', ref.id, 'Your consultation is complete. Thank you for choosing MediFlow.');
    }
    audit(tx, who, `queue.${action}`, session, q.hospitalId);
    return { success: true };
  });
}
module.exports = { checkIn, queueAction };
