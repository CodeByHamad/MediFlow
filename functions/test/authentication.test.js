'use strict';
// Real Auth SDK flows against isolated local emulators, never cloud accounts.
const {test,before,after,afterEach}=require('node:test');
const assert=require('node:assert/strict');
const {readFileSync}=require('node:fs');
const {initializeApp,deleteApp}=require('firebase/app');
const {getAuth,connectAuthEmulator,createUserWithEmailAndPassword,signInWithEmailAndPassword,signOut,sendPasswordResetEmail,confirmPasswordReset,reload}=require('firebase/auth');
const {getFirestore,connectFirestoreEmulator,doc,setDoc,getDocFromServer,serverTimestamp,terminate}=require('firebase/firestore');
const {initializeTestEnvironment}=require('@firebase/rules-unit-testing');
const {initializeApp:initializeAdminApp,deleteApp:deleteAdminApp}=require('firebase-admin/app');
const {getAuth:adminAuth}=require('firebase-admin/auth');
const projectId='demo-mediflow-auth-review';
const authHost=process.env.FIREBASE_AUTH_EMULATOR_HOST;
const firestoreHost=process.env.FIRESTORE_EMULATOR_HOST;
let environment,adminApp,counter=0;const clients=[];
before(async()=>{
 if(!/^127\.0\.0\.1:\d+$/.test(authHost||'')||!/^127\.0\.0\.1:\d+$/.test(firestoreHost||''))throw new Error('This test requires isolated local Firebase emulators.');
 const [host,port]=firestoreHost.split(':');
 environment=await initializeTestEnvironment({projectId,firestore:{host,port:Number(port),rules:readFileSync('../firestore.spark.rules','utf8')}});
 adminApp=initializeAdminApp({projectId},'auth-review-admin');
});
afterEach(async()=>{for(const client of clients.splice(0)){await signOut(client.auth);await terminate(client.db);await deleteApp(client.app);}});
after(async()=>{await environment?.cleanup();if(adminApp)await deleteAdminApp(adminApp);});
function client(){
 const app=initializeApp({apiKey:'ADemoProjectApiKey000000000000000000000',projectId},`auth-review-${++counter}`);
 const auth=getAuth(app);connectAuthEmulator(auth,`http://${authHost}`,{disableWarnings:true});
 const db=getFirestore(app),[host,port]=firestoreHost.split(':');connectFirestoreEmulator(db,host,Number(port));
 const result={app,auth,db,email:`account-${counter}-${Date.now()}@auth-review.example.invalid`,password:'ReviewPass123!'};clients.push(result);return result;
}
async function signup(c){return (await createUserWithEmailAndPassword(c.auth,c.email,c.password)).user;}
test('registration, sign-out and login work without requiring verified email',async()=>{
 const c=client(),user=await signup(c);
 await setDoc(doc(c.db,`users/${user.uid}`),{name:'Authentication QA',email:c.email,role:'patient',active:true,phone:'',notifications:true,darkMode:false,createdAt:serverTimestamp(),updatedAt:serverTimestamp()});
 assert.equal(user.emailVerified,false);await signOut(c.auth);assert.equal(c.auth.currentUser,null);
 await signInWithEmailAndPassword(c.auth,c.email,c.password);
 assert.equal((await getDocFromServer(doc(c.db,`users/${user.uid}`))).data().role,'patient');
});
test('wrong passwords and duplicate registration are rejected',async()=>{
 const c=client();await signup(c);await signOut(c.auth);
 await assert.rejects(signInWithEmailAndPassword(c.auth,c.email,'IncorrectPassword!'),e=>['auth/wrong-password','auth/invalid-credential'].includes(e.code));
 await assert.rejects(createUserWithEmailAndPassword(c.auth,c.email,c.password),e=>e.code==='auth/email-already-in-use');
});
test('password reset replaces the old password and its action code cannot be reused',async()=>{
 const c=client();await signup(c);await signOut(c.auth);await sendPasswordResetEmail(c.auth,c.email);
 const response=await fetch(`http://${authHost}/emulator/v1/projects/${projectId}/oobCodes`);
 assert.equal(response.ok,true);
 const entry=(await response.json()).oobCodes.find(code=>code.email===c.email&&code.requestType==='PASSWORD_RESET');
 assert.ok(entry,'The isolated QA reset email should exist');
 await confirmPasswordReset(c.auth,entry.oobCode,'ChangedPass123!');
 await assert.rejects(confirmPasswordReset(c.auth,entry.oobCode,'AnotherPass123!'));
 await assert.rejects(signInWithEmailAndPassword(c.auth,c.email,c.password));
 await signInWithEmailAndPassword(c.auth,c.email,'ChangedPass123!');
 assert.equal(c.auth.currentUser.email,c.email);
});
test('disabled accounts cannot sign in',async()=>{
 const c=client(),user=await signup(c);
 await adminAuth(adminApp).updateUser(user.uid,{disabled:true});
 await assert.rejects(reload(user),e=>['auth/user-disabled','auth/user-token-expired'].includes(e.code));
 await signOut(c.auth);
 await assert.rejects(signInWithEmailAndPassword(c.auth,c.email,c.password),e=>e.code==='auth/user-disabled');
});
test('secondary registration does not replace the primary signed-in account',async()=>{
 const primary=client(),secondary=client(),owner=await signup(primary);await signup(secondary);
 assert.equal(primary.auth.currentUser.uid,owner.uid);await signOut(secondary.auth);
 assert.equal(primary.auth.currentUser.uid,owner.uid);
});
