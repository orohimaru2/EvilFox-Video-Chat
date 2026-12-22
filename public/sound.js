import {label,constraints} from './settings.js'

const $=id=>document.getElementById(id)
const monitors=new Map()
let context
export function unlockAudio(){
  try{
    context??=new AudioContext()
    if(context.state==='suspended')context.resume().catch(()=>{})
  }catch{}
}
document.addEventListener('pointerdown',()=>{if(context?.state==='suspended')unlockAudio()})

export function monitor(id,track,onSample){
  monitors.get(id)?.()
  if(!track || !context)return
  const source=context.createMediaStreamSource(new MediaStream([track]))
  const analyser=context.createAnalyser()
  analyser.fftSize=2048
  source.connect(analyser)
  const samples=new Float32Array(analyser.fftSize)
  let previous
  function sample(){
    const unavailable=track.muted || track.readyState==='ended'
    if(id==='localLevel'){
      const state=unavailable?'Микрофон недоступен':track.enabled?'':'Микрофон выключен'
      if(previous!==state)label('micState',state)
      previous=state
    }
    let sum=0,peak=0
    if(!unavailable && track.enabled){
      analyser.getFloatTimeDomainData(samples)
      for(const value of samples){
        sum+=value*value
        peak=Math.max(peak,Math.abs(value))
      }
    }
    const rms=Math.sqrt(sum/samples.length)
    $(id).value=Math.max(0,Math.min(1,1+Math.log10(rms)/3))
    onSample?.(rms,peak)
  }
  const timer=setInterval(sample,60)
  sample()
  monitors.set(id,()=>{
    clearInterval(timer)
    source.disconnect()
    analyser.disconnect()
    $(id).value=0
    monitors.delete(id)
  })
}

const result=text=>label('result',text)
const failure='Проверка недоступна. Проверьте устройство и разрешения.'
let version=0,recording,recorder,input,timeout,player
function releaseInput(){
  clearTimeout(timeout)
  monitor('testLevel')
  input?.getTracks().forEach(track=>track.stop())
  input=null
  $('record').disabled=$('tone').disabled=false
}
function silence(){
  if(!player)return
  player.pause()
  player.srcObject?.getTracks().forEach(track=>track.stop())
  player.srcObject=null
  player.removeAttribute('src')
  player=null
}
function clearTest(){
  version++
  silence()
  if(recorder?.state==='recording')recorder.stop()
  recorder=null
  releaseInput()
  if(recording)URL.revokeObjectURL(recording)
  recording=null
  $('listen').disabled=true
  result($('controls').hidden?'Запись остаётся в браузере до закрытия настроек.':'Идёт звонок. Собеседник может слышать вас.')
}
$('panel').addEventListener('close',clearTest)
$('settings').addEventListener('click',clearTest)
$('preferences').addEventListener('submit',clearTest)
for(const id of ['audioinput','audiooutput','noise','echo'])$(id).addEventListener('change',clearTest)
window.addEventListener('pagehide',clearTest)

$('record').onclick=async()=>{
  clearTest()
  const run=version
  unlockAudio()
  $('record').disabled=$('tone').disabled=true
  result('Запрос доступа…')
  try{
    if(!context || !window.MediaRecorder)throw Error()
    const audio=constraints('audioinput',{
      audioinput:$('audioinput').value,noise:$('noise').checked,echo:$('echo').checked
    },true)
    const captured=await navigator.mediaDevices.getUserMedia({audio})
    if(run!==version){captured.getTracks().forEach(track=>track.stop());return}
    input=captured
    let strongest=0,clipped=0
    monitor('testLevel',input.getAudioTracks()[0],(rms,peak)=>{
      strongest=Math.max(strongest,rms)
      if(peak>=0.99)clipped++
    })
    const chunks=[]
    const current=recorder=new MediaRecorder(input)
    current.ondataavailable=e=>{if(e.data.size)chunks.push(e.data)}
    current.onerror=()=>{if(run===version){clearTest();result(failure)}}
    current.onstop=()=>{
      if(run!==version)return
      recorder=null
      releaseInput()
      if(!chunks.length)return result(failure)
      recording=URL.createObjectURL(new Blob(chunks,{type:current.mimeType || chunks[0].type}))
      $('listen').disabled=false
      result(clipped>=3?'Перегрузка. Уменьшите усиление микрофона.':
        strongest<0.01?'Сигнал слабый. Проверьте микрофон и громкость.':'Сигнал есть. Прослушайте запись.')
    }
    current.start()
    result('Скажите несколько слов…')
    timeout=setTimeout(()=>{if(current.state==='recording')current.stop()},3000)
  }catch{if(run===version){clearTest();result(failure)}}
}

async function playTest(tone){
  silence()
  const audio=player=new Audio()
  const failed=()=>{if(player===audio){silence();result(failure)}}
  audio.onerror=failed
  try{
    unlockAudio()
    if(audio.setSinkId && $('audiooutput').value)await audio.setSinkId($('audiooutput').value)
    if(player!==audio)return
    if(tone){
      const destination=context.createMediaStreamDestination()
      audio.srcObject=destination.stream
      await audio.play()
      if(player!==audio)return
      for(const [i,hz] of [440,660].entries()){
        const osc=context.createOscillator(), gain=context.createGain()
        const start=context.currentTime+0.1+i*0.45
        osc.frequency.value=hz
        gain.gain.setValueAtTime(0,start)
        gain.gain.linearRampToValueAtTime(0.08,start+0.03)
        gain.gain.linearRampToValueAtTime(0,start+0.32)
        osc.connect(gain).connect(destination)
        if(i===1)osc.onended=()=>{if(player===audio)silence()}
        osc.start(start)
        osc.stop(start+0.38)
      }
      result('Слышите два сигнала? Если нет, проверьте выход и громкость.')
    }else{
      audio.src=recording
      audio.onended=()=>{if(player===audio){silence();result('Запись остаётся в браузере до закрытия настроек.')}}
      await audio.play()
      if(player===audio)result('Воспроизведение записи…')
    }
  }catch{failed()}
}
$('listen').onclick=()=>playTest(false)
$('tone').onclick=()=>playTest(true)
