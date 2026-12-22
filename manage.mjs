import {isIPv4} from 'node:net'
import { spawnSync } from 'node:child_process'
import { randomBytes } from 'node:crypto'
import { closeSync, existsSync, mkdirSync, openSync, readFileSync, renameSync, writeFileSync } from 'node:fs'
import { createInterface } from 'node:readline'
import { parseEnv } from 'node:util'
import { domainToASCII } from 'node:url'

export function site(input) {
  const host = input.trim().replace(/^https?:\/\//i,'').replace(/\/$/,'')
  if (/[/\\?#@:%,\s]/.test(host)) return
  const domain = domainToASCII(host).toLowerCase()
  if (domain === 'localhost') return domain
  if (domain.length > 253 || !/\.[a-z][a-z0-9-]+$/.test(domain)) return
  if (domain.split('.').every(s=>/^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/.test(s))) return domain
}

function run(command,args,options={}) {
  const result=spawnSync(command,args,{stdio:'inherit',...options})
  if(result.error) throw result.error
  if(result.status!==0) throw Error('Команда завершилась с ошибкой — '+command+' '+args.join(' '))
  return result.stdout?.toString().trim()
}

export function acmeContact(value=''){
  const address=value.trim().replace(/^email[ \t]+/i,'')
  if(!address || address==='-')return ''
  if(/^[a-z0-9._+-]+@[a-z0-9.-]+\.[a-z]{2,}$/i.test(address))return 'email '+address
}

async function configure(source,env) {
  const lines=createInterface({input:process.stdin,crlfDelay:Infinity})
  const answers=lines[Symbol.asyncIterator]()
  async function ask(label,fallback,validate) {
    while(true){
      process.stdout.write(label+' ['+fallback+'] > ')
      const answer=await answers.next()
      if(answer.done) throw Error('Ввод прерван')
      const value=validate(answer.value.trim() || fallback)
      if(value!==undefined) return value
      console.log('Проверьте формат и повторите ввод.')
    }
  }
  try {
    const domain=await ask('Адрес сайта без порта и пути',env.DOMAIN||'localhost',site)
    let contact=''
    if(domain==='localhost') console.log('Локальный сертификат Caddy потребует доверия на устройстве.')
    else {
      console.log('Для публичного HTTPS направьте DNS на сервер и откройте TCP 80 и 443.')
      contact=await ask('Email для центра сертификации или - для пропуска',env.ACME_CONTACT?.replace(/^email /,'')||'-',acmeContact)
    }
    const rtc=await ask('Отдельный домен LiveKit',env.LIVEKIT_DOMAIN && env.DOMAIN===domain?env.LIVEKIT_DOMAIN:'rtc.'+domain,v=>{
      const name=site(v)
      if(name && name!==domain && name!=='localhost')return name
    })
    const ip=await ask('IPv4 сервера LiveKit для подключения клиентов',env.DOMAIN===domain && env.LIVEKIT_IP || (domain==='localhost'?'127.0.0.1':''),v=>isIPv4(v) && (domain==='localhost'||!v.startsWith('127.'))?v:undefined)
    const changes={DOMAIN:domain,ACME_CONTACT:contact,LIVEKIT_DOMAIN:rtc,LIVEKIT_IP:ip,
      LIVEKIT_KEY:env.LIVEKIT_KEY||'api'+randomBytes(12).toString('hex'),
      LIVEKIT_SECRET:env.LIVEKIT_SECRET||randomBytes(32).toString('hex')}
    console.log('LiveKit — откройте TCP 7881 и UDP 7882, 3478. Направьте DNS на '+ip)
    if(!env.POSTGRES_PASSWORD) changes.POSTGRES_PASSWORD=randomBytes(32).toString('hex')
    const rows=source.replace(/^ICE_SERVERS=.*$/gm,'').trimEnd().split(/\r?\n/)
    for(const [key,value] of Object.entries(changes)){
      const field=new RegExp('^\\s*(?:export\\s+)?'+key+'\\s*=')
      const index=rows.findLastIndex(line=>field.test(line))
      rows[index<0?rows.length:index]=key+'='+value
    }
    return rows.join('\n').trimStart()+'\n'
  } finally {lines.close()}
}

export async function manage(args,exec=run){
  const [mode,flag]=args
  if(!['install','update'].includes(mode)||args.length>2||(flag && (mode!=='update'||flag!=='--git')))
    throw Error('Использование — node manage.mjs install | update [--git]')
  const compose=(...args)=>exec('docker',['compose',...args])
  compose('version')
  exec('docker',['info','--format','{{.ServerVersion}}'])
  const source=existsSync('.env')?readFileSync('.env','utf8'):''
  const env=parseEnv(source)
  for(const name of ['DOMAIN','POSTGRES_PASSWORD','LIVEKIT_DOMAIN','LIVEKIT_IP','LIVEKIT_KEY','LIVEKIT_SECRET','ACME_CONTACT']){
    if(process.env[name]!==undefined) throw Error('Уберите переменную '+name+' из окружения, чтобы использовать настройки .env')
  }
  const migrate=mode==='update' && (!env.LIVEKIT_SECRET||!env.LIVEKIT_IP||!env.LIVEKIT_KEY||!env.LIVEKIT_DOMAIN)
  if(migrate && !env.POSTGRES_PASSWORD)throw Error('Сначала выполните install')
  const contact=acmeContact(env.ACME_CONTACT)
  const interactive=mode==='install'||migrate
  if(!interactive && contact===undefined)throw Error('Проверьте ACME_CONTACT в .env. Укажите почту или оставьте поле пустым.')
  if(interactive || contact!==(env.ACME_CONTACT??'')){
    const config=interactive?await configure(source,env):source.replace(
      /^([ \t]*(?:export[ \t]+)?ACME_CONTACT[ \t]*=)[^\r\n]*/gm,
      (_,prefix)=>prefix+contact)
    if(parseEnv(config).ACME_CONTACT!==acmeContact(parseEnv(config).ACME_CONTACT))throw Error('Не удалось исправить ACME_CONTACT')
    const temp='.env.'+process.pid+'.tmp'
    writeFileSync(temp,config,{mode:0o600,flag:'wx'})
    compose('--env-file',temp,'config','--quiet')
    if(source && source!==config){
      mkdirSync('backups',{recursive:true,mode:0o700})
      writeFileSync('backups/settings-'+Date.now()+'.env',source,{mode:0o600,flag:'wx'})
    }
    renameSync(temp,'.env')
  }
  if(mode==='update'){
    if(!env.POSTGRES_PASSWORD || !site(env.DOMAIN||'')) throw Error('Проверьте .env и выполните install')
    compose('config','--quiet')
    compose('up','-d','--no-recreate','--wait','db')
    mkdirSync('backups',{recursive:true,mode:0o700})
    const dump='backups/calls-'+Date.now()+'.dump'
    const fd=openSync(dump+'.partial','wx',0o600)
    try{
      exec('docker',['compose','exec','-T','db','pg_dump','-U','calls','-Fc','calls'],{stdio:['ignore',fd,'inherit']})
    }finally{closeSync(fd)}
    renameSync(dump+'.partial',dump)
    console.log('Копия базы — '+dump)
    if(flag) exec('git',['pull','--ff-only'])
    compose('config','--quiet')
    compose('pull','db','caddy','livekit')
  }
  compose('build','--pull','app')
  compose('run','--rm','--no-deps','caddy','caddy','validate','--config','/etc/caddy/Caddyfile')
  compose('up','-d','--wait','--wait-timeout','120')
  exec('docker',['compose','exec','-T','caddy','caddy','reload','--adapter','caddyfile','--config','-'],
    {stdio:['pipe','inherit','inherit'],input:readFileSync('Caddyfile')})
  console.log('Контейнеры запущены. Адрес — https://'+parseEnv(readFileSync('.env','utf8')).DOMAIN)
  console.log('Выпуск сертификата можно проверить командой docker compose logs caddy')
}
if(import.meta.main){
  process.chdir(import.meta.dirname)
  manage(process.argv.slice(2)).catch(error=>{console.error(error.message);process.exitCode=1})
}
