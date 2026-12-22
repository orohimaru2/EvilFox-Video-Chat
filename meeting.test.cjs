// Optional smoke test. Requires playwright, Chrome and a local LiveKit server binary.
const {chromium}=require('playwright')
const {spawn,fork}=require('node:child_process')
const {once}=require('node:events')
const assert=require('node:assert/strict')
async function main(){
  const server=fork('./server.mjs',['--local'],{silent:true})
  const config=require('node:fs').readFileSync('compose.yaml','utf8').split('LIVEKIT_CONFIG: |')[1].split('  db:')[0]
    .replace(/\$\{LIVEKIT_[^}]+\}/g,'127.0.0.1')
  const lk=spawn(process.env.LIVEKIT_BINARY||'livekit-server',['--dev','--bind','127.0.0.1'],{windowsHide:true,env:{...process.env,LIVEKIT_CONFIG:config}})
  let browser
  try{
    lk.stderr.resume()
    lk.stdout.resume()
    server.stderr.pipe(process.stderr)
    await once(server.stdout,'data')
    browser=await chromium.launch({channel:'chrome',headless:true,args:['--use-fake-device-for-media-stream','--use-fake-ui-for-media-stream','--autoplay-policy=no-user-gesture-required']})
    const pages=[]
    async function participant(n){
      const p=await browser.newPage()
      p.setDefaultTimeout(12000)
      p.on('pageerror',e=>console.error(e.message))
      p.on('console',m=>{if(m.type()==='error')console.error(m.text().slice(0,120))})
      pages.push(p)
      await p.goto(n?pages[0].url():'http://127.0.0.1:3000/')
      await p.fill('#nickname','Person '+n)
      if(n===1){
        const buffer=await p.locator('#avatars button').first().screenshot()
        await p.setInputFiles('#picture',{name:'portrait.png',mimeType:'image/png',buffer})
        await p.waitForSelector('#avatars img')
      }else await p.locator('#avatars button').nth(n%8).click()
      await p.click(n?'#audio':'#video')
      if(n)await pages[0].click('#allow')
      try{await p.waitForSelector('#stage:not([hidden])')}
      catch(e){console.log(await p.locator('#title').textContent());throw e}
      console.log('joined',n+1)
    }
    const count=Number(process.env.MEETING_SIZE||3)
    for(let n=0;n<count;n++)await participant(n)
    const [host,guest]=pages
    await host.waitForFunction(n=>document.querySelectorAll('.tile').length===n,count)
    await host.waitForFunction(()=>[...document.querySelectorAll('.tile')].some(tile=>
      tile.querySelector('b').textContent.includes('Person 1') && tile.querySelector('.face img')?.naturalWidth===96))
    await guest.waitForFunction(()=>document.querySelector('.tile video')?.videoWidth>0)
    await guest.waitForFunction(()=>Array.from(document.querySelectorAll('audio')).some(a=>a.srcObject && a.currentTime>0))
    await guest.click('#mic')
    await host.waitForFunction(()=>Array.from(document.querySelectorAll('.tile b')).some(el=>el.textContent.includes('Person 1 · 🔇')))
    assert.equal(await host.locator('.tile').count(),count)
    await guest.click('#end')
    await host.waitForFunction(n=>document.querySelectorAll('.tile').length===n-1,count)
    console.log('Meeting OK')
  }finally{
    await browser?.close()
    lk.kill()
    server.kill()
  }
}
main().catch(e=>{console.error(e);process.exitCode=1})
