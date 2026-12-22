import {settings,label as setText,t,constraints,restoreOutput} from './settings.js'
import {monitor,unlockAudio} from './sound.js'
const $=id=>document.getElementById(id)

let key=location.hash.slice(1), deadline=0, creating
let owner=history.state?.key===key?history.state.owner:null
let request
function decide(allow){
  socket?.send(JSON.stringify({request,allow}))
  $('knock').hidden=true
}
$('allow').onclick=()=>decide(true)
$('deny').onclick=()=>decide(false)
$('revoke').onclick=()=>{
  if(socket?.readyState===1 && confirm(t('Закрыть звонок и отозвать ссылку?'))){
    socket.send(JSON.stringify({endRoom:true}))
    deadline=Date.now()
    tick()
  }
}
let socket,pc
window.onhashchange=()=>location.reload()
function tick(){
  const seconds=Math.max(0,Math.ceil((deadline-Date.now())/1000))
  $('timer').textContent=seconds?t('Для входа ')+Math.floor(seconds/60)+':'+String(seconds%60).padStart(2,'0'):t('Время входа истекло')
  $('copy').hidden=!seconds
  $('new').hidden=!!seconds || !!socket
  if(!seconds){
    $('knock').hidden=true
    $('visitor').hidden=$('hostInfo').hidden=true
    if(socket?.readyState===1 && !pc) return stop('Приглашение истекло')
    $('start').hidden=true
    if(!socket) status('Приглашение истекло','Попросите новую ссылку или создайте свою комнату.')
  }
}
async function invite(){
  const response=await fetch('/invite/'+(key || $('ttl').value),key?{}:{
    method:'POST',headers:{'X-Room-Lobby':$('lobby').checked?'on':'off','X-Room-Password':$('protect').checked?'yes':'no'}
  })
  if(!response.ok && response.status!==410) throw Error()
  const data=response.ok?await response.json():{ttl:0}
  if(data.key){
    key=data.key
    owner=data.owner
    history.replaceState({key,owner,password:data.password},'','#'+key)
  }
  $('security').hidden=true
  $('hostInfo').hidden=!owner
  $('visitor').hidden=!!owner || !data.ttl
  $('passRow').hidden=!data.protected
  if(owner){
    setText('policy',data.lobby?'Вы ведущий · вход по одобрению':'Вы ведущий · автоматический вход')
    $('passValue').textContent=history.state.password||''
    $('secret').hidden=!history.state.password
  }
  deadline=Date.now()+data.ttl
  $('ttl').hidden=true
  $('timer').hidden=false
  setText('copy','Скопировать ссылку')
  tick()
  setInterval(tick,1000)
}
function ensure(){
  return creating??=invite().catch(()=>{
    creating=null
    status('Не удалось получить приглашение','Обновите страницу или откройте новую комнату.')
    $('new').hidden=false
    throw Error()
  })
}
$('copy').onclick=async()=>{
  try{await ensure()}catch{return}
  if(deadline<=Date.now())return
  try{await navigator.clipboard.writeText(location.href); setText('copy','Скопировано')}
  catch{prompt(t('Ссылка на звонок'),location.href)}
}

