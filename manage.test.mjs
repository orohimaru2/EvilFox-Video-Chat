import assert from 'node:assert/strict'
import {mkdtempSync,readFileSync,writeFileSync,rmSync,readdirSync} from 'node:fs'
import {parseEnv} from 'node:util'
import {manage,site,acmeContact} from './manage.mjs'
assert.equal(acmeContact('admin@evilfox.win'),'email admin@evilfox.win')
assert.equal(acmeContact('email admin@evilfox.win'),'email admin@evilfox.win')
assert.equal(acmeContact(''),'')
assert.equal(acmeContact('invalid'),undefined)

assert.equal(site('https://CALL.example.org/'),'call.example.org')
for(const bad of ['bad','a.test/path','example.org:80','*.example.org','127.0.0.1','a..org','a.org\nfoo'])assert.equal(site(bad),undefined)
const root=process.cwd()
const temp=mkdtempSync(root+'/.test-')
try{
  process.chdir(temp)
  writeFileSync('Caddyfile',readFileSync(root+'/Caddyfile'))
  const commands=[]
  const fake=(cmd,args,opts)=>{
    commands.push([cmd,...args].join(' '))
    if(opts && !opts.input) writeFileSync(opts.stdio[1],'PGDMP')
  }
  writeFileSync('.env','DOMAIN=localhost\nPOSTGRES_PASSWORD=keepme\nEXTRA=unchanged\n')
  process.stdin.push('bad\nhttps://call.example.org/\nadmin@example.org\nrtc.example.org\n203.0.113.5\n')
  process.stdin.push(null)
  await manage(['install'],fake)
  const config=readFileSync('.env','utf8')
  const env=parseEnv(config)
  assert.equal(env.POSTGRES_PASSWORD,'keepme')
  assert.equal(env.DOMAIN,'call.example.org')
  assert.equal(env.EXTRA,'unchanged')
  assert.equal(env.ACME_CONTACT,'email admin@example.org')
  assert.equal(env.LIVEKIT_DOMAIN,'rtc.example.org')
  assert.equal(env.LIVEKIT_IP,'203.0.113.5')
  assert.equal(env.LIVEKIT_SECRET.length,64)
  writeFileSync('.env',config.replace('email admin@example.org','admin@example.org'))
  await manage(['update'],fake)
  assert.equal(readFileSync('.env','utf8'),config)
  commands.length=0
  await manage(['update','--git'],fake)
  assert.equal(readFileSync('.env','utf8'),config)
  assert.ok(readdirSync('backups').some(name=>name.endsWith('.dump')))
  assert.ok(commands.findIndex(c=>c.includes('pg_dump'))<commands.indexOf('git pull --ff-only'))
  commands.length=0
  await assert.rejects(manage(['update'],(cmd,args,opts)=>{
    if(opts) throw Error('dump failed')
    fake(cmd,args)
  }),/dump failed/)
  assert.ok(!commands.some(c=>c.includes('build')||c.includes('pull')))
  console.log('OK')
}finally{
  process.chdir(root)
  rmSync(temp,{recursive:true})
}
