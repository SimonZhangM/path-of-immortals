'use strict'
const { app, BrowserWindow, ipcMain, dialog, Menu, protocol, session, shell, net, clipboard } = require('electron')
const path = require('node:path')
const fs = require('node:fs')
const { Readable } = require('node:stream')
const { createHash } = require('node:crypto')
const { fileURLToPath, pathToFileURL } = require('node:url')
const { readFile, stat } = fs.promises
app.setName('XplorMD')
app.setAppUserModelId('XplorMD.Reader')
const isMD = file => /\.(md|markdown|mdown|mkd|mkdn)$/i.test(file)
const mime = { '.png':'png','.jpg':'jpeg','.jpeg':'jpeg','.webp':'webp','.gif':'gif','.avif':'avif','.svg':'svg+xml','.bmp':'bmp','.ico':'x-icon' }
const imageType = file => mime[path.extname(file).toLowerCase()]
const videoTypes = { '.mp4':'video/mp4', '.m4v':'video/mp4', '.webm':'video/webm' }
protocol.registerSchemesAsPrivileged([{scheme:'mdvideo', privileges:{stream:true}}])
const page = pathToFileURL(path.join(__dirname, 'index.html')).href
const example = path.resolve(__dirname, app.isPackaged ? '../../../..' : '../../..','docs','七系功法简明介绍.md')
let win, ready = false
const fromArgs = (args, cwd) => args.slice(1)
  .filter(s => !s.startsWith('-') && isMD(s)).map(s => path.resolve(cwd,s))
let initial = fromArgs(process.argv, process.cwd())

function localFile(raw, base) {
  if (!raw || typeof raw !== 'string') throw Error('链接为空')
  let value = raw
  if (base) {
    if (/^file:/i.test(value)) value = fileURLToPath(value)
    else {
      try { value = decodeURIComponent(value) } catch {}
      if (/^\/[a-z]:[\\/]/i.test(value)) value = value.slice(1)
    }
  }
  if (/^[\\/]{2}/.test(value) || /[\x00-\x1F]/.test(value) || value.replace(/^[a-z]:[\\/]/i, '').includes(':'))
    throw Error('仅支持本机文件')
  return path.resolve(base ? path.dirname(base) : process.cwd(),value)
}

function resolveDoc(raw,base) {
  const file = localFile(raw,base)
  if (!isMD(file)) throw Error('请选择 Markdown 文件')
  return file
}
async function loadDoc(raw) {
  const file = resolveDoc(raw)
  if (!(await stat(file)).isFile()) throw Error('目标不是文件')
  const bytes = await readFile(file)
  let text
  if (bytes[0] === 255 && bytes[1] === 254) text = new TextDecoder('utf-16le').decode(bytes)
  else if (bytes[0] === 254 && bytes[1] === 255) text = new TextDecoder('utf-16be').decode(bytes)
  else {
    try { text = new TextDecoder('utf-8', {fatal:true}).decode(bytes) }
    catch { text = new TextDecoder('gb18030').decode(bytes) }
  }
  return { file, text, digest:digest(bytes) }
}

const digest = bytes => createHash('sha256').update(bytes).digest('hex')
const watched = new Map()
function unwatch(file) {
  const key = file.toLowerCase()
  watched.get(key)?.stop()
  watched.delete(key)
}
function watchDoc(file, original) {
  file = resolveDoc(file)
  unwatch(file)
  // Watch the path, not an open handle. Editors often replace the whole file.
  let timer, sequence = 0, state = 'same'
  const check = async () => {
    const run = ++sequence
    let next
    try { next = digest(await readFile(file)) === original ? 'same' : 'changed' }
    catch { next = 'unavailable' }
    if (run !== sequence || next === state || !win || win.isDestroyed()) return
    state = next
    win.webContents.send('doc-change',file,original,state)
  }
  const schedule = () => {
    clearTimeout(timer)
    sequence++
    timer = setTimeout(check,500)
  }
  fs.watchFile(file,{interval:1000,persistent:false},schedule)
  const stop = () => {
    sequence++
    clearTimeout(timer)
    fs.unwatchFile(file,schedule)
  }
  watched.set(file.toLowerCase(),{file,original,stop})
  check()
}