async function start(video){
  unlockAudio()
  $('start').hidden=true
  $('share').disabled=true
  try{await ensure()}catch{$('start').hidden=false;return}
  if(deadline<=Date.now())return tick()
  if(!owner && !$('passRow').hidden && !$('roomPass').value){
    $('start').hidden=false
    status('Ввести имя и пароль встречи')
    return
  }
  $('identity').hidden=true
  $('visitor').hidden=true
  $('secret').open=false
  $('mic').hidden=$('cam').hidden=true
  $('controls').hidden=false
  status('Ожидание ведущего')
  try{
    const ws=socket=new WebSocket((location.protocol==='https:'?'wss://':'ws://')+location.host+'/call/'+key)
    ws.onopen=()=>{
      if(socket!==ws)return
      $('revoke').hidden=!owner
      ws.send(JSON.stringify({owner,password:$('roomPass').value,name:$('nickname').value,avatar}))
    }
    let queue=Promise.resolve()
    ws.onmessage=e=>{
      queue=queue.then(async()=>{
        if(socket!==ws)return
        const message=JSON.parse(e.data)
        if(message.token)connect(message,video,ws).catch(()=>{if(socket===ws)stop('Не удалось подключиться к LiveKit')})
        else signal(message)
      }).catch(()=>{if(socket===ws)stop('Ошибка соединения')})
    }
    ws.onclose=e=>{
      if(socket!==ws)return
      const reasons={4001:'Комната занята',4002:'Приглашение истекло',4003:'Неверный пароль или слишком много попыток',4004:'Вход отклонён',4005:'Ведущий завершил звонок'}
      if(e.code===4006||e.code===4002)deadline=Date.now()
      stop(reasons[e.code]||'Сервер недоступен')
    }
  }catch{stop('Сервер недоступен')}
}
$('audio').onclick=()=>start(false)
$('video').onclick=()=>start(true)
$('end').onclick=()=>stop('Звонок завершён')
window.onpagehide=()=>stop('Звонок завершён')

if(location.hash){
  $('security').hidden=true
  if(/^[\w-]{16}$/.test(key)){
    setText('title','Вход во встречу')
    setText('hint','Вас пригласили на звонок. Выберите формат подключения.')
    ensure().catch(()=>{})
  }else{
    $('start').hidden=$('copy').hidden=$('ttl').hidden=true
    $('new').hidden=false
    status('Ссылка недействительна')
  }
}

