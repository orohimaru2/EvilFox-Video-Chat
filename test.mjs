import {fork} from 'node:child_process'
import {once} from 'node:events'
import assert from 'node:assert/strict'
import WebSocket from 'ws'
import {TokenVerifier} from 'livekit-server-sdk'
const env={...process.env,TEST_MINUTE_MS:'200',LIVEKIT_KEY:'devkey',LIVEKIT_SECRET:'secret'}
const server=fork('./server.mjs',['--local'],{silent:true,env})
server.stderr.pipe(process.stderr)
const origin='http://127.0.0.1:3000'
const clients=[]
let key
function client(hello={}){
  const ws=new WebSocket('ws://127.0.0.1:3000/call/'+key,{origin})
  clients.push(ws)
  ws.messages=[]
  ws.on('message',data=>ws.messages.push(JSON.parse(data)))
  ws.on('open',()=>ws.send(JSON.stringify(hello)))
  return ws
}
async function wait(ws,match){
  for(let i=0;i<400;i++){
    const message=ws.messages.find(match)
    if(message)return message
    await new Promise(r=>setTimeout(r,10))
  }
  throw Error('No event '+match)
}
const timeout=setTimeout(()=>{server.kill();process.exit(1)},30000)
try{
  await once(server.stdout,'data')
  for(const path of ['/','/style.css','/app.js','/settings.js','/sound.js','/livekit.js'])assert.equal((await fetch(origin+path)).status,200)
  const url=origin+'/invite/'
  const headers={origin,'X-Room-Password':'yes'}
  const create=async(minutes,headers)=> (await fetch(url+minutes,{method:'POST',headers})).json()
  assert.equal((await fetch(url+'9',{method:'POST',headers})).status,400)
  const invite=await create(60,headers)
  key=invite.key
  const {password,owner}=invite
  assert.ok(password && owner)
  const publicRoom=await fetch(url+key).then(r=>r.json())
  assert.equal(publicRoom.owner,undefined)
  assert.equal(publicRoom.password,undefined)
  assert.equal((await once(client({password:'wrong'}),'close'))[0],4003)
  const early=client({password,name:'guest'})
  await wait(early,m=>m.waiting)
  const host=client({owner,name:'Ведущий',avatar:'3'})
  const knock=await wait(host,m=>m.name==='guest')
  assert.ok(!early.messages.some(m=>m.token))
  const declined=once(early,'close')
  host.send(JSON.stringify({request:knock.request,allow:false}))
  assert.equal((await declined)[0],4004)
  const verifier=new TokenVerifier('devkey','secret')
  const verify=async ws=>verifier.verify((await wait(ws,m=>m.token)).token)
  const hostGrant=await verify(host)
  const ids=new Set([hostGrant.sub])
  let last
  for(let i=1;i<10;i++){
    const name='Member'+i
    last=client({password,name,avatar:'5'})
    const {request}=await wait(host,m=>m.name===name)
    host.send(JSON.stringify({request,allow:true}))
    const grant=await verify(last)
    assert.equal(grant.video.room,hostGrant.video.room)
    assert.ok(grant.video.roomJoin && !grant.video.roomAdmin)
    assert.equal(grant.name,name)
    ids.add(grant.sub)
  }
  assert.equal(ids.size,10)
  const {people}=await wait(host,m=>m.people?.length===10)
  assert.equal(people[9].avatar,'5')
  assert.equal(people[0].owner,true)
  assert.equal((await once(client({password}),'close'))[0],4001)
  last.close()
  await once(last,'close')
  const replacement=client({password,name:'new'})
  const pending=await wait(host,m=>m.name==='new')
  host.send(JSON.stringify({request:pending.request,allow:true}))
  await verify(replacement)
  const ended=once(replacement,'close')
  host.send(JSON.stringify({endRoom:true}))
  assert.equal((await ended)[0],4006)
  assert.equal((await fetch(url+key)).status,410)
  const open=await create(5,{origin,'X-Room-Lobby':'off'})
  key=open.key
  const a=client({owner:open.owner}), b=client()
  await verify(a); await verify(b)
  await new Promise(resolve=>setTimeout(resolve,1100))
  assert.equal((await fetch(url+key)).status,410)
  assert.equal(b.readyState,1)
  const left=once(b,'close')
  a.close()
  assert.equal((await left)[0],4005)
  console.log('LiveKit admission OK')
}finally{
  clearTimeout(timeout)
  clients.forEach(ws=>ws.terminate())
  server.kill()
}
