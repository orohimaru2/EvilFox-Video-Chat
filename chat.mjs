import {randomBytes,createHash,scrypt,timingSafeEqual} from 'node:crypto'
import {promisify} from 'node:util'
const derive=promisify(scrypt)
const hash=value=>createHash('sha256').update(value).digest('hex')
const random=()=>randomBytes(32).toString('hex')
const valid=name=>/^[a-z0-9_]{3,32}$/.test(name)
const clean=value=>typeof value==='string'?value.trim():''
const attempts=new Map()
let busy=0
setInterval(()=>{attempts.clear()},60000).unref()

export async function chat(db,local){
  const rows=async(sql,...args)=>(await db.query(sql,args)).rows
  const one=async(...args)=>(await rows(...args))[0]
  await rows(`CREATE TABLE IF NOT EXISTS accounts (
    login text PRIMARY KEY, salt text NOT NULL, digest text NOT NULL)`)
  await rows(`CREATE TABLE IF NOT EXISTS sessions (
    token text PRIMARY KEY, login text REFERENCES accounts,
    expires timestamptz DEFAULT now()+interval '7 days')`)
  await rows(`CREATE TABLE IF NOT EXISTS channels (
    id serial PRIMARY KEY, title text, creator text REFERENCES accounts,
    members text[] NOT NULL, pair text UNIQUE)`)
  await rows(`CREATE TABLE IF NOT EXISTS messages (
    id serial PRIMARY KEY, channel integer REFERENCES channels,
    author text REFERENCES accounts, body text NOT NULL, sent timestamptz DEFAULT now())`)
  await rows('CREATE INDEX IF NOT EXISTS messages_history ON messages(channel,id)')
  const cookie=local?'volna':'__Host-volna'
  return async function api(req,res){
    const send=(code,data={})=>res.writeHead(code,{'Content-Type':'application/json'}).end(JSON.stringify(data))
    try{
      if(req.method!=='POST'||req.headers.origin!==(local?'http://':'https://')+req.headers.host||
        req.headers['content-type']!=='application/json')return send(403)
      let raw=''
      req.setEncoding('utf8')
      for await(const chunk of req){
        raw+=chunk
        if(raw.length>12000)return send(413)
      }
      let data
      try{data=JSON.parse(raw)}catch{return send(400)}
      if(!data || typeof data!=='object')return send(400)
      const action=req.url.slice(5)
      const token=hash((req.headers.cookie||'').split(/; */).find(c=>c.startsWith(cookie+'='))?.slice(cookie.length+1)||'')
      const set=value=>res.setHeader('Set-Cookie',cookie+'='+value+'; Path=/; HttpOnly; SameSite=Lax; Max-Age='+(value?604800:0)+(local?'':'; Secure'))
      const login=clean(data.login).toLowerCase()
      if(action==='register'||action==='login'){
        const ip=local?req.socket.remoteAddress:req.headers['x-forwarded-for']?.split(',').at(-1).trim()
        const count=attempts.get(ip)||0
        if(count>=20 || busy>=3)return send(429)
        attempts.set(ip,count+1)
        if(!valid(login)||typeof data.password!=='string'||data.password.length<10||data.password.length>128)return send(400)
        busy++
        try{
          const user=await one('SELECT * FROM accounts WHERE login=$1',login)
          const salt=user?.salt||random()
          const derived=await derive(data.password,salt,64,{N:65536,r:8,p:2,maxmem:96*1024*1024})
          if(action==='register'){
            if(!await one('INSERT INTO accounts VALUES ($1,$2,$3) ON CONFLICT DO NOTHING RETURNING login',login,salt,derived.toString('hex')))return send(409)
          }else if(!user||!timingSafeEqual(derived,Buffer.from(user.digest,'hex')))return send(401)
          const secret=random()
          await rows('DELETE FROM sessions WHERE expires<=now() OR token=$1',token)
          await rows('INSERT INTO sessions(token,login) VALUES ($1,$2)',hash(secret),login)
          set(secret)
          return send(200,{login})
        }finally{busy--}
      }
      if(action==='logout'){
        await rows('DELETE FROM sessions WHERE token=$1',token)
        set('')
        return send(200)
      }
      const me=(await one('SELECT login FROM sessions WHERE token=$1 AND expires>now()',token))?.login
      if(!me)return send(401)
      if(action==='list')return send(200,{login:me,channels:await rows(
        'SELECT id,title,members,creator FROM channels WHERE $1=ANY(members) ORDER BY id DESC',me)})
      if(action==='create'){
        const title=clean(data.title)
        if(!title||title.length>60)return send(400)
        return send(201,await one('INSERT INTO channels(title,creator,members) VALUES ($1,$2,ARRAY[$2::text]) RETURNING id',title,me))
      }
      if(action==='direct'||action==='add'){
        if(!valid(login)||login===me)return send(400)
        if(!await one('SELECT login FROM accounts WHERE login=$1',login))return send(404)
        if(action==='direct'){
          const members=[login,me].sort()
          return send(200,await one(`INSERT INTO channels(members,pair) VALUES ($1,$2)
            ON CONFLICT(pair) DO UPDATE SET pair=excluded.pair RETURNING id`,members,members.join(':')))
        }
      }
      const id=data.id
      if(!Number.isInteger(id)||id<1||id>2147483647)return send(400)
      if(action==='add'){
        const added=await one(`UPDATE channels SET members=array_append(members,$1)
          WHERE id=$2 AND creator=$3 AND NOT ($1=ANY(members)) RETURNING id`,login,id,me)
        return send(added?200:403)
      }
      if(!await one('SELECT id FROM channels WHERE id=$1 AND $2=ANY(members)',id,me))return send(403)
      if(action==='send'){
        const body=clean(data.body)
        if(!body||body.length>2000||body.includes('\0'))return send(400)
        await rows('INSERT INTO messages(channel,author,body) VALUES ($1,$2,$3)',id,me,body)
        return send(201)
      }
      if(action==='history'){
        const before=data.before??2147483647
        if(!Number.isInteger(before)||before<1||before>2147483647)return send(400)
        return send(200,{messages:(await rows('SELECT id,author,body,sent FROM messages WHERE channel=$1 AND id<$2 ORDER BY id DESC LIMIT 80',id,before)).reverse()})
      }
      return send(404)
    }catch(error){console.error('Chat API',error.code);send(500)}
  }
}
