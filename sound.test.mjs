import assert from 'node:assert/strict'
const nodes={},get=id=>nodes[id]??={setAttribute(){},addEventListener(k,f){this[k]=f}}
let level=0,stopped=0,timer,update
Object.assign(globalThis,{document:{addEventListener(){},documentElement:{},querySelectorAll:()=>[],getElementById:get},addEventListener(){},window:globalThis,MediaStream:class{},AudioContext:class{
  createMediaStreamSource(){return {connect(){},disconnect(){}}}
  createAnalyser(){return {disconnect(){},getFloatTimeDomainData(a){a.fill(level)}}}
},MediaRecorder:class{
  start(){this.state='recording'}
  stop(){this.state='inactive';this.ondataavailable({data:new Blob(['sample'])});this.onstop()}
},setTimeout:f=>timer=f,setInterval:f=>update=f})
const track={enabled:true,stop(){stopped++}}
navigator.mediaDevices={getUserMedia:async()=>({getTracks:()=>[track],getAudioTracks:()=>[track]})}
await import('./public/sound.js')
for(const [v,expected] of [[0,'Сигнал слабый'],[0.1,'Сигнал есть'],[1,'Перегрузка']]){
  level=v
  await get('record').onclick()
  update();update()
  assert.equal(get('testLevel').value>0,v>0)
  timer()
  assert.ok(get('result').textContent.startsWith(expected))
  assert.equal(get('listen').disabled,false)
  get('panel').close()
  assert.equal(get('listen').disabled,true)
}
await get('record').onclick()
get('panel').close()
assert.equal(stopped,4)
console.log('Audio checks OK')

