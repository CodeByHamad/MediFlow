'use strict';
// This script can only connect to local emulators and a demo-prefixed project.
const project = process.env.GCLOUD_PROJECT || 'demo-mediflow';
if (!project.startsWith('demo-')) throw new Error('Seed is restricted to demo projects.');
process.env.GCLOUD_PROJECT = project;
process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST ||= '127.0.0.1:9099';
if (![process.env.FIRESTORE_EMULATOR_HOST, process.env.FIREBASE_AUTH_EMULATOR_HOST].every(h => /^(127\.0\.0\.1|localhost):\d+$/.test(h))) throw new Error('Only local emulator hosts are permitted.');
const { getAuth } = require('firebase-admin/auth');
const { db, Timestamp, pkDate, sessionId } = require('../src/common');
const { scheduleSlots } = require('../src/management');
const specialties = ['Cardiology', 'Dermatology', 'General', 'Pediatrics', 'Neurology', 'Dental', 'Orthopedics', 'Ophthalmology'];
const names = ['Omar Ahmed','Sara Malik','Hassan Ali','Ayesha Khan','Zain Raza','Mariam Noor','Bilal Shah','Hina Saeed','Fahad Rehman','Noor Fatima','Saad Mirza','Amna Farooq','Ali Hamza','Sana Rashid','Usman Tariq','Hira Nasir','Talha Iqbal','Zoya Aslam','Danish Qureshi','Mahnoor Arif'];
const password = 'MediFlow123!';
async function user(uid, email, name, claims) {
  try { await getAuth().createUser({ uid, email, password, displayName: name, emailVerified: true }); }
  catch (e) { if (e.code !== 'auth/uid-already-exists' && e.code !== 'auth/email-already-exists') throw e; }
  await getAuth().setCustomUserClaims(uid, claims);
  await db.doc(`users/${uid}`).set({ name, email, role: claims.role || 'patient', ...claims, active: true, notifications: true, darkMode: false, phone: '', createdAt: Timestamp.now() }, { merge: true });
}
async function main() {
  const hospitals = [ ['h1','Evergreen Medical Center','Clifton, Karachi',24.8138,67.0299], ['h2','Crescent Care Hospital','DHA, Karachi',24.795,67.065], ['h3','Harbor Health Institute','Gulshan, Karachi',24.918,67.098] ];
  for (const [hospitalId,name,area,latitude,longitude] of hospitals) {
    await db.doc(`hospitals/${hospitalId}`).set({ name, area, description: 'Fictional multispecialty hospital offering coordinated, patient-centered care in Karachi.', latitude, longitude, specialties, phone: '+92 21 5550 0100', hours: 'Mon–Sat · 9 AM–4 PM', facilities: ['Pharmacy','Diagnostics','Accessible entrance','Parking'], active: true, isPublished: true });
    for (let i=0; i<specialties.length; i++) await db.doc(`departments/${hospitalId}_s${i}`).set({ hospitalId, name: specialties[i], active: true, isPublished: true });
    await user(`admin_${hospitalId}`, `admin${hospitalId.slice(1)}@mediflow.test`, `${name} Administrator`, { role: 'admin', hospitalId });
  }
  const schedule = { days: [0,1,2,3,4,5,6], startMinute: 540, endMinute: 960, duration: 30, breakStart: 720, breakEnd: 780, leaveDates: [] };
  const allSlots = [];
  for (let i=0; i<20; i++) {
    const doctorId=`d${i+1}`, hospitalId=`h${i%3+1}`, specialty=specialties[i%8], departmentId=`${hospitalId}_s${i%8}`, uid=`doctor${i+1}`;
    await user(uid, `doctor${i+1}@mediflow.test`, `Dr. ${names[i]}`, { role:'doctor',hospitalId,doctorId });
    await db.doc(`doctors/${doctorId}`).set({ uid, name:`Dr. ${names[i]}`,hospitalId,departmentId,specialty,fee:1500+(i%5)*500,currency:'PKR',experience:7+i%12,bio:'A fictional specialist focused on thoughtful consultations, clear communication, and patient wellbeing.', active:true,isPublished:true,consultationMinutes:30 });
    await db.doc(`doctor_schedules/${doctorId}`).set({ doctorId,hospitalId,...schedule });
    const slots=scheduleSlots(doctorId,hospitalId,departmentId,schedule);
    for(let offset=0;offset<slots.length;offset+=400){const batch=db.batch();for(const {id,...s} of slots.slice(offset,offset+400)){batch.set(db.doc(`time_slots/${id}`),s);}await batch.commit();}
    allSlots.push(...slots);
  }
  for(let i=1;i<=15;i++) await user(`patient${i}`,`patient${i}@mediflow.test`, i===1?'Alex Morgan':`Demo Patient ${i}`,{role:'patient'});
  const now=Date.now(), today=pkDate();
  for(let i=1;i<=4;i++){
    const appointmentId=`sample_queue_${i}`,slotId=`d1_${today}_sample${i}`, startsAt=Timestamp.fromMillis(now+15*60000),endsAt=Timestamp.fromMillis(now+45*60000),status=i===1?'in_consultation':'waiting';
    await db.doc(`time_slots/${slotId}`).set({doctorId:'d1',hospitalId:'h1',departmentId:'h1_s0',date:today,sessionId:sessionId('d1',today),startsAt,endsAt,bookedBy:appointmentId,blocked:false});
    await db.doc(`appointments/${appointmentId}`).set({patientId:`patient${i}`,patientName:i===1?'Alex Morgan':`Demo Patient ${i}`,doctorId:'d1',doctorName:'Dr. Omar Ahmed',hospitalId:'h1',departmentId:'h1_s0',slotId,sessionId:sessionId('d1',today),appointmentDate:today,startsAt,endsAt,consultationFee:1500,currency:'PKR',reason:'Fictional routine consultation',status,queueToken:i,checkedInAt:Timestamp.now(),createdAt:Timestamp.now(),updatedAt:Timestamp.now()});
    await db.doc(`queue_entries/${appointmentId}`).set({appointmentId,patientId:`patient${i}`,doctorId:'d1',hospitalId:'h1',sessionId:sessionId('d1',today),token:i,status,createdAt:Timestamp.now(),updatedAt:Timestamp.now()});
  }
  await db.doc(`queues/${sessionId('d1',today)}`).set({doctorId:'d1',hospitalId:'h1',date:today,currentAppointmentId:'sample_queue_1',currentToken:1,lastToken:4,consultationMinutes:30,updatedAt:Timestamp.now()});
  const future=allSlots.find(s=>s.doctorId==='d2'&&s.date===pkDate(now+86400000));
  await db.doc('appointments/sample_upcoming').set({patientId:'patient1',patientName:'Alex Morgan',doctorId:'d2',doctorName:'Dr. Sara Malik',hospitalId:future.hospitalId,departmentId:future.departmentId,slotId:future.id,sessionId:future.sessionId,appointmentDate:future.date,startsAt:future.startsAt,endsAt:future.endsAt,consultationFee:2000,currency:'PKR',reason:'Routine demo consultation',status:'confirmed',createdAt:Timestamp.now(),updatedAt:Timestamp.now()});
  await db.doc(`time_slots/${future.id}`).update({bookedBy:'sample_upcoming'});
  for(let i=0;i<42;i++){
    const day=now-(i%14+1)*86400000,doctorId=`d${i%20+1}`,hospitalId=`h${(i%20)%3+1}`;
    await db.doc(`appointments/history_${i}`).set({patientId:`patient${i%15+1}`,patientName:`Demo Patient ${i%15+1}`,doctorId,doctorName:`Dr. ${names[i%20]}`,hospitalId,departmentId:`${hospitalId}_s${i%8}`,slotId:`history_${i}`,sessionId:sessionId(doctorId,pkDate(day)),appointmentDate:pkDate(day),startsAt:Timestamp.fromMillis(day),endsAt:Timestamp.fromMillis(day+1800000),consultationFee:2000,currency:'PKR',reason:'Fictional completed consultation',status:i%7===0?'cancelled':'completed',createdAt:Timestamp.fromMillis(day),updatedAt:Timestamp.fromMillis(day),completedAt:Timestamp.fromMillis(day+1800000)});
  }
  await db.doc('notifications/seed_welcome').set({ownerId:'patient1',appointmentId:'sample_upcoming',type:'confirmation',message:'Your demo appointment is confirmed. Open your appointment to view the details.',read:false,createdAt:Timestamp.now()});
  console.log('Seed complete: 3 hospitals, 8 specialties per hospital, 20 doctors, 15 patients, schedules, slots, appointments and queues.');
  console.log('Emulator-only password: MediFlow123! | patient1@mediflow.test | doctor1@mediflow.test | admin1@mediflow.test');
}
main().then(()=>process.exit(0)).catch(e=>{console.error(e.message);process.exit(1);});
