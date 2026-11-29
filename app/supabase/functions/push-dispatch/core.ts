export type ServiceAccount = {project_id: string; client_email: string; private_key: string};
export type Delivery = {delivery_id: string; lease_id: string; token: string; notification_id: string; user_id: string; title: string; body: string; kind: string; cat_id: string | null};

const bytes = (value: string) => new TextEncoder().encode(value);
const base64url = (value: Uint8Array | string) => btoa(typeof value === 'string' ? value : String.fromCharCode(...value)).replaceAll('=', '').replaceAll('+', '-').replaceAll('/', '_');

export async function secretEquals(actual: string, expected: string): Promise<boolean> {
  if (!actual || !expected) return false;
  const [a,b] = await Promise.all([crypto.subtle.digest('SHA-256',bytes(actual)),crypto.subtle.digest('SHA-256',bytes(expected))]);
  let mismatch=0; const aa=new Uint8Array(a),bb=new Uint8Array(b);
  for(let i=0;i<aa.length;i++) mismatch|=aa[i]^bb[i];
  return mismatch===0;
}

export function parseServiceAccount(raw: string | undefined): ServiceAccount {
  const account=JSON.parse(raw ?? '{}');
  if(typeof account.project_id!=='string' || !/^[a-z0-9-]+$/.test(account.project_id) || typeof account.client_email!=='string' || !account.client_email.endsWith('.iam.gserviceaccount.com') || typeof account.private_key!=='string' || !account.private_key.includes('BEGIN PRIVATE KEY')) throw new Error('invalid_fcm_configuration');
  return account;
}

export async function googleAccessToken(account: ServiceAccount, fetcher: typeof fetch=fetch, now=Date.now()): Promise<string> {
  const header=base64url(JSON.stringify({alg:'RS256',typ:'JWT'}));
  const payload=base64url(JSON.stringify({iss:account.client_email,scope:'https://www.googleapis.com/auth/firebase.messaging',aud:'https://oauth2.googleapis.com/token',iat:Math.floor(now/1000),exp:Math.floor(now/1000)+3600}));
  const pem=account.private_key.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g,'');
  const key=await crypto.subtle.importKey('pkcs8',Uint8Array.from(atob(pem),c=>c.charCodeAt(0)),{name:'RSASSA-PKCS1-v1_5',hash:'SHA-256'},false,['sign']);
  const signature=await crypto.subtle.sign('RSASSA-PKCS1-v1_5',key,bytes(`${header}.${payload}`));
  const response=await fetcher('https://oauth2.googleapis.com/token',{method:'POST',headers:{'Content-Type':'application/x-www-form-urlencoded'},body:new URLSearchParams({grant_type:'urn:ietf:params:oauth:grant-type:jwt-bearer',assertion:`${header}.${payload}.${base64url(new Uint8Array(signature))}`}),signal:AbortSignal.timeout(15000)});
  const result=await response.json();
  if(!response.ok || typeof result.access_token!=='string') throw new Error('fcm_auth_failed');
  return result.access_token;
}

export function fcmMessage(delivery: Delivery) {
  return {message:{token:delivery.token,notification:{title:delivery.title,body:delivery.body},data:{notification_id:delivery.notification_id,user_id:delivery.user_id,kind:delivery.kind,...(delivery.cat_id?{cat_id:delivery.cat_id}:{})},android:{priority:'normal',ttl:delivery.kind.endsWith('reminder')?'86400s':'604800s',collapse_key:delivery.notification_id,restricted_package_name:'app.pawmap.mobile',notification:{tag:delivery.notification_id,icon:'ic_notification',color:'#28685e'}}}};
}

export function classifyFcmResult(status: number, json: unknown): {outcome:'sent'|'retry'|'invalid'|'failed';error:string|null} {
  if(status>=200 && status<300 && typeof (json as {name?: unknown})?.name==='string') return {outcome:'sent',error:null};
  const details=(json as {error?:{details?:{errorCode?:string}[]}})?.error?.details ?? [];
  const code=details.find(d=>d.errorCode)?.errorCode;
  // HTTP404 alone could be a misconfigured project. Only the typed FCM code
  // UNREGISTERED is sufficient evidence to invalidate a device token.
  if(code==='UNREGISTERED') return {outcome:'invalid',error:'UNREGISTERED'};
  if(status===429 || status===401 || status>=500) return {outcome:'retry',error:`FCM_${status}`};
  return {outcome:'failed',error:['SENDER_ID_MISMATCH','INVALID_ARGUMENT','THIRD_PARTY_AUTH_ERROR'].includes(code ?? '')?code!:`FCM_${status}`};
}