function openedDoc(raw) {
  const entry=watched.get(resolveDoc(raw).toLowerCase())
  if (!entry) throw Error('该文档已关闭')
  return entry
}
async function renameDoc(raw,stem) {
  const entry=openedDoc(raw)
  const {file,original}=entry
  if (typeof stem!=='string' || !stem.trim() || stem!==stem.trim() ||
      /[<>:"/\\|?*\x00-\x1f]|\.$/.test(stem) ||
      /^(con|prn|aux|nul|com[1-9¹²³]|lpt[1-9¹²³]) *(?:\.|$)/i.test(stem))
    throw Error('请输入有效的 Windows 文件名')
  const name=stem+path.extname(file)
  if (name.length>255) throw Error('文件名过长')
  const target=path.join(path.dirname(file),name)
  if (target===file) return {file}
  if (!(await fs.promises.lstat(file)).isFile()) throw Error('仅支持重命名普通文件')
  if (digest(await readFile(file))!==original) throw Error('文件已变化，请先打开该标签并确认刷新')
  if (openedDoc(file)!==entry) throw Error('文档已切换，请重试')
  // Keep the extension and parent directory fixed. Never replace a sibling.
  if (target.toLowerCase()!==file.toLowerCase() &&
      (watched.has(target.toLowerCase()) || fs.lstatSync(target,{throwIfNoEntry:false})))
    throw Error('该文件名已存在，请换一个名称')
  fs.renameSync(file,target)
  unwatch(file)
  watchDoc(target,original)
  return {file:target}
}

// Chromium requests byte ranges for metadata and when seeking in a local video.
async function serveVideo(request) {
  try {
    const url = new URL(request.url)
    if (url.host !== 'local' || request.method !== 'GET') return new Response(null,{status:403})
    const doc = openedDoc(url.searchParams.get('from'))
    const file = localFile(url.searchParams.get('src'),doc.file)
    const type = videoTypes[path.extname(file).toLowerCase()]
    if (!type) return new Response(null,{status:415})
    const info = await stat(file)
    if (!info.isFile() || !info.size) return new Response(null,{status:404})
    const headers = {'Content-Type':type,'Accept-Ranges':'bytes','Cache-Control':'no-store'}
    const range = /^bytes=(\d*)-(\d*)$/i.exec(request.headers.get('range') || '')
    let start = 0
    let end = info.size-1
    if (range) {
      if (!range[1]) start = Math.max(0,info.size-Number(range[2]))
      else {
        start = Number(range[1])
        if (range[2]) end = Math.min(end,Number(range[2]))
      }
      if (start>end) return new Response(null,{status:416,headers:{'Content-Range':'bytes */'+info.size}})
      headers['Content-Range'] = 'bytes '+start+'-'+end+'/'+info.size
    }
    headers['Content-Length'] = String(end-start+1)
    const stream = fs.createReadStream(file,{start,end,signal:request.signal})
    return new Response(Readable.toWeb(stream),{status:range?206:200,headers})
  } catch {
    return new Response(null,{status:404})
  }
}

function register() {
  const allowFullscreen = (wc,permission) => permission==='fullscreen' && wc && wc===win?.webContents && wc.getURL()===page
  session.defaultSession.setPermissionRequestHandler((wc,permission,reply) => reply(!!allowFullscreen(wc,permission)))
  session.defaultSession.setPermissionCheckHandler((wc,permission) => !!allowFullscreen(wc,permission))
  protocol.handle('mdvideo',serveVideo)
  protocol.handle('mdimage', async req => {
    try {
      const u = new URL(req.url)
      if (u.host !== 'local') throw Error()
      const file = localFile(u.searchParams.get('src'),u.searchParams.get('from'))
      const kind = imageType(file)
      if (!kind) throw Error()
      const response = await net.fetch(pathToFileURL(file).href)
      return new Response(response.body, {status:response.status, headers:{
        'Content-Type':'image/'+kind,'Content-Security-Policy':"default-src 'none'; style-src 'unsafe-inline'; sandbox"
      }})
    } catch { return new Response('',{status:404}) }
  })
  const handle = (key,fn) => ipcMain.handle(key,async (e,...args) => {
    if (e.senderFrame !== win.webContents.mainFrame || e.senderFrame.url !== page) return
    try { return await fn(...args) }
    catch (err) {
      const messages = {ENOENT:'找不到文件，可能已移动或改名', EACCES:'没有访问权限', EPERM:'文件无法访问',EBUSY:'文件正在使用，请稍后重试'}
      return {error:messages[err.code] || err.message}
    }
  })
  handle('initial', () => {
    ready = true
    const files = initial
    initial = []
    return {files, example:fs.existsSync(example) ? example : null}
  })
  handle('choose', async () => {
    const result = await dialog.showOpenDialog(win,{title:'打开 Markdown 文档',properties:['openFile','multiSelections'],
      filters:[{name:'Markdown',extensions:['md','markdown','mdown','mkd','mkdn']}]})
    return result.filePaths
  })
  handle('resolve', resolveDoc)
  handle('read', loadDoc)
  handle('watch', watchDoc)
  handle('unwatch',unwatch)
  handle('rename',renameDoc)
  handle('copy-path',file=>{clipboard.writeText(openedDoc(file).file)})
  handle('browse', async href => {
    const url = new URL(href)
    if (['https:', 'http:'].includes(url.protocol)) await shell.openExternal(url.href)
  })
  handle('reveal', file => { if (isMD(file)) shell.showItemInFolder(localFile(file)) })
}

if (!app.requestSingleInstanceLock()) app.quit()
else {
  app.on('second-instance', (_e, args, cwd) => {
    const files = fromArgs(args,cwd)
    if (!ready) initial.push(...files)
    if (!win) return
    if (win.isMinimized()) win.restore()
    win.focus()
    if (files.length && ready) win.webContents.send('open-file', files)
  })
  app.whenReady().then(() => {
    register()
    Menu.setApplicationMenu(null)
    win = new BrowserWindow({
      title:'XplorMD',width:1480,height:950,minWidth:760,minHeight:540,show:false,
      icon:path.join(__dirname,'book.ico'), backgroundColor:'#fafbfc',
      webPreferences:{preload:path.join(__dirname,'bridge.cjs'),sandbox:true,contextIsolation:true,nodeIntegration:false,webviewTag:false}
    })
    win.webContents.setWindowOpenHandler(()=>({action:'deny'}))
    win.webContents.on('will-navigate',e=>e.preventDefault())
    win.webContents.on('will-attach-webview',e=>e.preventDefault())
    win.webContents.on('context-menu',(_e,p)=>{
      if (p.selectionText) Menu.buildFromTemplate([{label:'复制',role:'copy'}]).popup({window:win})
    })
    win.once('ready-to-show',()=>{win.maximize();win.show()})
    win.on('closed',()=>{
      for (const key of watched.keys()) unwatch(key)
      ready=false
      win=null
    })
    win.loadFile(path.join(__dirname,'index.html'))
  })
  app.on('window-all-closed',()=>app.quit())
}
