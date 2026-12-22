import {AccessToken,RoomServiceClient} from 'livekit-server-sdk'
import {randomBytes} from 'node:crypto'

const id=()=>randomBytes(16).toString('hex')
const local=process.argv.includes('--local')
const key=process.env.LIVEKIT_KEY || (local && 'devkey')
const secret=process.env.LIVEKIT_SECRET || (local && 'secret')
if(!key||!secret)throw Error('Missing LiveKit credentials')
const url=local?'ws://127.0.0.1:7880':'wss://'+process.env.LIVEKIT_DOMAIN
const service=local?null:new RoomServiceClient('http://livekit:7880',key,secret)
const send=(ws,data)=>{if(ws?.readyState===1)ws.send(JSON.stringify(data))}
export function meeting(invite,db){
  const waiting=new Map(), members=new Map()
  let host,room,record,closed=false
  function roster(){
    const people=Array.from(members.values(),w=>w.profile)
    for(const ws of members.values())send(ws,{people})
  }
  function account(){
    if(members.size>=2 && !record)record=db?.query('INSERT INTO calls DEFAULT VALUES RETURNING id').then(r=>r.rows[0].id).catch(console.error)
    if(members.size<2 && record){
      record.then(n=>n && db.query('UPDATE calls SET ended_at=now() WHERE id=$1',[n])).catch(console.error)
      record=null
    }
  }
  function finish(code){
    if(code===4006)closed=true
    const old=room
    host=null
    room=null
    for(const ws of [...waiting.values(),...members.values()])ws.close(code)
    waiting.clear()
    members.clear()
    account()
    if(old && service)service.deleteRoom(old).catch(e=>console.warn('LiveKit cleanup',e.code))
  }
  async function admit(ws){
    waiting.delete(ws.uid)
    if(ws.readyState!==1)return
    members.set(ws.uid,ws)
    account()
    const token=new AccessToken(key,secret,{identity:ws.uid,name:ws.profile.name,ttl:'60s'})
    token.addGrant({roomJoin:true,room,canPublish:true,canSubscribe:true,canPublishData:false,canUpdateOwnMetadata:false})
    try{
      const jwt=await token.toJwt()
      if(!members.has(ws.uid))return
      send(ws,{token:jwt,url})
      roster()
    }catch{ws.close(1011)}
  }
  function next(){
    if(!host||host.readyState!==1)return
    if(!invite.lobby){
      for(const ws of waiting.values())admit(ws)
      return
    }
    const guest=waiting.values().next().value
    send(host,{request:guest?.uid||null,name:guest?.profile.name,count:waiting.size})
  }
  function expire(){
    for(const ws of waiting.values())ws.close(4002)
    waiting.clear()
    next()
  }
  function enter(ws,data,revoke){
    if(closed||Date.now()>=invite.expires)return ws.close(4002)
    const owner=data.owner===invite.owner
    if(owner && host)return ws.close(4001)
    if(!owner && invite.password && data.password!==invite.password)return ws.close(4003)
    if(!owner && waiting.size+members.size>= (host?10:9))return ws.close(4001)
    ws.uid=id()
    const name=typeof data.name==='string'?data.name.trim().replace(/[\x00-\x1f\u202a-\u202e\u2066-\u2069]/g,'').slice(0,40):''
    const avatar=typeof data.avatar==='string' && /^(?:[0-7]|data:image\/jpeg;base64,[A-Za-z0-9+/]{1,16000}={0,2})$/.test(data.avatar)?data.avatar:'0'
    ws.profile={id:ws.uid,name:name||'Guest '+ws.uid.slice(0,4),avatar,owner}
    ws.once('close',()=>{
      if(host===ws)return finish(4005)
      if(waiting.delete(ws.uid))next()
      if(members.delete(ws.uid)){
        if(service && room)service.removeParticipant(room,ws.uid).catch(()=>{})
        roster()
        account()
      }
    })
    if(!owner){
      waiting.set(ws.uid,ws)
      send(ws,{waiting:true})
      next()
      return
    }
    host=ws
    room=id()
    ws.on('message',raw=>{
      if(host!==ws)return
      let cmd
      try{cmd=JSON.parse(raw)}catch{return ws.close(1007)}
      if(cmd?.endRoom===true){revoke();finish(4006);return}
      if(Date.now()>=invite.expires)return expire()
      const guest=waiting.get(cmd?.request)
      if(!guest)return
      if(cmd.allow===true)admit(guest)
      else{waiting.delete(guest.uid);guest.close(4004)}
      next()
    })
    admit(ws)
    if(waiting.size)next()
  }
  return {enter,expire}
}
