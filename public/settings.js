const $=id=>document.getElementById(id)
const english={
  'Встреча до 10 человек':'Meeting for up to 10 people','Загрузить фото':'Upload photo',
  'Выберите JPG, PNG или WebP до 5 МБ':'Choose JPG, PNG or WebP up to 5 MB',
  'Не удалось подключиться к LiveKit':'Could not connect to LiveKit',
  'Подключение к встрече…':'Joining the meeting…',
  'Зал ожидания':'Waiting room','Пароль встречи':'Meeting password','Ваше имя':'Your name',
  'Показать пароль':'Show password','Передайте отдельно от ссылки':'Send separately from the link',
  'Имя указано гостем и не проверено':'Guest name is self-reported and unverified',
  'Впустить':'Admit','Отклонить':'Decline','Закрыть для всех':'End for everyone','Выйти из звонка':'Leave call',
  'Вы ведущий · вход по одобрению':'Host · approval required','Вы ведущий · автоматический вход':'Host · automatic admission',
  'Ожидание ведущего':'Waiting for the host','Гость':'Guest','Вход отклонён':'Entry declined',
  'Неверный пароль или слишком много попыток':'Incorrect password or too many attempts',
  'Ведущий завершил звонок':'Host ended the call','Ввести имя и пароль встречи':'Enter your name and meeting password',
  'Закрыть звонок и отозвать ссылку?':'End the call and revoke the link?',
  'Вы':'You','Собеседник':'Other person','Проверка гарнитуры':'Headset check',
  'Уровень микрофона':'Microphone level','Записать 3 секунды':'Record 3 seconds',
  'Прослушать':'Listen','Тест наушников':'Test headphones',
  'Микрофон выключен':'Microphone off','Микрофон недоступен':'Microphone unavailable',
  'Скажите несколько слов…':'Say a few words…','Запрос доступа…':'Requesting access…',
  'Сигнал есть. Прослушайте запись.':'Signal detected. Listen to the recording.',
  'Сигнал слабый. Проверьте микрофон и громкость.':'Low signal. Check your microphone and input volume.',
  'Перегрузка. Уменьшите усиление микрофона.':'Clipping. Reduce microphone gain.',
  'Слышите два сигнала? Если нет, проверьте выход и громкость.':'Hear two tones? If not, check your output and volume.',
  'Проверка недоступна. Проверьте устройство и разрешения.':'Test unavailable. Check the device and permissions.',
  'Запись остаётся в браузере до закрытия настроек.':'Recording stays in this browser until settings close.',
  'Идёт звонок. Собеседник может слышать вас.':'Call in progress. The other person may hear you.',
  'Воспроизведение записи…':'Playing recording…',
  'Новая встреча':'New meeting','Вход во встречу':'Join meeting','Предпросмотр':'Preview','До 10 участников':'Up to 10 people',
  'Выберите, как вас увидят собеседники.':'Choose how you appear to others.','Аватар':'Avatar','Срок ссылки':'Link lifetime','Введите имя':'Enter your name',
  'Срок приглашения':'Invitation lifetime','5 минут':'5 minutes','15 минут':'15 minutes','30 минут':'30 minutes','1 час':'1 hour',
  'Для входа ':'Join within ','Время входа истекло':'Invitation expired','Пригласить':'Invite','Новая комната':'New room',
  'Скопировать ссылку':'Copy link','Скопировано':'Copied','Ссылка на звонок':'Call link',
  'Звонок на двоих':'One-to-one call','Отправьте ссылку собеседнику и выберите формат звонка.':'Share the link and choose how to join.',
  'Только голос':'Audio only','С видео':'With video','Включить звук собеседника':'Play audio',
  'Выключить микрофон':'Mute','Включить микрофон':'Unmute','Выключить камеру':'Camera off','Включить камеру':'Camera on',
  'Показать экран':'Share screen','Остановить показ':'Stop sharing','Завершить':'End call',
  'Настройки':'Settings','Язык':'Language','Микрофон':'Microphone','Наушники или динамики':'Headphones or speakers','Камера':'Camera',
  'Разрешить доступ к микрофону и камере':'Allow microphone and camera access',
  'Подавление шума':'Noise suppression','Подавление эха':'Echo cancellation','Отмена':'Cancel','Сохранить':'Save',
  'По умолчанию':'System default','Устройство':'Device','Выберите выход в настройках системы.':'Select audio output in system settings.',
  'Проверьте разрешения и доступность устройств.':'Check device permissions and availability.',
  'Приглашение истекло':'Invitation expired','Попросите новую ссылку или создайте свою комнату.':'Ask for a new link or create a room.',
  'Не удалось получить приглашение':'Invitation unavailable','Обновите страницу или откройте новую комнату.':'Refresh the page or create a room.',
  'Не удалось вернуть камеру':'Could not restore camera','Не удалось начать показ экрана':'Could not share screen',
  'На связи':'Connected','Нет соединения. Проверьте сеть или TURN.':'Connection failed. Check your network or TURN.',
  'Связь прервалась…':'Connection interrupted…','Звонок завершён':'Call ended','Собеседник вышел':'The other person left',
  'Можно дождаться возвращения.':'You can wait for them to return.','Разрешите доступ к устройствам':'Allow device access',
  'Ждём собеседника':'Waiting for the other person','Поделитесь ссылкой на эту комнату.':'Share your room link.',
  'Ошибка соединения':'Connection error','Комната занята':'Room full','Сервер недоступен':'Server unavailable',
  'Проверьте доступ к микрофону':'Check microphone access','Проверьте доступ к микрофону и камере':'Check microphone and camera access',
  'Вас пригласили на звонок. Выберите формат подключения.':'You were invited to a call. Choose how to join.',
  'Ссылка недействительна':'Invalid link'
}
const media=navigator.mediaDevices
const output=$('remote')
const kinds=['audioinput','audiooutput','videoinput']
let prefs={language:'ru',noise:true,echo:true}
try{Object.assign(prefs,JSON.parse(localStorage.getItem('volna')))}catch{}
const labels=new Map()
export const t=text=>document.documentElement.lang==='en'?english[text]??text:text
export function label(id,text){
  labels.set($(id),text)
  $(id).textContent=t(text)
}
function language(lang){
  document.documentElement.lang=lang
  for(const [element,text] of labels)element.textContent=t(text)
  $('nickname').placeholder=t('Введите имя')
  $('ttl').setAttribute('aria-label',t('Срок приглашения'))
}
for(const el of document.querySelectorAll('[data-i18n],title,strong,button,#ttl option,h1,p,#new,h2,label span,legend,summary,#secret small,#knock small')){
  if(!el.closest('#chat') && el.id!=='inbox')labels.set(el,el.textContent)
}
language(prefs.language)
export function constraints(kind,options=prefs,exact=false){
  const value=kind==='audioinput'?{noiseSuppression:options.noise,echoCancellation:options.echo}:{}
  if(options[kind])value.deviceId=exact?{exact:options[kind]}:{ideal:options[kind]}
  return value
}
export async function restoreOutput(){
  if(output.setSinkId && prefs.audiooutput){
    try{await output.setSinkId(prefs.audiooutput)}
    catch{await output.setSinkId('').catch(()=>{})}
  }
}
async function devices(values){
  const list=await media?.enumerateDevices().catch(()=>[]) || []
  for(const kind of kinds){
    const select=$(kind)
    select.replaceChildren(new Option(t('По умолчанию'),''))
    for(const d of list.filter(d=>d.kind===kind && d.deviceId && d.deviceId!=='default')){
      select.add(new Option(d.label || t('Устройство')+' '+select.length,d.deviceId))
    }
    select.value=values[kind]||''
    if(select.selectedIndex<0)select.selectedIndex=0
  }
  $('audiooutput').disabled=!output.setSinkId
  label('notice',output.setSinkId?'':'Выберите выход в настройках системы.')
}
const selected=()=>Object.fromEntries(kinds.map(k=>[k,$(k).value]))
export function settings(apply){
  const panel=$('panel')
  $('settings').onclick=async()=>{
    $('language').value=prefs.language
    for(const id of ['noise','echo'])$(id).checked=prefs[id]
    await devices(prefs)
    panel.showModal()
  }
  $('language').onchange=()=>{language($('language').value);devices(selected())}
  $('cancel').onclick=()=>panel.close()
  panel.onclose=()=>language(prefs.language)
  media?.addEventListener('devicechange',()=>{if(panel.open)devices(selected())})
  $('detect').onclick=async()=>{
    const tracks=[]
    try{
      for(const kind of ['audio','video']){
        try{tracks.push(...(await media.getUserMedia({[kind]:true})).getTracks())}catch{}
      }
      await devices(selected())
      if(!tracks.length)label('notice','Проверьте разрешения и доступность устройств.')
    }finally{tracks.forEach(track=>track.stop())}
  }
  $('preferences').onsubmit=async event=>{
    event.preventDefault()
    const next={...selected(),language:$('language').value,noise:$('noise').checked,echo:$('echo').checked}
    $('save').disabled=true
    const previous=output.sinkId
    try{
      if(output.setSinkId && previous!==next.audiooutput)await output.setSinkId(next.audiooutput)
      await apply(next,prefs)
      prefs=next
      try{localStorage.setItem('volna',JSON.stringify(prefs))}catch{}
      panel.close()
    }catch{
      if(output.setSinkId)await output.setSinkId(previous).catch(()=>{})
      label('notice','Проверьте разрешения и доступность устройств.')
    }finally{$('save').disabled=false}
  }
}