const {Room,RoomEvent:E,Track}=LivekitClient
const icons=['🦊','🐼','🐯','🐨','🐸','🐳','🦉','🐙']
let avatar='0',custom=''
try{
  avatar=localStorage.getItem('volna.avatar')||'0'
  $('nickname').value=localStorage.getItem('volna.name')||''
  if(avatar.startsWith('data:image/jpeg;base64,'))custom=avatar
}catch{}
function face(element,value){
  if(value==='0'||value?.startsWith('data:image/jpeg;base64,')){
    const img=new Image()
    img.src=value==='0'?'/fox.png':value
    img.alt=''
    element.replaceChildren(img)
  }else element.textContent=icons[value]||icons[0]
}
function caption(){
  $('caption').textContent=$('nickname').value.trim()||t('Вы')
}
$('nickname').addEventListener('input',caption)
new MutationObserver(caption).observe(document.documentElement,{attributes:true,attributeFilter:['lang']})
caption()
function choices(){
  face($('portrait'),avatar)
  $('portrait').classList.toggle('photo',avatar===custom)

  $('avatars').replaceChildren(...[...icons.map((_,i)=>String(i)),...(custom?[custom]:[])].map(value=>{
    const button=document.createElement('button')
    face(button,value)
    button.setAttribute('aria-label',icons[value]||t('Аватар'))
    button.setAttribute('aria-pressed',String(value===avatar))
    button.onclick=()=>{avatar=value;choices()}
    return button
  }))
}
choices()
$('picture').onchange=async()=>{
  const file=$('picture').files[0]
  if(!file)return
  try{
    if(file.size>5000000 || !['image/jpeg','image/png','image/webp'].includes(file.type))throw Error()
    const image=await createImageBitmap(file)
    const size=Math.min(image.width,image.height)
    const canvas=document.createElement('canvas')
    canvas.width=canvas.height=96
    canvas.getContext('2d').drawImage(image,(image.width-size)/2,(image.height-size)/2,size,size,0,0,96,96)
    image.close()
    custom=avatar=canvas.toDataURL('image/jpeg',0.72)
    choices()
  }catch{alert(t('Выберите JPG, PNG или WebP до 5 МБ'))}
  $('picture').value=''
}
const stage=$('stage')
let profiles=new Map()
const tiles=new Map(),outputs=new Map()
function status(title,hint=''){
  setText('title',title)
  setText('hint',hint)
}
function detach(el){
  el?.bound?.detach(el)
  el?.remove()
}
function signal(m){
  if(m.waiting)status('Ожидание ведущего')
  if('request' in m){
    request=m.request
    $('guestName').textContent=(m.name||t('Гость'))+' · '+m.count
    $('knock').hidden=!request
  }
  if(m.people){
    profiles=new Map(m.people.map(p=>[p.id,p]))
    render()
  }
}
function render(){
  if(!pc || stage.hidden)return
  const seen=new Set(),audible=new Set()
  let peak=0
  for(const p of [pc.localParticipant,...pc.remoteParticipants.values()]){
    const id=p.identity, profile=profiles.get(id)
    const local=p===pc.localParticipant
    if(!local && !profile)continue
    const name=profile?.name||p.name||t('Гость')
    const audio=p.getTrackPublication(Track.Source.Microphone)?.track
    if(!local && audio){
      audible.add(id)
      peak=Math.max(peak,p.audioLevel)
      if(outputs.get(id)?.bound!==audio){
        detach(outputs.get(id))
        const el=audio.attach()
        el.bound=audio
        outputs.set(id,el)
        document.body.append(el)
        if(el.setSinkId && $('remote').sinkId)el.setSinkId($('remote').sinkId).catch(()=>{})
        el.play().catch(()=>{if(pc)$('play').hidden=false})
      }
    }
    for(const source of [Track.Source.Camera,Track.Source.ScreenShare]){
      const pub=p.getTrackPublication(source)
      const track=pub && !pub.isMuted?pub.track:null
      const screen=source===Track.Source.ScreenShare
      if(screen && !track)continue
      const key=id+source
      seen.add(key)
      let tile=tiles.get(key)
      if(!tile){
        tile=document.createElement('article')
        tile.className=screen?'tile presentation':'tile'
        tile.innerHTML='<div class="face"></div><b></b>'
        tile.ondblclick=()=>tile.requestFullscreen?.()
        tiles.set(key,tile)
        if(screen)stage.prepend(tile)
        else stage.append(tile)
      }
      const icon=tile.querySelector('.face')
      const value=profile?.avatar||avatar
      if(icon.dataset.avatar!==value){face(icon,value);icon.dataset.avatar=value}
      tile.querySelector('b').textContent=(profile?.owner?'★ ':'')+name+(screen?' · 🖥':p.isMicrophoneEnabled?'':' · 🔇')
      tile.classList.toggle('speaking',p.isSpeaking)
      const old=tile.querySelector('video')
      if((old?.bound||null)!==track){
        detach(old)
        if(track){
          const el=track.attach()
          el.bound=track
          el.muted=true
          el.playsInline=true
          tile.append(el)
        }
      }
      icon.hidden=!!track
    }
  }
  for(const [id,tile] of tiles)if(!seen.has(id)){
    detach(tile.querySelector('video'));tile.remove();tiles.delete(id)
  }
  for(const [id,el] of outputs)if(!audible.has(id)){detach(el);outputs.delete(id)}
  $('peerLevel').value=Math.min(1,peak*3)
  stage.dataset.size=seen.size<=1?'one':seen.size<=4?'few':seen.size<=9?'many':'ten'
  const self=pc.localParticipant
  $('mic').classList.toggle('off',!self.isMicrophoneEnabled)
  $('cam').classList.toggle('off',!self.isCameraEnabled)
  setText('mic',self.isMicrophoneEnabled?'Выключить микрофон':'Включить микрофон')
  setText('cam',self.isCameraEnabled?'Выключить камеру':'Включить камеру')
  setText('share',self.isScreenShareEnabled?'Остановить показ':'Показать экран')
  $('share').classList.toggle('active',self.isScreenShareEnabled)
}
function stop(reason){
  const room=pc
  pc=null
  socket?.close()
  socket=null
  room?.disconnect().catch(()=>{})
  for(const el of outputs.values())detach(el)
  for(const tile of tiles.values())detach(tile.querySelector('video'))
  outputs.clear();tiles.clear();profiles.clear()
  stage.replaceChildren()
  stage.hidden=true
  document.querySelector('main section').hidden=false
  $('knock').hidden=$('revoke').hidden=$('levels').hidden=$('controls').hidden=$('play').hidden=true
  $('visitor').hidden=!!owner || deadline<=Date.now()
  $('identity').hidden=$('start').hidden=false
  monitor('localLevel')
  status(reason)
  if(deadline)tick()
}
function meter(){
  const track=pc?.localParticipant.getTrackPublication(Track.Source.Microphone)?.track
  monitor('localLevel',track?.mediaStreamTrack)
}
async function connect(message,video,ws){
  const room=pc=new Room({dynacast:true,videoCaptureDefaults:{resolution:{width:640,height:360}}})
  try{
    localStorage.setItem('volna.avatar',avatar)
    localStorage.setItem('volna.name',$('nickname').value.trim())
  }catch{}
  await restoreOutput()
  if(socket!==ws)return
  for(const event of [E.ParticipantConnected,E.ParticipantDisconnected,E.TrackSubscribed,E.TrackUnsubscribed,E.TrackMuted,E.TrackUnmuted,E.LocalTrackPublished,E.LocalTrackUnpublished,E.ActiveSpeakersChanged,E.Reconnected]){
    room.on(event,()=>{if(pc===room)queueMicrotask(render)})
  }
  room.on(E.Disconnected,()=>{if(pc===room)stop('Звонок завершён')})
  room.on(E.AudioPlaybackStatusChanged,()=>{if(pc===room)$('play').hidden=room.canPlaybackAudio})
  status('Подключение к встрече…')
  await room.connect(message.url,message.token)
  if(pc!==room)return room.disconnect()
  status('Разрешите доступ к устройствам')
  try{
    await room.localParticipant.setMicrophoneEnabled(true,constraints('audioinput'))
    if(pc!==room)return room.disconnect()
    if(video)await room.localParticipant.setCameraEnabled(true,constraints('videoinput'))
  }catch{if(pc===room)stop('Проверьте доступ к микрофону и камере');return}
  if(pc!==room)return room.disconnect()
  document.querySelector('main section').hidden=true
  stage.hidden=$('levels').hidden=$('mic').hidden=$('cam').hidden=$('share').disabled=false
  meter()
  render()
}
$('share').hidden=!navigator.mediaDevices?.getDisplayMedia
for(const [id,action] of Object.entries({
  mic:p=>p.setMicrophoneEnabled(!p.isMicrophoneEnabled,constraints('audioinput')),
  cam:p=>p.setCameraEnabled(!p.isCameraEnabled,constraints('videoinput')),
  share:p=>p.setScreenShareEnabled(!p.isScreenShareEnabled,{audio:false})
})){
  $(id).onclick=async()=>{
    if(!pc)return
    $(id).disabled=true
    try{await action(pc.localParticipant);meter();render()}
    catch{alert(t(id==='share'?'Не удалось начать показ экрана':'Проверьте разрешения и доступность устройств.'))}
    finally{$(id).disabled=false}
  }
}
$('play').onclick=async()=>{await pc?.startAudio();$('play').hidden=true}
settings(async(next,previous)=>{
  if(!pc)return
  const self=pc.localParticipant
  if(next.audiooutput!==previous.audiooutput){
    for(const el of outputs.values())await el.setSinkId(next.audiooutput)
  }
  if(['noise','echo','audioinput'].some(k=>next[k]!==previous[k])){
    await self.getTrackPublication(Track.Source.Microphone)?.track?.restartTrack(constraints('audioinput',next,true))
    meter()
  }
  if(next.videoinput!==previous.videoinput && self.isCameraEnabled){
    await self.getTrackPublication(Track.Source.Camera)?.track?.restartTrack(constraints('videoinput',next,true))
  }
})

