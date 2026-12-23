'use strict';
// Creates sample clinic/catalog data only in the dedicated MediFlow project.
// Does not create Auth accounts, patient profiles, appointments or verified emails.
const {cloudClient, projectId} = require('./firebase_project_admin.cjs');
const base = `projects/${projectId}/databases/(default)/documents`;
function value(v) {
  if (v === null) return {nullValue:null};
  if (v instanceof Date) return {timestampValue:v.toISOString()};
  if (Array.isArray(v)) return {arrayValue:{values:v.map(value)}};
  switch (typeof v) {
    case 'string': return {stringValue:v};
    case 'boolean': return {booleanValue:v};
    case 'number': return Number.isInteger(v) ? {integerValue:String(v)} : {doubleValue:v};
    case 'object': return {mapValue:{fields:fields(v)}};
    default: throw new Error('Unsupported catalog field');
  }
}
const fields = object => Object.fromEntries(Object.entries(object).map(([k,v])=>[k,value(v)]));
async function main() {
  if (projectId !== 'mediflow-care-20261220') throw new Error('Unexpected Firebase project.');
  const api = await cloudClient('https://firestore.googleapis.com');
  try {
    await api.get(`/v1/${base}/settings/catalog`, {skipLog:{resBody:true}});
    throw new Error('A catalog already exists. This bootstrap never overwrites appointments or availability.');
  } catch (error) { if (error.status !== 404 && error.context?.response?.statusCode !== 404 && !error.message?.includes('404')) throw error; }
  const writes = [];
  const put = (id, data) => writes.push({update:{name:`${base}/${id}`,fields:fields(data)},currentDocument:{exists:false}});
  const specialties=['Cardiology','Dermatology','General','Pediatrics','Neurology','Dental','Orthopedics','Ophthalmology'];
  const hospitals=[['h1','Evergreen Medical Center (Sample)','Clifton, Karachi',24.8138,67.0299],['h2','Crescent Care Hospital (Sample)','DHA, Karachi',24.795,67.065],['h3','Harbor Health Institute (Sample)','Gulshan, Karachi',24.918,67.098]];
  for (const [id,name,area,latitude,longitude] of hospitals) {
    put(`hospitals/${id}`,{name,area,latitude,longitude,description:'Fictional clinic for testing MediFlow. Appointments here do not reserve real medical care.',specialties,phone:'',hours:'Daily · 9 AM–4 PM',facilities:['Pharmacy','Diagnostics','Accessible entrance','Parking'],active:true,isPublished:true,sample:true});
    specialties.forEach((name,index)=>put(`departments/${id}_s${index}`,{name,hospitalId:id,active:true,isPublished:true}));
  }
  const names=['Omar Ahmed','Sara Malik','Hassan Ali','Ayesha Khan','Zain Raza','Mariam Noor','Bilal Shah','Hina Saeed','Fahad Rehman','Noor Fatima','Saad Mirza','Amna Farooq','Ali Hamza','Sana Rashid','Usman Tariq','Hira Nasir','Talha Iqbal','Zoya Aslam','Danish Qureshi','Mahnoor Arif'];
  const today=new Date(Date.now()+5*3600000).toISOString().slice(0,10);
  let slots=0;
  for (let index=0;index<names.length;index++) {
    const doctorId=`d${index+1}`,hospitalId=`h${index%3+1}`,departmentId=`${hospitalId}_s${index%8}`;
    put(`doctors/${doctorId}`,{name:`Dr. ${names[index]}`,hospitalId,departmentId,specialty:specialties[index%8],fee:1500+(index%5)*500,currency:'PKR',experience:7+index%12,bio:'A fictional specialist profile for testing the MediFlow patient experience. No real medical consultation is provided.',qualifications:'Sample profile',active:true,isPublished:true,consultationMinutes:30,sample:true});
    for (let day=0;day<=14;day++) {
      const date=new Date(Date.parse(`${today}T12:00:00Z`)+day*86400000).toISOString().slice(0,10);
      const sessionId=`${doctorId}_${date}`;
      for (let minute=540;minute+30<=960;minute+=30) {
        if (minute>=720 && minute<780) continue;
        const startsAt=new Date(Date.parse(`${date}T00:00:00+05:00`)+minute*60000);
        if (startsAt.getTime()<=Date.now()) continue;
        put(`time_slots/${doctorId}_${date}_${minute}`,{doctorId,hospitalId,departmentId,date,sessionId,minute,startsAt,endsAt:new Date(startsAt.getTime()+1800000),bookedBy:null,blocked:false});
        slots++;
      }
    }
  }
  put('settings/catalog',{sample:true,createdAt:new Date(),horizonDays:14,source:'MediFlow sample catalog',version:1});
  for(let offset=0;offset<writes.length;offset+=400) {
    await api.post(`/v1/${base}:commit`,{writes:writes.slice(offset,offset+400)},{skipLog:{reqBody:true,resBody:true}});
    console.log(`Created ${Math.min(offset+400,writes.length)}/${writes.length} sample catalog records.`);
  }
  console.log(`Cloud catalog ready: 3 sample hospitals, 20 fictional doctors, ${slots} available time slots. No patient accounts were created.`);
}
if(require.main===module) {
  console.error('Cloud sample seeding has been retired. Add real hospital records through the app; use the local Firebase emulator for fictional fixtures.');
  process.exitCode=1;
}
