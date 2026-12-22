import {meeting} from './conference.mjs'
import { createServer } from 'node:http'
import { readFileSync } from 'node:fs'
import { WebSocketServer } from 'ws'
import pg from 'pg'
import {randomBytes} from 'node:crypto'
import {chat} from './chat.mjs'

const local = process.argv.includes('--local')
const db = local ? null : new pg.Pool({max: 4})
const api=await chat(db || new (await import('@electric-sql/pglite')).PGlite(),local)
db?.on('error', console.error)
await db?.query(`CREATE TABLE IF NOT EXISTS calls (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  started_at timestamptz DEFAULT now(), ended_at timestamptz
)`)
await db?.query('UPDATE calls SET ended_at=now() WHERE ended_at IS NULL')

const files = new Map()
for(const name of ['dusk.svg','mark.svg','fox.png']){
  files.set('/'+name,[name.endsWith('.svg')?'image/svg+xml':'image/png',readFileSync(new URL('./public/'+name,import.meta.url))])
}
files.set('/livekit.js',['text/javascript',readFileSync(new URL('./node_modules/livekit-client/dist/livekit-client.umd.js',import.meta.url))])
files.set('/chat.js',['text/javascript',readFileSync(new URL('./public/chat.js',import.meta.url))])
for (const [file,type] of [['index.html','text/html'],['app.js','text/javascript'],['settings.js','text/javascript'],['sound.js','text/javascript'],['style.css','text/css']]) {
  files.set(file==='index.html'?'/':'/'+file, [type,readFileSync(new URL('./public/'+file,import.meta.url))])
}
const invites=new Map()
const limits=new Map()
setInterval(()=>limits.clear(),60000).unref()
function limited(req,action,max){
  const ip=local?req.socket.remoteAddress:req.headers['x-forwarded-for']?.split(',').at(-1).trim()
  const key=action+ip
  const count=(limits.get(key)||0)+1
  limits.set(key,count)
  return count>max
}

const lifetimes=[5,15,30,60]
function lookup(key){
  const invite=invites.get(key)
  if(invite?.expires>Date.now()) return invite
  if(invite){
    invites.delete(key)
    invite.meeting?.expire()
  }
}
setInterval(()=>{for(const key of invites.keys()) lookup(key)},60000).unref()
const server = createServer((req,res)=>{
  res.setHeader('Cache-Control','no-store')
  if(req.url.startsWith('/api/'))return api(req,res)
  const create=req.url.match(/^\/invite\/(\d+)$/)
  const check=req.url.match(/^\/invite\/([\w-]{16})$/)
  if(req.method==='POST' && create){
    const minutes=Number(create[1])
    if(!lifetimes.includes(minutes)) return res.writeHead(400).end()
    if(req.headers.origin!==(local?'http://':'https://')+req.headers.host)return res.writeHead(403).end()
    if(invites.size>=20000 || limited(req,'create',30)) return res.writeHead(429).end()
    const key=randomBytes(12).toString('base64url')
    const ttl=minutes*(local && process.env.TEST_MINUTE_MS ? Number(process.env.TEST_MINUTE_MS) : 60000)
    const owner=randomBytes(32).toString('hex')
    const password=req.headers['x-room-password']==='yes'?randomBytes(9).toString('base64url'):''
    const lobby=req.headers['x-room-lobby']!=='off'
    invites.set(key,{expires:Date.now()+ttl,owner,password,lobby})
    return res.writeHead(201,{'Content-Type':'application/json'}).end(JSON.stringify({key,ttl,owner,password,lobby}))
  }
  if(req.method==='GET' && check){
    const invite=lookup(check[1])
    if(!invite) return res.writeHead(410).end()
    return res.writeHead(200,{'Content-Type':'application/json'}).end(JSON.stringify({ttl:invite.expires-Date.now(),protected:!!invite.password,lobby:invite.lobby}))
  }
  const file = files.get(req.url)
  if (!file) return res.writeHead(404).end()
  res.writeHead(200, {'Content-Type':file[0]+'; charset=utf-8'}).end(file[1])
})

const sockets = new WebSocketServer({noServer:true,maxPayload:65536})
server.on('upgrade',(req,socket,head)=>{
  const key = req.url.match(/^\/call\/([\w-]{16})$/)?.[1]
  const origin = (local?'http://':'https://') + req.headers.host
  if (!key || req.headers.origin!==origin) return socket.destroy()
  sockets.handleUpgrade(req,socket,head,ws=>gate(key,ws,req))
})
function gate(key,ws,req){
  ws.on('error',()=>ws.terminate())
  ws.alive=true
  ws.on('pong',()=>ws.alive=true)
  if(!lookup(key))return ws.close(4002)
  const timer=setTimeout(()=>ws.close(4003),10000)
  ws.once('close',()=>clearTimeout(timer))
  ws.once('message',raw=>{
    clearTimeout(timer)
    const room=lookup(key)
    if(!room)return ws.close(4002)
    let data
    try{data=JSON.parse(raw)}catch{return ws.close(4003)}
    if(!data||typeof data!=='object'||limited(req,'join',60))return ws.close(4003)
    room.meeting??=meeting(room,db)
    room.meeting.enter(ws,data,()=>invites.delete(key))
  })
}
setInterval(()=>{
  for(const ws of sockets.clients){
    if(!ws.alive) ws.terminate()
    else { ws.alive=false; ws.ping() }
  }
},20000).unref()
server.listen(3000,local?'127.0.0.1':'0.0.0.0',()=>console.log('Listening on 3000'))
