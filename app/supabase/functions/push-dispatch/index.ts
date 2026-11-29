import {createClient} from 'npm:@supabase/supabase-js@2.81.1';
import {classifyFcmResult, type Delivery, fcmMessage, googleAccessToken, parseServiceAccount, secretEquals} from './core.ts';

const json=(value: unknown,status=200)=>new Response(JSON.stringify(value),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});

Deno.serve(async req=>{
  if(req.method!=='POST') return json({error:'method_not_allowed'},405);
  const authorization=req.headers.get('Authorization') ?? '';
  const serverKey=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  // Authenticate this scheduled endpoint directly with a dedicated random
  // server-only credential. User JWTs and public keys cannot dispatch messages.
  const dispatchSecret=Deno.env.get('PUSH_DISPATCH_SECRET') ?? '';
  const allowed = dispatchSecret && await secretEquals(authorization,`Bearer ${dispatchSecret}`);
  if(!allowed || !serverKey) return json({error:'forbidden'},403);
  let account,accessToken;
  try {
    account=parseServiceAccount(Deno.env.get('FCM_SERVICE_ACCOUNT_JSON'));
    accessToken=await googleAccessToken(account);
  } catch {return json({error:'push_not_configured_or_fcm_auth_unavailable'},503);}
  const client=createClient(Deno.env.get('SUPABASE_URL')!,serverKey,{auth:{persistSession:false,autoRefreshToken:false}});
  try {
    const {error:prepareError}=await client.rpc('prepare_notification_dispatch');
    if(prepareError) throw new Error('prepare_failed');
    const {data,error:claimError}=await client.rpc('claim_notification_deliveries',{p_limit:10});
    if(claimError) throw new Error('claim_failed');
    let accepted=0,retrying=0,failed=0;
    // A bounded batch avoids the Edge Function wall clock limit and FCM spikes.
    for(const delivery of (data ?? []) as Delivery[]) {
      const {data:valid,error:validationError}=await client.rpc('validate_notification_delivery',{p_id:delivery.delivery_id,p_lease:delivery.lease_id});
      if(validationError) throw new Error('validation_failed');
      if(!valid) continue;
      let result: ReturnType<typeof classifyFcmResult>;
      try {
        const response=await fetch(`https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,{method:'POST',headers:{Authorization:`Bearer ${accessToken}`,'Content-Type':'application/json'},body:JSON.stringify(fcmMessage(delivery)),signal:AbortSignal.timeout(8000)});
        const responseBody=await response.json().catch(()=>null);
        result=classifyFcmResult(response.status,responseBody);
      } catch {result={outcome:'retry',error:'network_unavailable'};}
      const {error}=await client.rpc('finish_notification_delivery',{p_id:delivery.delivery_id,p_lease:delivery.lease_id,p_outcome:result.outcome,p_error:result.error});
      if(error) throw new Error('settlement_failed');
      if(result.outcome==='sent') accepted++;else if(result.outcome==='retry') retrying++;else failed++;
    }
    const {error:reconcileError}=await client.rpc('reconcile_notification_broadcasts');
    if(reconcileError) throw new Error('reconcile_failed');
    return json({fcm_accepted:accepted,retrying,failed});
  } catch(error) {
    // Never log response bodies, tokens, service-account data or message copy.
    console.error(error instanceof Error?error.message:'dispatch_failed');
    return json({error:'dispatch_failed'},500);
  }
});
