import {classifyFcmResult, fcmMessage, googleAccessToken, parseServiceAccount, secretEquals, type Delivery} from './core.ts';
const assert=(condition: unknown,message='assertion failed')=>{if(!condition)throw new Error(message);};
const delivery:Delivery={delivery_id:'delivery',lease_id:'lease',token:'secret-device-token',notification_id:'note',user_id:'user',title:'Apa kabar Oyen?',body:'Kalau bertemu lagi, bagikan kabarnya.',kind:'encounter_reminder',cat_id:'cat'};
Deno.test('FCM acceptance is not inferred from HTTP200 without a message name',()=>{
 assert(classifyFcmResult(200,{}).outcome==='failed');
 assert(classifyFcmResult(200,{name:'projects/p/messages/123'}).outcome==='sent');
});
Deno.test('only typed UNREGISTERED invalidates a token',()=>{
 assert(classifyFcmResult(404,{error:{status:'NOT_FOUND'}}).outcome==='failed');
 assert(classifyFcmResult(404,{error:{details:[{errorCode:'UNREGISTERED'}]}}).outcome==='invalid');
 assert(classifyFcmResult(403,{error:{details:[{errorCode:'SENDER_ID_MISMATCH'}]}}).outcome==='failed');
});
Deno.test('transient failures retry and malformed payload does not',()=>{
 for(const code of [401,429,500,503])assert(classifyFcmResult(code,null).outcome==='retry');
 assert(classifyFcmResult(400,{error:{details:[{errorCode:'INVALID_ARGUMENT'}]}}).outcome==='failed');
});
Deno.test('FCM message uses an idempotent Android tag and real cat navigation',()=>{
 const m=fcmMessage(delivery).message;
 assert(m.android.notification.tag==='note');assert(m.data.cat_id==='cat');
 assert(m.android.ttl==='86400s');assert(m.data.user_id==='user');assert(m.android.notification.icon==='ic_notification');
 // Use the launcher intent; the app has no custom notification-click intent filter.
 assert(!('click_action' in m.android.notification));
 const noCat=fcmMessage({...delivery,cat_id:null,kind:'admin'}).message;
 assert(!('cat_id' in noCat.data));assert(noCat.android.ttl==='604800s');
});
Deno.test('secret comparison rejects missing/mismatching values',async()=>{
 assert(await secretEquals('same','same'));assert(!await secretEquals('wrong','same'));assert(!await secretEquals('',''));
});
Deno.test('invalid Firebase config fails closed',()=>{
 for(const raw of [undefined,'{}','{"project_id":"../evil"}']) {
  let threw=false;try{parseServiceAccount(raw);}catch{threw=true;}assert(threw);
 }
});
Deno.test('OAuth assertion is RS256, scoped only to FCM, and never sends private key',async()=>{
 const key=await crypto.subtle.generateKey({name:'RSASSA-PKCS1-v1_5',modulusLength:2048,publicExponent:new Uint8Array([1,0,1]),hash:'SHA-256'},true,['sign','verify']);
 const privateBytes=new Uint8Array(await crypto.subtle.exportKey('pkcs8',key.privateKey));
 const pem='-----BEGIN PRIVATE KEY-----\n'+btoa(String.fromCharCode(...privateBytes))+'\n-----END PRIVATE KEY-----';
 const account={project_id:'pawmap-test',client_email:'test@pawmap-test.iam.gserviceaccount.com',private_key:pem};
 let checked=false;
 const token=await googleAccessToken(account,async(url,init)=>{
  assert(String(url)==='https://oauth2.googleapis.com/token');
  const body=new URLSearchParams(String((init as {body:unknown}).body));const assertion=body.get('assertion')!;
  const parts=assertion.split('.');
  const decode=(s:string)=>JSON.parse(atob(s.replaceAll('-','+').replaceAll('_','/')));
  assert(decode(parts[0]).alg==='RS256');const claims=decode(parts[1]);
  assert(claims.scope==='https://www.googleapis.com/auth/firebase.messaging');
  assert(claims.exp-claims.iat===3600);assert(!String((init as {body:unknown}).body).includes('PRIVATE'));
  const sig=Uint8Array.from(atob(parts[2].replaceAll('-','+').replaceAll('_','/')),c=>c.charCodeAt(0));
  assert(await crypto.subtle.verify('RSASSA-PKCS1-v1_5',key.publicKey,sig,new TextEncoder().encode(parts[0]+'.'+parts[1])));
  checked=true;return Response.json({access_token:'test-access-token'});
 },1700000000000);
 assert(token==='test-access-token'&&checked);
});
