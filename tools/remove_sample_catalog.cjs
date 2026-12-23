'use strict';
// Removes only the tagged, unowned fictional catalog and its test visits.
// Never queries or changes Firebase Auth accounts or users documents.
const fs = require('node:fs');
const {cloudClient, projectId} = require('./firebase_project_admin.cjs');
const base = `projects/${projectId}/databases/(default)/documents`;
const sampleIds = ['h1','h2','h3'];
const str = (record, key) => record.fields?.[key]?.stringValue;
const isSample = record => record.fields?.sample?.booleanValue === true;
async function main() {
  if (projectId !== 'mediflow-care-20261220') throw new Error('Unexpected project.');
  const mode = process.argv[2] ?? '--plan';
  if (!['--plan','--apply','--verify'].includes(mode)) throw new Error('Use --plan, --apply or --verify.');
  const api = await cloudClient('https://firestore.googleapis.com');
  const query = async (collectionId, field, value) => {
    const response = await api.post(`/v1/${base}:runQuery`, {structuredQuery:{
      from:[{collectionId}], where:{fieldFilter:{field:{fieldPath:field},op:'EQUAL',value}},
    }}, {skipLog:{reqBody:true,resBody:true}});
    return response.body.filter(item=>item.document).map(item=>item.document);
  };
  const hospitals = await query('hospitals','sample',{booleanValue:true});
  for (const h of hospitals) {
    if (!sampleIds.includes(h.name.split('/').pop()) || str(h,'ownerUid') ||
        !str(h,'name')?.endsWith('(Sample)') || !str(h,'description')?.startsWith('Fictional clinic')) {
      throw new Error('A tagged hospital is not an untouched seed fixture. Refusing cleanup.');
    }
  }
  const records = [...hospitals];
  const removedHospitalIds = new Set(hospitals.map(h=>h.name.split('/').pop()));
  for (const h of hospitals) {
    const hospitalId = h.name.split('/').pop();
    for (const collection of ['doctors','departments','time_slots','doctor_schedules','appointments','queues','queue_entries','audit_logs','doctor_requests']) {
      const related = await query(collection,'hospitalId',{stringValue:hospitalId});
      if (collection === 'doctor_requests' && related.length) throw new Error('A hospital has a real registration request. Refusing cleanup.');
      for (const record of related) {
        if (collection === 'doctors' && (!isSample(record) || str(record,'uid'))) {
          throw new Error('A hospital has a non-sample doctor. Refusing cleanup.');
        }
        records.push(record);
      }
    }
  }
  const taggedDoctors = await query('doctors','sample',{booleanValue:true});
  if (taggedDoctors.some(d=>!removedHospitalIds.has(str(d,'hospitalId')))) {
    throw new Error('An orphaned sample doctor needs separate review.');
  }
  for (const a of records.filter(r=>r.name.includes('/appointments/'))) {
    records.push(...await query('notifications','appointmentId',{stringValue:a.name.split('/').pop()}));
  }
  try {
    const catalog = (await api.get(`/v1/${base}/settings/catalog`,{skipLog:{resBody:true}})).body;
    if (!isSample(catalog) || str(catalog,'source') !== 'MediFlow sample catalog') throw new Error('Catalog metadata is not a sample fixture.');
    records.push(catalog);
  } catch (error) {
    if (error.status !== 404 && error.context?.response?.statusCode !== 404 && !error.message?.includes('404')) throw error;
  }
  const unique = [...new Map(records.map(record=>[record.name,record])).values()];
  const counts = {};
  for (const record of unique) {
    if (!record.name.startsWith(`${base}/`) || record.name.includes('/users/')) throw new Error('Unsafe target.');
    const collection = record.name.slice(base.length+1).split('/')[0];
    counts[collection] = (counts[collection] ?? 0)+1;
  }
  const backupPath = 'build/sample-catalog-removal.local.json';
  if (mode === '--verify') {
    if (unique.length) throw new Error('Sample records still exist.');
    console.log('Verified: no tagged sample hospitals, doctors or sample catalog metadata remain.');
    return;
  }
  if (mode === '--plan') {
    if (fs.existsSync(backupPath)) throw new Error('A backup already exists. Preserve it before creating another plan.');
    fs.mkdirSync('build',{recursive:true});
    fs.writeFileSync(backupPath,JSON.stringify({projectId,createdAt:new Date().toISOString(),counts,records:unique},null,2));
    console.log(JSON.stringify({mode,counts,total:unique.length,backupPath}));
    return;
  }
  const saved = JSON.parse(fs.readFileSync(backupPath,'utf8'));
  const savedVersions = new Map(saved.records.map(r=>[r.name,r.updateTime]));
  if (saved.projectId !== projectId || unique.some(record=>savedVersions.get(record.name)!==record.updateTime)) {
    throw new Error('The catalog changed after the backup. Refusing deletion; review and create a fresh backup.');
  }
  // Keep the fixture hospitals until the final batch so a failed run can resume
  // discovery safely. Only unchanged backed-up records may be deleted.
  const weight = record=>record.name.includes('/hospitals/') || record.name.endsWith('/settings/catalog') ? 2 : record.name.includes('/doctors/') ? 1 : 0;
  const ordered = [...unique].sort((a,b)=>weight(a)-weight(b));
  for (let offset=0;offset<ordered.length;offset+=300) {
    await api.post(`/v1/${base}:commit`,{writes:ordered.slice(offset,offset+300).map(record=>({
      delete:record.name,currentDocument:{updateTime:record.updateTime},
    }))},{skipLog:{reqBody:true,resBody:true}});
  }
  console.log(JSON.stringify({mode,removed:counts,total:unique.length,backupPath}));
}
main().catch(error=>{console.error(error.message);process.exitCode=1;});
