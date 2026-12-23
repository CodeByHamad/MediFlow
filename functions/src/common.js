'use strict';
const { initializeApp, getApps } = require('firebase-admin/app');
const { getFirestore, FieldValue, Timestamp } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
if (!getApps().length) initializeApp();
const db = getFirestore();
const fail = (code, message) => { throw new HttpsError(code, message); };
function text(value, name, min = 1, max = 120) {
  if (typeof value !== 'string' || value.trim().length < min || value.trim().length > max) fail('invalid-argument', `${name} must contain ${min}–${max} characters.`);
  return value.trim();
}
function id(value, name = 'Identifier') {
  const result = text(value, name, 1, 128);
  if (!/^[a-zA-Z0-9_-]+$/.test(result)) fail('invalid-argument', `Invalid ${name.toLowerCase()}.`);
  return result;
}
async function actor(request, roles = ['patient', 'doctor', 'admin'], verified = true) {
  if (!request.auth) fail('unauthenticated', 'Sign in to continue.');
  if (verified && request.auth.token.email_verified !== true) fail('permission-denied', 'Verify your email address first.');
  const role = request.auth.token.role || 'patient';
  if (!roles.includes(role)) fail('permission-denied', 'Your account cannot perform this action.');
  const snapshot = await db.doc(`users/${request.auth.uid}`).get();
  if (!snapshot.exists || snapshot.data().active !== true || snapshot.data().role !== role) fail('permission-denied', 'This account is not active.');
  const hospitalId = request.auth.token.hospitalId;
  if (role !== 'patient' && (!hospitalId || snapshot.data().hospitalId !== hospitalId)) fail('permission-denied', 'Hospital access is not assigned.');
  return { uid: request.auth.uid, role, hospitalId, doctorId: request.auth.token.doctorId, name: snapshot.data().name };
}
function scope(who, hospitalId) {
  if (who.role !== 'patient' && who.hospitalId !== hospitalId) fail('permission-denied', 'This record belongs to a different hospital.');
}
function audit(tx, who, action, targetId, hospitalId) {
  tx.set(db.collection('audit_logs').doc(), { actorId: who.uid, action, targetId, hospitalId, createdAt: FieldValue.serverTimestamp() });
}
function notify(tx, uid, type, appointmentId, message) {
  tx.set(db.collection('notifications').doc(), { ownerId: uid, type, appointmentId, message, read: false, createdAt: FieldValue.serverTimestamp() });
}
function pkDate(value = Date.now()) { return new Date(Number(value) + 5 * 3600000).toISOString().slice(0, 10); }
function sessionId(doctorId, date) { return `${doctorId}_${date}`; }
const stamp = () => FieldValue.serverTimestamp();
module.exports = { db, FieldValue, Timestamp, fail, text, id, actor, scope, audit, notify, pkDate, sessionId, stamp };
