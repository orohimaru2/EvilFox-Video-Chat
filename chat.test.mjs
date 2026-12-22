import {fork} from 'node:child_process'
import {once} from 'node:events'
import assert from 'node:assert/strict'
const server=fork('./server.mjs',['--local'],{silent:true})
server.stderr.pipe(process.stderr)
const origin='http://127.0.0.1:3000'
const timer=setTimeout(()=>{server.kill();process.exit(1)},30000)
function client(){
  let cookie=''
  return async(action,data={},expected=200)=>{
    const response=await fetch(origin+'/api/'+action,{method:'POST',headers:{origin,cookie,'content-type':'application/json'},body:JSON.stringify(data)})
    assert.equal(response.status,expected,action+' '+response.status)
    if(response.headers.has('set-cookie'))cookie=response.headers.get('set-cookie').split(';')[0]
    return response.json()
  }
}
try{
  await Promise.race([once(server.stdout,'data'),once(server,'exit').then(()=>{throw Error('startup')})])
  const a=client(),b=client(),c=client()
  const password='test-only-12345'
  await a('list',{},401)
  for(const [request,login] of [[a,'alice'],[b,'bob'],[c,'eve']])await request('register',{login,password})
  const dm=await a('direct',{login:'bob'})
  assert.deepEqual(dm,await b('direct',{login:'alice'}))
  await a('send',{...dm,body:'Привет'},201)
  assert.equal((await b('history',dm)).messages[0].body,'Привет')
  await c('history',dm,403)
  await c('send',{...dm,body:'no'},403)
  await a('add',{...dm,login:'eve'},403)
  const channel=await a('create',{title:'Общий'},201)
  await b('history',channel,403)
  await a('add',{...channel,login:'bob'})
  await b('add',{...channel,login:'eve'},403)
  await b('send',{...channel,body:'hello'},201)
  assert.equal((await a('history',channel)).messages.length,1)
  assert.equal((await c('list')).channels.length,0)
  await a('logout')
  await a('list',{},401)
  await a('login',{login:'alice',password:'wrong-password'},401)
  await a('login',{login:'alice',password})
  assert.equal((await a('list')).channels.length,2)
  console.log('Chat OK')
}finally{clearTimeout(timer);server.kill()}
