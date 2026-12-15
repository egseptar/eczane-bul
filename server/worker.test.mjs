import test from 'node:test';
import assert from 'node:assert/strict';
import {handle} from './worker.mjs';

const request = path => new Request('https://app.test' + path);
const env = {GOOGLE_API_KEY:'test-google', COLLECT_API_KEY:'test-collect', NOSY_API_KEY:'test-nosy'};
const nearby = '/nearby?location=39.9,32.8&type=pharmacy&radius=2000';
test('fixed destination and server credentials, no diagnostic leakage', async () => {
  let sent;
  const response = await handle(request(nearby+'&key=ignored'),env, async url => {
    sent = url;
    return Response.json({status:'OK', results:[{name:'Test'}],error_message:'private'});
  });
  assert.equal(sent.host,'maps.googleapis.com');
  assert.equal(sent.searchParams.get('key'),env.GOOGLE_API_KEY);
  assert.deepEqual(await response.json(),{status:'OK',results:[{name:'Test'}]});
  assert.equal(response.headers.get('cache-control'),'no-store');
});
test('reject invalid or unconfigured searches', async () => {
  assert.equal((await handle(request(nearby),{})).status,503);
  for (const path of ['/collect?il=Ankara','/nosy?district=Merkez',nearby.replace('39.9','999'),nearby.replace('2000','30000')]) {
    assert.equal((await handle(request(path),env,()=>{throw Error()})).status,400);
  }
});
test('district and authentication survive provider mapping', async () => {
  let auth;
  const result = await handle(request('/collect?il=Ankara&ilce=Çankaya'),env,async (url, options)=>{
    auth=options.headers.authorization;
    return Response.json({result:[url.searchParams.get('ilce')]});
  });
  assert.equal(auth,'apikey test-collect');
  assert.deepEqual((await result.json()).result,['Çankaya']);
});
test('network error returns no fabricated results',async()=>{
  const response=await handle(request(nearby),env,()=>{throw Error('private')});
  assert.equal(response.status,502);
  assert.equal(await response.text(),'');
});
test('browser access only for configured origin', async () => {
  const {default: worker} = await import('./worker.mjs');
  const origin = 'https://app.test';
  for (const candidate of [origin,'https://other.test']) {
    const result = await worker.fetch(new Request(origin+'/unknown', {headers:{origin:candidate}}),{WEB_ORIGIN:origin});
    assert.equal(result.headers.get('access-control-allow-origin'),candidate===origin ? origin : null);
  }
});
