const $=id=>document.getElementById(id)
const tr=(ru,en)=>document.documentElement.lang==='en'?en:ru
let me='',channels=[],active=0,revision=0,loading=false
const dialog=$('chat')
const titles={
  inbox:['Чаты','Chats'],logout:['Выйти','Sign out'],signin:['Войти','Sign in'],signup:['Регистрация','Register'],
  loginLabel:['Логин · 3–32 символа: a–z, 0–9, _','Username · 3–32 characters: a–z, 0–9, _'],
  passLabel:['Пароль · 10–128 символов','Password · 10–128 characters'],
  guest:['Для звонка без регистрации закройте это окно.','Close this window to call as a guest.'],
  dm:['Личный чат','Direct message'],group:['Создать канал','Create channel'],
  add:['Добавить','Add'],send:['Отправить','Send'],older:['Ранее','Older messages']
}
function translate(){
  for(const [id,pair] of Object.entries(titles))$(id).textContent=tr(...pair)
  $('chatTitle').textContent=me?'@'+me:tr('Вход в чаты','Sign in to chat')
  $('member').placeholder=tr('Логин участника','Member username')
  $('message').placeholder=tr('Сообщение','Message')
  $('target').placeholder=$('kind').value==='direct'?tr('Логин','Username'):tr('Название','Channel name')
  $('dismiss').ariaLabel=tr('Закрыть','Close')
}
new MutationObserver(translate).observe(document.documentElement,{attributes:true,attributeFilter:['lang']})
translate()
$('kind').onchange=translate
function clear(){
  revision++
  me=''
  channels=[]
  active=0
  $('history').replaceChildren()
  $('threads').replaceChildren()
  $('members').textContent=''
  $('conversation').hidden=$('workspace').hidden=$('logout').hidden=true
  $('auth').hidden=false
  for(const form of dialog.querySelectorAll('form'))form.reset()
  translate()
}
async function api(action,data={}){
  const res=await fetch('/api/'+action,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)})
  if(!res.ok)throw res.status
  return res.json()
}
function error(code){
  if(code===401)clear()
  const errors={
    400:['Проверьте введённые данные','Check your input'],
    401:['Проверьте логин и пароль или войдите заново','Check credentials or sign in again'],
    403:['Нет доступа или участник уже добавлен','Access denied or already a member'],
    404:['Пользователь не найден','User not found'],
    409:['Логин уже занят','Username taken'],
    429:['Повторите через минуту','Try again in a minute']
  }
  $('problem').textContent=tr(...(errors[code]||['Нет связи с сервером','Server unavailable']))
}
function render(){
  $('threads').replaceChildren(...channels.map(channel=>{
    const button=document.createElement('button')
    button.textContent=channel.title?'# '+channel.title:'@'+channel.members.find(name=>name!==me)
    button.classList.toggle('current',channel.id===active)
    button.onclick=()=>select(channel.id)
    return button
  }))
  const current=channels.find(c=>c.id===active)
  $('conversation').hidden=!current
  if(!current)return
  $('members').textContent=current.members.map(name=>'@'+name).join(' · ')
  $('addMember').hidden=current.creator!==me
}
async function historyPage(older=false){
  if(!active)return
  const list=$('history'),version=revision
  const before=older?Number(list.firstChild?.dataset.id):undefined
  const {messages}=await api('history',{id:active,before})
  if(version!==revision || !dialog.open)return
  const bottom=list.scrollHeight-list.scrollTop-list.clientHeight<45
  const height=list.scrollHeight
  const last=Number(list.lastChild?.dataset.id||0)
  const nodes=messages.filter(m=>older||m.id>last).map(m=>{
    const item=document.createElement('article')
    item.dataset.id=m.id
    item.classList.toggle('mine',m.author===me)
    const line=document.createElement('small')
    line.textContent='@'+m.author+' · '+new Date(m.sent).toLocaleString(document.documentElement.lang,{dateStyle:'short',timeStyle:'short'})
    item.append(line,document.createTextNode(m.body))
    return item
  })
  if(older){
    if(Number(list.firstChild?.dataset.id)!==before)return
    list.prepend(...nodes)
    list.scrollTop+=list.scrollHeight-height
  }else{
    list.append(...nodes)
    if(bottom)list.scrollTop=list.scrollHeight
  }
  if(older||!last)$('older').hidden=messages.length<80
}
function select(id){
  revision++
  active=id
  $('problem').textContent=$('message').value=$('member').value=''
  $('history').replaceChildren()
  $('older').hidden=true
  render()
  historyPage().catch(error)
}
async function refresh(id){
  const version=revision
  const data=await api('list')
  if(version!==revision || !dialog.open)return
  if(me && me!==data.login)clear()
  me=data.login
  $('auth').hidden=true
  $('workspace').hidden=$('logout').hidden=false
  translate()
  if(JSON.stringify(channels)!==JSON.stringify(data.channels)){
    channels=data.channels
    render()
  }
  if(id || (!active && channels.length))select(id||channels[0].id)
  else await historyPage()
}
$('inbox').onclick=()=>{
  clear()
  $('problem').textContent=''
  dialog.showModal()
  refresh().catch(code=>{if(code!==401)error(code)})
}
$('dismiss').onclick=()=>dialog.close()
dialog.onclose=clear
$('older').onclick=()=>historyPage(true).catch(error)
$('logout').onclick=()=>api('logout').then(clear).catch(error)
function submit(id,fn){
  $(id).onsubmit=async e=>{
    e.preventDefault()
    if(loading)return
    loading=true
    $('problem').textContent=''
    try{await fn(e)}catch(code){error(code)}finally{loading=false}
  }
}
submit('auth',async e=>{
  await api(e.submitter===$('signup')?'register':'login',Object.fromEntries(new FormData($('auth'))))
  $('auth').reset()
  await refresh()
})
submit('openChat',async()=>{
  const value=$('target').value
  const {id}=await api($('kind').value,{login:value,title:value})
  $('target').value=''
  await refresh(id)
})
submit('addMember',async()=>{
  await api('add',{id:active,login:$('member').value})
  $('member').value=''
  await refresh()
})
submit('compose',async()=>{
  const body=$('message').value,id=active
  await api('send',{id,body})
  if(id!==active)return
  if($('message').value===body)$('message').value=''
  await historyPage()
  $('history').scrollTop=$('history').scrollHeight
})
let polling=false
setInterval(async()=>{
  if(!dialog.open || !me || loading || polling || document.hidden)return
  polling=true
  try{await refresh()}catch(code){error(code)}finally{polling=false}
},2500)
