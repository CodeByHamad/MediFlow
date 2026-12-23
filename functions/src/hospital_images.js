'use strict';
const {getStorage}=require('firebase-admin/storage');
const {getApp}=require('firebase-admin/app');
const {db,actor,fail,audit,stamp}=require('./common');
async function setHospitalImages(request){
  const who=await actor(request,['admin']);const paths=request.data?.paths;
  if(!Array.isArray(paths)||paths.length>8||paths.some(p=>typeof p!=='string'||!new RegExp(`^hospital_images/${who.hospitalId}/[a-zA-Z0-9_-]+\\.jpg$`).test(p)))fail('invalid-argument','Choose up to eight JPEG images for your own hospital.');
  const bucket=getStorage().bucket(getApp().options.storageBucket||`${process.env.GCLOUD_PROJECT}.appspot.com`);
  for(const path of paths){let metadata;try{[metadata]=await bucket.file(path).getMetadata();}catch(_){fail('not-found','One of the uploaded images could not be found.');}if(metadata.contentType!=='image/jpeg'||Number(metadata.size)>=5*1024*1024)fail('invalid-argument','Images must be JPEG and smaller than 5 MB.');}
  await db.runTransaction(async tx=>{const ref=db.doc(`hospitals/${who.hospitalId}`);const snap=await tx.get(ref);if(!snap.exists)fail('not-found','Hospital not found.');tx.update(ref,{imagePaths:[...new Set(paths)],updatedAt:stamp()});audit(tx,who,'hospital.images_updated',who.hospitalId,who.hospitalId);});return {success:true};
}
module.exports={setHospitalImages};
