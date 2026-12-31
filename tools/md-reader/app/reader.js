'use strict'
const byId = id => document.getElementById(id)
const pane = byId('scroll'), outline = byId('outline'), modal = byId('viewer')
let article = byId('article')
const icons = {
  copy:'M9 8h11v13H9ZM15 8V3H4v13h5',
  edit:'m4 16 12-12 4 4L8 20l-5 1ZM14 6l4 4',
  book:'M12 6Q7 2 2 5v14q5-3 10 1 5-4 10-1V5q-5-3-10 1v14',
  open:'M3 19V5h7l2 3h8v3M3 19l3-8h16l-3 8Z',
  star:'m12 2 3.1 6.4 7 1-5 5 1.2 7-6.3-3.3-6.3 3.3 1.2-7-5-5 7-1Z',
  clock:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 6v6l4 2',
  help:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M9 9a3 3 0 1 1 5 2l-2 2v1M12 17h.1',
  side:'M3 4h18v16H3ZM9 4v16', back:'M10 5l-7 7 7 7M3 12h18',next:'M14 5l7 7-7 7M21 12H3',
  down:'m6 9 6 6 6-6',up:'m6 15 6-6 6 6',minus:'M5 12h14',plus:'M5 12h14M12 5v14',
  reload:'M20 10a8 8 0 1 0-1 7M20 4v6h-6',search:'M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0m-2 5 6 6',
  moon:'M21 14A9 9 0 0 1 10 3a9 9 0 1 0 11 11Z',
  sun:'M16 12a4 4 0 1 1-8 0 4 4 0 1 1 8 0M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.5 1.5m11 11L19 19M5 19l1.5-1.5m11-11L19 5',
  full:'M3 9V3h6m6 0h6v6m0 6v6h-6m-6 0H3v-6',x:'M6 6l12 12M6 18 18 6',
  pin:'m13 3 8 8-2 2-2-1-5 5v3l-8-8h3l5-5-1-2ZM8 16l-6 6',
  doc:'M5 2h9l5 5v15H5ZM14 2v6h5M9 12h6m-6 4h6'
}
function icon(el,key) {
  el.innerHTML = '<svg aria-hidden="true" viewBox="0 0 24 24"><path d="'+icons[key]+'"/></svg>'
  if (el.title) el.setAttribute('aria-label',el.title)
}
document.querySelectorAll('[data-icon]').forEach(el=>icon(el,el.dataset.icon))
function make(tag,parent,cls='',text='') {
  const el=document.createElement(tag)
  el.className=cls
  el.textContent=text
  parent.append(el)
  return el
}
let timer
function notify(text) {
  const box=byId('toast')
  box.textContent=text
  box.hidden=false
  clearTimeout(timer)
  timer=setTimeout(()=>box.hidden=true,2800)
}
function loadPreferences() {
  let saved
  try { saved=JSON.parse(localStorage.getItem('reader-v1')) } catch {}
  const isPath=value=>typeof value==='string' && value.length>0
  const paths=list=>Array.isArray(list)?list.filter(isPath):[]
  const prefs={
    favorites:paths(saved?.favorites),recent:paths(saved?.recent).slice(0,25),
    closedAll:saved?.closedAll===true,
    last:isPath(saved?.last)?saved.last:'',positions:{},
    size:Number.isInteger(saved?.size) && saved.size>=12 && saved.size<=32?saved.size:18,
    dark:saved?.dark===true,collapsed:saved?.collapsed===true,pinned:saved?.pinned===true
  }
  for (const [file,y] of Object.entries(saved?.positions||{}))
    if (Number.isFinite(y) && y>=0) prefs.positions[file]=y
  return prefs
}
const prefs=loadPreferences()
const keyOf=file=>file.toLowerCase()
const basename=file=>file.split(/[\\/]/).pop()
const label=file=>basename(file).replace(/\.[^.]+$/,'')
const same=(a,b)=>keyOf(a)===keyOf(b)
const without=(files,file)=>files.filter(f=>!same(f,file))
let current='',history=[],cursor=-1,loadToken=0,saveTimer
const tabs=[],strip=byId('tabs'),star=byId('favorite')
const tabMenu=byId('tabMenu'),renameDialog=byId('renameDialog')
let selected=null,menuTab=null,renameTab=null
const findTab=file=>tabs.find(tab=>same(tab.file,file))
function persist() {
  try { localStorage.setItem('reader-v1',JSON.stringify(prefs)) }
  catch { notify('无法保存阅读偏好') }
}
function remember() {
  if (!selected) return
  selected.top=pane.scrollTop
  if (!current) return
  prefs.positions[keyOf(current)]=pane.scrollTop
  prefs.last=current
  prefs.closedAll=false
  persist()
}
window.addEventListener('beforeunload',remember)
function library() {
  for (const list of ['favorites','recent']) {
    const box=byId(list),fav=list==='favorites'
    box.replaceChildren()
    const files=prefs[list].filter(f=>fav||!prefs.favorites.some(g=>same(f,g)))
    if (!files.length) make('p',box,'note',fav?'点击文件名旁的星标收藏文档':'暂无其他文档')
    for (const file of files) {
      const row=make('div',box,'file'+(same(file,current)?' current':''))
      const btn=make('button',row)
      icon(btn,'doc')
      make('span',btn,'',label(file))
      btn.title=file
      btn.onclick=()=>openDoc(file)
      const del=make('button',row)
      del.title=fav?'取消收藏':'移出最近阅读'
      icon(del,'x')
      if (!fav) {
        // Suppress Windows auto-scroll on press, then open on a completed middle click.
        row.onmousedown=e=>{if (e.button===1) e.preventDefault()}
        row.onauxclick=e=>{
          if (e.button!==1 || del.contains(e.target)) return
          e.preventDefault()
          openDoc(file)
        }
      }
      del.onclick=()=>{
        prefs[list]=without(prefs[list],file)
        persist()
        library()
      }
    }
  }
  const starred=prefs.favorites.some(f=>same(f,current))
  star.classList.toggle('on',starred)
  star.title=(starred?'取消收藏':'收藏')+' · Ctrl+D'
  star.setAttribute('aria-label',star.title)
  star.setAttribute('aria-pressed',starred)
  star.hidden=star.disabled=byId('reload').disabled=!current
  renderTabs()
  document.title=(current?basename(current):'使用说明')+' — XplorMD'
  updateNavigation()
}
let tabDrag=null
function renderTabs() {
  finishTabDrag(false)
  const items=document.createDocumentFragment()
  for (const tab of tabs) {
    const isCurrent=tab===selected
    const item=make('div',items,isCurrent?'tab selected':'tab')
    item.classList.toggle('changed',tab.state!=='same')
    tab.item=item
    const btn=make('button',item,'tabName',basename(tab.file))
    btn.title=tab.file
    btn.setAttribute('role','tab')
    btn.setAttribute('aria-selected',isCurrent)
    btn.onclick=()=>openDoc(tab.file)
    item.onpointerdown=e=>{
      if (e.button!==0 || !e.isPrimary || tabs.length<2 || e.target.closest('.tabClose,#favorite')) return
      tabDrag={tab,id:e.pointerId,start:e.clientX,grab:e.clientX-item.getBoundingClientRect().left}
    }
    if (isCurrent) item.append(star)
    const close=make('button',item,'tabClose')
    close.title='关闭 '+basename(tab.file)
    icon(close,'x')
    close.onclick=()=>closeTab(tab)
    item.oncontextmenu=e=>{
      e.preventDefault()
      menuTab=tab
      tabMenu.showPopover()
      tabMenu.style.left=Math.max(6,Math.min(e.clientX,innerWidth-tabMenu.offsetWidth-6))+'px'
      tabMenu.style.top=(item.getBoundingClientRect().bottom+4)+'px'
      byId('copyPath').focus({preventScroll:true})
    }
  }
  if (!current) {
    items.append(star)
    if (!tabs.length) make('span',items,'tabPlaceholder','使用说明')
  }
  strip.replaceChildren(items)
  selected?.item?.scrollIntoView({block:'nearest',inline:'nearest'})
}
// Preview by moving the existing tab. Commit the reading order only on release.
function positionTab() {
  const d=tabDrag, item=d.tab.item
  const x=d.x-strip.getBoundingClientRect().left
  const edge=Math.min(32,strip.clientWidth/4)
  const speed=x<edge?-10:x>strip.clientWidth-edge?10:0
  if (speed!==d.speed) {
    clearInterval(d.scrollTimer)
    d.speed=speed
    if (speed) d.scrollTimer=setInterval(()=>{
      const before=strip.scrollLeft
      strip.scrollLeft+=speed
      if (before!==strip.scrollLeft) positionTab()
    },16)
  }
  const width=item.offsetWidth
  const left=Math.max(0,Math.min(strip.scrollWidth-width,strip.scrollLeft+x-d.grab))
  // Compare the leading edge with adjacent midpoints, including unequal tab widths.
  let next=item.nextElementSibling, prev=item.previousElementSibling
  while (next?.classList.contains('tab') && left+width>next.offsetLeft+next.offsetWidth/2) {
    next.after(item)
    next=item.nextElementSibling
  }
  while (prev && left<prev.offsetLeft+prev.offsetWidth/2) {
    prev.before(item)
    prev=item.previousElementSibling
  }
  item.style.transform='translateX('+(left-item.offsetLeft)+'px)'
}
function finishTabDrag(commit) {
  const d=tabDrag
  tabDrag=null
  if (!d?.active) return
  clearInterval(d.scrollTimer)
  const item=d.tab.item
  item.style.transform=''
  item.classList.remove('dragging')
  strip.classList.remove('sorting')
  if (strip.hasPointerCapture(d.id)) strip.releasePointerCapture(d.id)
  const from=tabs.indexOf(d.tab)
  if (from<0) return
  if (!commit) {
    strip.insertBefore(item,d.next)
    strip.scrollLeft=d.scroll
    return
  }
  const to=Array.prototype.indexOf.call(strip.children,item)
  tabs.splice(from,1)
  tabs.splice(to,0,d.tab)
  item.scrollIntoView({block:'nearest',inline:'nearest'})
}
window.addEventListener('pointermove',e=>{
  const d=tabDrag
  if (!d || d.id!==e.pointerId) return
  if (!(e.buttons&1)) return finishTabDrag(false)
  if (!d.active) {
    if (Math.abs(e.clientX-d.start)<5) return
    // Capture on the strip so releasing a drag cannot click a tab or its controls.
    strip.setPointerCapture(d.id)
    d.active=true
    d.next=d.tab.item.nextElementSibling
    d.scroll=strip.scrollLeft
    strip.classList.add('sorting')
    d.tab.item.classList.add('dragging')
  }
  d.x=e.clientX
  positionTab()
})
window.addEventListener('pointerup',e=>{
  if (tabDrag?.id===e.pointerId) finishTabDrag(true)
})
window.addEventListener('pointercancel',e=>{
  if (tabDrag?.id===e.pointerId) finishTabDrag(false)
})
strip.addEventListener('lostpointercapture',e=>{
  if (e.target===strip && tabDrag?.id===e.pointerId) finishTabDrag(false)
})
window.addEventListener('blur',()=>finishTabDrag(false))
strip.addEventListener('wheel',e=>{
  if (strip.scrollWidth>strip.clientWidth && !e.deltaX && !e.ctrlKey) {
    e.preventDefault()
    strip.scrollLeft+=e.deltaY
  }
},{passive:false})
function closeTab(tab) {
  const index=tabs.indexOf(tab)
  if (index<0) return
  remember()
  const wasActive=selected===tab
  if (menuTab===tab) menuTab=null
  if (renameTab===tab) renameTab=null
  tabs.splice(index,1)
  window.reader.unwatch(tab.file)
  const before=history.slice(0,cursor+1).filter(entry=>!same(entry.file,tab.file))
  history=history.filter(entry=>!same(entry.file,tab.file))
  cursor=before.length-1
  if (!tabs.length) {
    prefs.last=''
    prefs.closedAll=true
    persist()
  }
  if (!wasActive) {
    library()
    return
  }
  selected=null
  current=''
  const next=tabs[index]||tabs[index-1]
  const file=next?.file||''
  openDoc(file,history[cursor]?.file===file?{index:cursor}:{})
}
tabMenu.addEventListener('click',async e=>{
  const button=e.target.closest('button')
  const tab=menuTab
  if (!button || !tabs.includes(tab)) return
  tabMenu.hidePopover()
  if (button.id==='closeDoc') return closeTab(tab)
  if (button.id==='locate') return window.reader.reveal(tab.file)
  if (button.id==='copyPath') {
    const result=await window.reader.copyPath(tab.file)
    notify(result?.error||'已复制完整文件地址')
  }
  if (button.id==='rename') {
    renameTab=tab
    const name=basename(tab.file),dot=name.lastIndexOf('.')
    byId('oldPath').textContent=tab.file
    byId('fileStem').value=name.slice(0,dot)
    byId('fileExt').textContent=name.slice(dot)
    byId('renameError').textContent=''
    renameDialog.showModal()
    byId('fileStem').select()
  }
})
byId('cancelRename').onclick=()=>renameDialog.close()
renameDialog.oncancel=e=>{if (byId('saveRename').disabled) e.preventDefault()}
byId('renameForm').onsubmit=async e=>{
  e.preventDefault()
  const tab=renameTab,old=tab.file
  if (byId('saveRename').disabled || !tabs.includes(tab)) return
  byId('saveRename').disabled=byId('cancelRename').disabled=true
  try {
    const result=await window.reader.rename(old,byId('fileStem').value)
    if (result.error) {
      byId('renameError').textContent=result.error
      byId('fileStem').focus()
      return
    }
    const file=result.file
    tab.file=file
    if (selected===tab) current=file
    for (const list of ['recent','favorites']) {
      if (prefs[list].some(f=>same(f,old)))
        prefs[list]=prefs[list].filter(f=>same(f,old)||!same(f,file)).map(f=>same(f,old)?file:f)
    }
    for (const entry of history) if (same(entry.file,old)) entry.file=file
    if (same(prefs.last,old)) prefs.last=file
    const top=prefs.positions[keyOf(old)]
    delete prefs.positions[keyOf(old)]
    if (top!==undefined) prefs.positions[keyOf(file)]=top
    persist()
    renameDialog.close()
    library()
    notify('文件已重命名')
  } finally { byId('saveRename').disabled=byId('cancelRename').disabled=false }
}
function updateNavigation() {
  byId('back').disabled=cursor<1
  byId('forward').disabled=cursor>=history.length-1
}
byId('favorite').onclick=()=>{
  const filtered=without(prefs.favorites,current)
  prefs.favorites=filtered.length===prefs.favorites.length?[current,...filtered]:filtered
  persist()
  library()
}
byId('open').onclick=async()=>{
  const files=await window.reader.choose()
  if (files?.error) return notify(files.error)
  openFiles(files)
}
byId('reload').onclick=()=>openDoc(current,{reload:true})
byId('refresh').onclick=async()=>{
  byId('refresh').disabled=true
  try { await openDoc(current,{reload:true}) }
  finally { byId('refresh').disabled=false }
}
window.reader.onChange((file,digest,state)=>{
  const tab=findTab(file)
  if (!tab || tab.digest!==digest) return
  tab.state=state
  tab.item?.classList.toggle('changed',state!=='same')
  if (tab===selected) showUpdate(state)
})
function showUpdate(state) {
  byId('update').hidden=state==='same'
  byId('update').querySelector('span').textContent=state==='unavailable'?
    '暂时无法读取文件，已保留当前内容。':'文件已在外部修改，是否刷新？'
  byId('refresh').textContent=state==='unavailable'?'重试':'确认刷新'
}
byId('help').onclick=()=>openDoc('')
byId('back').onclick=()=>travel(-1)
byId('forward').onclick=()=>travel(1)
function travel(step) {
  const index=cursor+step, entry=history[index]
  if (entry) openDoc(entry.file,{index,top:entry.top})
}
const help=[
  '# XplorMD',
  '点击左上角的 **打开文件**，或将 Markdown 文件拖到窗口中。阅读器只读，不会更改原文。',
  '## 文档与目录',
  '点击顶部的星标，将文档加入左侧收藏。按住标签名左右拖动可调整顺序，按 Esc 取消拖动。按 Tab 循环向右切换，Shift + Tab 向左切换。下次启动会回到上次阅读的文件。',
  '右键点击标签可复制完整地址、在文件夹中显示、重命名或关闭文档。重命名会修改磁盘上的文件名，保留原扩展名。关闭标签不会删除文件。',
  '文档被其他程序修改时，当前页面会保留，点击下方的「确认刷新」后才会更新。',
  '把鼠标移到右侧短线上可展开章节目录。点击标题前的箭头可收起或展开子标题，点击标题文字跳转。目录顶部可全部收起、全部展开或用图钉固定目录。正文中的章节链接、相对路径或本地绝对路径的 Markdown 链接都能在这里打开。',
  '## 宽表、插图与视频',
  '表格会利用可见宽度。超宽时可横向滚动，或将鼠标移到表格上，点击右上角的「展开表格」查看大表。点击本地插图可查看原图。网络图片默认不加载。',
  '点击本地 MP4、M4V 或 WebM 链接可在阅读器中播放视频。按 Esc 退出全屏或关闭预览。',
  '## 常用快捷键',
  '| 操作 | 快捷键 |\n| --- | --- |\n| 打开文档 / 重新读取 | Ctrl + O / Ctrl + R |\n| 收藏或取消 | Ctrl + D |\n| 显示或隐藏左侧栏 | Ctrl + B |\n| 后退 / 前进 | Alt + ← / Alt + → |\n| 查找 / 下一处 / 上一处 | Ctrl + F / Enter / Shift + Enter |\n| 调整字号 / 还原 | Ctrl + 加减号 / Ctrl + 0 |\n| 全屏阅读 / 退出 | F11 / Esc |'
].join('\n\n')

// Retain targets outside the DOM. No document-supplied URL is used for navigation.
const links=new WeakMap()
const textColors=new WeakMap()
const tooltipPanels=new WeakSet()
let anchors=new Map(), headings=[], tables=[],active=-1
// Restore individual validated properties only. Never allow raw style attributes.
function imageDimension(img,key) {
  const value=(img.style[key]||img.getAttribute(key)||'').trim()
  const match=/^(\d+(?:\.\d+)?|\.\d+)(px|%)?$/i.exec(value)
  return match && Number(match[1])>0 ? match[1]+(match[2]||'px') : ''
}
DOMPurify.addHook('beforeSanitizeAttributes',node=>{
  if (node.nodeType!==Node.ELEMENT_NODE) return
  const tag=node.nodeName
  if (tag==='DIV' && node.classList.contains('item-tooltip')) tooltipPanels.add(node)
  if (node.hasAttribute('style') || tag==='FONT') {
    const color=(node.style?.color || (tag==='FONT' && node.getAttribute('color')) || '').trim()
    if (/^(?:#[\da-f]{3,8}|[a-z]+|(?:rgb|hsl)a?\([\d\s.,%+\/-]+\))$/i.test(color) && CSS.supports('color',color))
      textColors.set(node,color)
  }
  if (tag==='A'||tag==='IMG'||node.id) {
    const info={href:node.getAttribute('href'),src:node.getAttribute('src'),id:node.id||node.getAttribute('name')}
    if (tag==='IMG') {
      info.width=imageDimension(node,'width')
      info.height=imageDimension(node,'height')
    }
    links.set(node,info)
  }
  for (const attr of ['id','name','href','src','srcset']) node.removeAttribute(attr)
})
DOMPurify.addHook('afterSanitizeAttributes',node=>{
  if (tooltipPanels.has(node)) node.classList.add('item-tooltip')
  const color=textColors.get(node)
  if (color) node.style.color=color
})
// Relax Chinese punctuation boundaries only in Marked's delimiter scan.
// The source, code spans and escaped asterisks keep their original text.
const markdown=new marked.Marked({
  gfm:true,
  hooks:{
    emStrongMask(mask) {
      return mask.replace(/[：，。！？、；）》」』】”’〉…—](?=\*\*[\p{L}\p{N}])|[:!?;)](?=\*\*\p{Script=Han})/gu,'字')
    }
  },
  tokenizer:{
    emStrong(src,mask,previous) {
      if (/^\*\*[“‘《（【「『〈]/.test(src) && /\p{Script=Han}/u.test(previous))
        return marked.Tokenizer.prototype.emStrong.call(this,src,mask,'')
      return false
    }
  }
})
function render(text,file) {
  const html=markdown.parse(text)
  const fragment=DOMPurify.sanitize(html,{
    RETURN_DOM_FRAGMENT:true,ALLOW_DATA_ATTR:false,
    ALLOWED_TAGS:'a img h1 h2 h3 h4 h5 h6 p br hr em strong blockquote ul ol li pre code del s sup sub b i kbd mark small u table thead tbody tfoot caption tr td th input details summary div span font dl dt dd ins abbr wbr'.split(' '),
    ALLOWED_ATTR:'alt title align colspan rowspan start checked type open'.split(' ')
  })
  for (const el of fragment.querySelectorAll('input')) {
    if (el.type!=='checkbox') el.remove()
    else el.disabled=true
  }
  for (const a of fragment.querySelectorAll('a')) {
    const url=links.get(a)?.href
    if (url) { a.href='#'; a.title ||= url }
  }
  for (const img of fragment.querySelectorAll('img')) {
    const {src:url,width,height}=links.get(img)||{}
    if (width) img.style.width=width
    if (height) img.style.height=height
    img.onerror=()=>{img.classList.add('broken');img.alt ||= '图片未加载'}
    if (!url || /^(https?:|\/\/)/i.test(url)) img.onerror()
    else if (/^data:image\//i.test(url)) img.src=url
    else img.src=localImageUrl(file,url)
  }
  return fragment
}
function slug(str) {
  return str.trim().toLowerCase().replace(/[^\p{L}\p{M}\p{N}_\s-]/gu,'').replace(/\s/g,'-')
}
function decode(s) {try{return decodeURIComponent(s)}catch{return s}}
const foldAll=byId('foldAll')
let highlighted=null
function indexSections() {
  anchors=new Map()
  const headingIds=new Map()
  const all=[...article.querySelectorAll('h1,h2,h3,h4,h5,h6')]
  for (const el of article.querySelectorAll('*')) {
    const id=links.get(el)?.id
    if (id) anchors.set(id,el)
  }
  for (const h of all) {
    const key=slug(h.textContent)
    let unique=key,n=0
    while (anchors.has(unique) && anchors.get(unique)!==h) unique=key+'-'+(++n)
    anchors.set(unique,h)
    headingIds.set(h,unique)
    if (!anchors.has(h.textContent)) anchors.set(h.textContent,h)
  }
  const skip=all.length>1 && all[0].tagName==='H1' && !all.slice(1).some(el=>el.tagName==='H1')
  const sections=skip?all.slice(1):all
  const base=sections.reduce((v,h)=>Math.min(v,+h.tagName[1]),6)
  active=-1
  highlighted=null
  byId('headings').replaceChildren()
  byId('ticks').replaceChildren()
  outline.hidden=!sections.length
  const parents=[]
  const folded=selected.folded??=new Set()
  headings=sections.map((h,index)=>{
    const depth=+h.tagName[1]-base
    while (parents.length && parents.at(-1).depth>=depth) parents.pop()
    const id=headingIds.get(h)
    const row=make('div',byId('headings'),'headingRow')
    row.style.paddingLeft=(parents.length*18)+'px'
    let toggle
    if (sections[index+1] && +sections[index+1].tagName[1]>+h.tagName[1]) {
      toggle=make('button',row,'headingFold')
      icon(toggle,'down')
      toggle.onclick=()=>{
        if (folded.has(id)) folded.delete(id)
        else folded.add(id)
        updateOutline()
      }
    }
    const btn=make('button',row,'headingLink',h.textContent.trim()||'无标题')
    btn.onclick=()=>jump(h)
    const tick=make('span',byId('ticks'))
    tick.style.width=Math.max(7,19-depth*3)+'px'
    const entry={h,btn,tick,id,row,toggle,depth,parent:parents.at(-1)}
    parents.push(entry)
    return entry
  })
  foldAll.hidden=!headings.some(item=>item.toggle)
  updateOutline()
}
foldAll.onclick=()=>{
  const folded=selected.folded
  const collapse=headings.some(item=>item.toggle&&!folded.has(item.id))
  folded.clear()
  if (collapse) for (const item of headings) if (item.toggle) folded.add(item.id)
  updateOutline()
  revealSection()
}
function updateOutline() {
  const folded=selected.folded
  let expanded=false
  for (const item of headings) {
    const {parent,toggle,id}=item
    const hidden=parent && (parent.row.hidden || folded.has(parent.id))
    item.row.hidden=item.tick.hidden=!!hidden
    item.visible=hidden?parent.visible:item
    if (!toggle) continue
    const open=!folded.has(id)
    expanded ||= open
    toggle.setAttribute('aria-expanded',open)
    toggle.title=(open?'收起':'展开')+'「'+item.btn.textContent+'」的子标题'
    toggle.setAttribute('aria-label',toggle.title)
  }
  foldAll.textContent=expanded?'全部收起':'全部展开'
  highlightSection()
}
// Track the actual heading for reading progress, but mark its visible ancestor in the outline.
function highlightSection() {
  const next=headings[active]?.visible
  if (highlighted===next) return
  for (const entry of [highlighted,next]) {
    if (!entry) continue
    entry.btn.classList.toggle('active',entry===next)
    entry.btn.setAttribute('aria-current',entry===next?'location':'false')
    entry.tick.classList.toggle('active',entry===next)
  }
  highlighted=next
}
function jump(h) {
  if (!h) return notify('未找到对应章节')
  ++loadToken
  history[cursor].top=pane.scrollTop
  history.splice(++cursor,Infinity,{file:current,top:0})
  updateNavigation()
  focusTarget(h)
}
function revealParents(el) {
  for (let p=el.parentElement;p&&p!==article;p=p.parentElement)
    if (p.tagName==='DETAILS' && !p.open) p.open=true
}
function focusTarget(h) {
  revealParents(h)
  h.scrollIntoView({block:'start'})
  pane.focus({preventScroll:true})
  progress()
}
function anchor(hash) {
  const id=decode(hash)
  return anchors.get(id)||anchors.get(slug(id))||[...anchors].find(([k])=>k.replace(/-+/g,'-')===slug(id).replace(/-+/g,'-'))?.[1]
}
// Keep a visible paragraph or table row in place even if earlier sections grow.
function readingSpot() {
  if (!pane.scrollTop) return null
  const section=headings[active]
  const edge=pane.getBoundingClientRect().top
  const block=document.elementFromPoint(pane.getBoundingClientRect().left+article.clientWidth*.15,edge+60)
    ?.closest('tr,p,li,pre,h1,h2,h3,h4,h5,h6')
  return {
    id:section?.id,offset:pane.scrollTop-(section?.y||0),
    tag:block?.tagName,text:block?.textContent,top:block?.getBoundingClientRect().top-edge
  }
}
function restoreSpot(spot) {
  if (!spot) return
  const index=headings.findIndex(h=>h.id===spot.id)
  if (index>=0) pane.scrollTop=headings[index].y+spot.offset
  if (!spot.text) return
  const blocks=[...article.getElementsByTagName(spot.tag)].filter(b=>b.textContent===spot.text)
  const edge=pane.getBoundingClientRect().top
  const diffs=blocks.map(b=>b.getBoundingClientRect().top-edge-spot.top)
  if (diffs.length) pane.scrollTop+=diffs.reduce((a,b)=>Math.abs(a)<Math.abs(b)?a:b)
}
// Keep the displayed revision during local navigation, including while a
// replacement on disk is waiting for the reader's confirmation.
function navigateWithin(opts) {
  if (opts.index!==undefined) {
    history[cursor].top=pane.scrollTop
    cursor=opts.index
    pane.scrollTop=opts.top
    updateNavigation()
    progress()
  } else if (opts.base) {
    jump(opts.hash?anchor(opts.hash):article)
  }
  pane.focus({preventScroll:true})
  return true
}
async function openDoc(file,opts={}) {
  const token=++loadToken
  let tab
  try {
    if (opts.base) {
      file=await window.reader.resolve(file,opts.base)
      if (token!==loadToken) return
      if (file.error) {notify(file.error);return false}
    }
    if (selected && !opts.reload && same(file,current)) return navigateWithin(opts)
    tab=findTab(file)
    if (!tab || opts.reload) {
      const doc=file?await window.reader.read(file):{file:'',text:help}
      if (token!==loadToken) return
      if (doc.error) {notify(doc.error);return false}
      const page=document.createElement('article')
      page.id='article'
      page.append(render(doc.text,doc.file))
      if (!tab) {
        tab={file:doc.file,top:prefs.positions[keyOf(doc.file)]||0}
        if (doc.file) tabs.push(tab)
      }
      Object.assign(tab,{page,digest:doc.digest,state:'same',views:null})
      if (doc.file) window.reader.watch(doc.file,doc.digest)
    }
  } catch (err) {notify('无法打开文档 · '+err.message);return false}
  const spot=opts.reload?readingSpot():null
  if (tabMenu.matches(':popover-open')) tabMenu.hidePopover()
  if (imageViewer.open) imageViewer.close()
  if (modal.open) modal.close()
  closeSearch()
  remember()
  if (selected && selected!==tab) {
    selected.scrolls=[]
    for (const el of article.querySelectorAll('.tableview.wide, pre')) {
      if (el.scrollTop || el.scrollLeft) selected.scrolls.push([el,el.scrollLeft,el.scrollTop])
    }
  }
  if (selected && cursor>=0) history[cursor].top=pane.scrollTop
  selected=tab
  current=tab.file
  showUpdate(tab.state)
  if (opts.index!==undefined) cursor=opts.index
  else if (!opts.reload) history.splice(++cursor,Infinity,{file:current,top:0})
  if (current) {
    prefs.recent=[current,...without(prefs.recent,current)].slice(0,25)
    for (const k of Object.keys(prefs.positions))
      if (!findTab(k) && ![...prefs.recent,...prefs.favorites].some(f=>keyOf(f)===k)) delete prefs.positions[k]
  }
  // Keep inactive documents detached, preserving their exact version and folded sections.
  resizeObserver.disconnect()
  article.replaceWith(tab.page)
  article=tab.page
  resizeObserver.observe(article)
  searchIndex=null
  library()
  indexSections()
  if (tab.views) tables=tab.views
  else {
    prepareTables()
    tab.views=tables
  }
  layout()
  for (const [el,x,y] of tab.scrolls||[]) el.scrollTo(x,y)
  tab.scrolls=null
  pane.scrollTop=opts.top??(opts.hash?0:tab.top)
  restoreSpot(spot)
  if (opts.hash) {
    const h=anchor(opts.hash)
    if (h) focusTarget(h)
    else notify('已打开文档，未找到对应章节')
  }
  pane.focus({preventScroll:true})
  progress()
  remember()
  return true
}
function follow(href) {
  if (/^https?:\/\//i.test(href)) return window.reader.browse(href)
  const cut=href.indexOf('#')
  const file=(cut<0?href:href.slice(0,cut)).split('?')[0]
  const hash=cut<0?'':href.slice(cut+1)
  if (!file) return jump(hash?anchor(hash):article)
  if (!/\.(md|markdown|mdown|mkd|mkdn)$/i.test(decode(file))) return notify('支持本地 Markdown、图片、视频和网页链接')
  openDoc(file,{base:current,hash,top:0})
}

function prepareTables() {
  tables=[...article.querySelectorAll('table')].map(table=>{
    const box=document.createElement('div')
    box.className='tablebox'
    table.replaceWith(box)
    const view=make('div',box,'tableview')
    view.append(table)
    const expand=make('button',box,'enlarge','展开表格')
    expand.onclick=()=>showTable(table)
    const rows=[...table.rows].slice(0,40)
    let min=0
    if (!rows.some(r=>[...r.cells].some(c=>c.colSpan>1||c.rowSpan>1))) {
      for (const cell of rows[0]?.cells||[]) {
        const widths=rows.map(r=>[...(r.cells[cell.cellIndex]?.textContent||'').trim()].reduce((n,c)=>n+(c.charCodeAt(0)<128 ? .56 : 1),0))
        const width=Math.ceil(Math.max(4,Math.min(10,widths[0]+2),Math.min(14,Math.max(...widths)+2)))
        cell.style.setProperty('--col',width+'em')
        min+=width
      }
    }
    table.style.setProperty('--minimum',min+'em')
    return view
  })
}
function showTable(el) {
  const copy=el.cloneNode(true)
  const originals=[...el.querySelectorAll('a')]
  copy.querySelectorAll('a').forEach((a,i)=>links.set(a,links.get(originals[i])))
  byId('zoom').replaceChildren(copy)
  byId('caption').textContent='表格'
  modal.showModal()
  byId('zoom').scrollTo(0,0)
}
byId('exit').onclick=()=>modal.close()
modal.onclose=()=>byId('zoom').replaceChildren()
const imageViewer=byId('imageViewer'), imagePreview=byId('imagePreview')
function localImageUrl(file,src) {
  return 'mdimage://local/?'+new URLSearchParams({from:file,src})
}
// Keep an expanded table and its scroll position underneath the image.
function previewImage(thumb,path) {
  const img=new Image()
  img.alt=thumb?.alt || (path && decode(path.split(/[\\/]/).pop())) || '插图'
  byId('imageCaption').textContent=img.alt
  img.onerror=()=>{
    if (img.parentNode!==imagePreview) return
    if (thumb?.src && img.src!==thumb.src) img.src=thumb.src
    else imagePreview.textContent='图片未加载，请检查文件路径。'
  }
  img.src=path?localImageUrl(current,path):thumb.src
  imagePreview.replaceChildren(img)
  imageViewer.showModal()
  imagePreview.scrollTo(0,0)
}
function previewVideo(path,title) {
  const video=document.createElement('video')
  video.controls=true
  video.autoplay=true
  video.playsInline=true
  video.src='mdvideo://local/?'+new URLSearchParams({from:current,src:path})
  video.onerror=()=>{
    if (video.parentNode!==imagePreview) return
    imagePreview.textContent='视频无法播放，请检查文件路径或视频编码。'
  }
  byId('imageCaption').textContent=title || basename(decode(path))
  imagePreview.replaceChildren(video)
  imageViewer.showModal()
  video.focus({preventScroll:true})
}
byId('closeImage').onclick=()=>imageViewer.close()
imagePreview.onclick=e=>{
  if (!e.target.closest('video')) imageViewer.close()
}
imageViewer.onclose=()=>{
  if (imageViewer.open) return
  const video=imagePreview.querySelector('video')
  if (video) {
    video.pause()
    video.removeAttribute('src')
    video.load()
  }
  imagePreview.replaceChildren()
}
function contentClick(e) {
  const link=e.target.closest('a')
  const url=links.get(link)?.href
  const img=e.target.closest('img:not(.broken)')
  const path=url?.split('#',1)[0]
  const localPath=path && !/^(?:https?:|[\\/]{2})/i.test(path) ? decode(path) : ''
  if (/\.(?:mp4|m4v|webm)$/i.test(localPath)) {
    e.preventDefault()
    previewVideo(path,link.textContent.trim())
    return
  }
  const imageLink=/\.(?:png|jpe?g|webp|gif|avif|bmp|svg|ico)$/i.test(localPath)
  if (imageLink || (img && !url)) {
    e.preventDefault()
    previewImage(img,imageLink?path:null)
    return
  }
  if (link) {
    e.preventDefault()
    if (url) { if (modal.open) modal.close();follow(url) }
  }
}
pane.onclick=byId('zoom').onclick=contentClick
function layout() {
  const wide=tables.map(v=>v.scrollWidth>v.clientWidth+1)
  tables.forEach((v,i)=>v.classList.toggle('wide',wide[i]))
  const origin=pane.getBoundingClientRect().top-pane.scrollTop
  for (const item of headings)
    item.y=item.h.closest('details:not([open])')?null:item.h.getBoundingClientRect().top-origin
  progress()
}
const resizeObserver=new ResizeObserver(layout)
function revealSection() {
  const btn=highlighted?.btn
  if (!btn) return
  const box=byId('headings'),offset=btn.offsetTop
  if (offset<box.scrollTop || offset+btn.offsetHeight>box.scrollTop+box.clientHeight)
    box.scrollTop=offset-box.clientHeight*.32
}
function progress() {
  const y=pane.scrollTop,max=pane.scrollHeight-pane.clientHeight
  byId('track').firstElementChild.style.transform='scaleX('+(max?y/max:1)+')'
  if (!headings.length) return
  const bottom=max>0 && y>=max-1
  let i=headings.findLastIndex(item=>item.y!==null && (bottom || item.y<=y+52))
  if (i<0) i=headings.findIndex(item=>item.y!==null)
  if (active===i) return
  active=i
  highlightSection()
  if (prefs.pinned || outline.classList.contains('show')) revealSection()
}
pane.addEventListener('scroll',()=>{
  progress()
  clearTimeout(saveTimer)
  saveTimer=setTimeout(remember,250)
})
let leaveTimer
function showOutline() {
  clearTimeout(leaveTimer)
  outline.classList.add('show')
  revealSection()
}
outline.onmouseenter=showOutline
outline.onmouseleave=()=>{leaveTimer=setTimeout(()=>outline.classList.remove('show'),140)}
byId('ticks').onclick=showOutline
byId('pin').onclick=()=>{
  prefs.pinned=!prefs.pinned
  applySettings()
  if (!prefs.pinned) outline.classList.remove('show')
}
function applySettings() {
  byId('library').hidden=prefs.collapsed
  outline.classList.toggle('pinned',prefs.pinned)
  byId('pin').title=prefs.pinned?'取消固定':'固定目录'
  byId('pin').setAttribute('aria-pressed',prefs.pinned)
  document.documentElement.classList.toggle('dark',prefs.dark)
  document.documentElement.style.setProperty('--font',prefs.size+'px')
  byId('size').textContent=prefs.size+' px'
  icon(byId('theme'),prefs.dark?'sun':'moon')
  persist()
}
function resizeText(delta) {
  prefs.size=delta?Math.min(32,Math.max(12,prefs.size+delta)):18
  applySettings()
}
byId('sidebar').onclick=()=>{prefs.collapsed=!prefs.collapsed;applySettings()}
byId('theme').onclick=()=>{prefs.dark=!prefs.dark;applySettings()}
byId('bigger').onclick=()=>resizeText(1)
byId('smaller').onclick=()=>resizeText(-1)
byId('size').onclick=()=>resizeText(0)
byId('full').onclick=()=>document.fullscreenElement?document.exitFullscreen():document.documentElement.requestFullscreen()
const query=byId('query')
let matches=[],match=-1,searchIndex=null
// Inline formatting can split one visible phrase into several text nodes.
// A paragraph, line break or table cell must still end the searchable run.
function indexText() {
  const runs=[]
  let run
  function visit(node) {
    if (node.nodeType===Node.TEXT_NODE) {
      if (!node.length) return
      if (!run) {
        run={text:'',parts:[]}
        runs.push(run)
      }
      run.parts.push({node,start:run.text.length})
      run.text+=node.data
      return
    }
    if (node.nodeType!==Node.ELEMENT_NODE) return
    const inline=node.matches('a,em,strong,code,del,s,sup,sub,b,i,kbd,mark,small,u,span,font,ins,abbr,wbr')
    if (!inline) run=null
    if (node.tagName!=='BUTTON') for (const child of node.childNodes) visit(child)
    if (!inline) run=null
  }
  visit(article)
  return runs
}
function closeSearch() {
  byId('search').hidden=true
  CSS.highlights.clear()
  matches=[]
  match=-1
  query.value=''
  byId('count').textContent=''
}
function selectResult(step) {
  if (!matches.length) {byId('count').textContent=query.value?'无结果':'';return}
  match=(match+step+matches.length)%matches.length
  const range=matches[match]
  CSS.highlights.set('chosen',new Highlight(range))
  byId('count').textContent=(match+1)+' / '+matches.length
  const target=range.startContainer.parentElement
  revealParents(target)
  target.scrollIntoView({block:'nearest',inline:'nearest'})
  const pos=range.getBoundingClientRect(),box=pane.getBoundingClientRect()
  if (pos.top<box.top+65 || pos.bottom>box.bottom-15) pane.scrollTop+=pos.top-box.top-pane.clientHeight*.35
}
function search() {
  matches=[]
  match=-1
  CSS.highlights.clear()
  const term=query.value
  if (term) {
    searchIndex??=indexText()
    const pattern=new RegExp(RegExp.escape(term),'giu')
    const highlight=new Highlight()
    for (const {text,parts} of searchIndex) {
      let i=0,hit
      while ((hit=pattern.exec(text))!==null) {
        const range=new Range()
        while (parts[i+1]?.start<=hit.index) i++
        range.setStart(parts[i].node,hit.index-parts[i].start)
        while (parts[i+1]?.start<pattern.lastIndex) i++
        range.setEnd(parts[i].node,pattern.lastIndex-parts[i].start)
        matches.push(range)
        highlight.add(range)
      }
    }
    CSS.highlights.set('matches',highlight)
  }
  selectResult(1)
}
byId('find').onclick=()=>{byId('search').hidden=false;query.focus();query.select();search()}
byId('close').onclick=()=>{closeSearch();pane.focus()}
byId('prev').onclick=()=>selectResult(-1)
byId('next').onclick=()=>selectResult(1)
query.oninput=search
window.addEventListener('keydown',e=>{
  if (tabDrag?.active && e.key==='Escape') {
    e.preventDefault()
    finishTabDrag(false)
    return
  }
  if (e.isComposing||imageViewer.open||modal.open||renameDialog.open||tabMenu.matches(':popover-open')) return
  const key=e.key.toLowerCase()
  if (key==='tab' && !e.ctrlKey && !e.altKey && !e.metaKey &&
      !e.target.closest('input,textarea,select,[contenteditable],#search') && tabs.length) {
    e.preventDefault()
    const i=tabs.indexOf(selected)
    const next=i<0?0:(i+(e.shiftKey?-1:1)+tabs.length)%tabs.length
    openDoc(tabs[next].file)
    return
  }
  let id
  if (e.ctrlKey) id=({o:'open',r:'reload',b:'sidebar',d:'favorite',f:'find','+':'bigger','=':'bigger','-':'smaller',0:'size'})[key]
  else if (e.altKey) id=({arrowleft:'back',arrowright:'forward'})[key]
  else if (key==='f11') id='full'
  else if (key==='escape'&&!byId('search').hidden) id='close'
  else if (key==='enter'&&e.target===query) id=e.shiftKey?'prev':'next'
  else if (key==='escape') outline.classList.remove('show')
  if (id) {e.preventDefault();byId(id).click()}
})
window.addEventListener('dragover',e=>{e.preventDefault();byId('drop').hidden=false})
window.addEventListener('dragleave',e=>{if(!e.relatedTarget) byId('drop').hidden=true})
window.addEventListener('drop',e=>{
  e.preventDefault()
  byId('drop').hidden=true
  if (renameDialog.open) return
  openFiles(Array.from(e.dataTransfer.files,file=>window.reader.pathOf(file)).filter(Boolean))
})
// Explorer may deliver a multiple selection as a burst of separate launches.
let opening=Promise.resolve()
function openFiles(files) {
  opening=opening.then(async()=>{
    for (const file of files) await openDoc(file)
  }).catch(()=>notify('打开文档失败'))
  return opening
}
async function start() {
  applySettings()
  window.reader.onOpen(openFiles)
  const {files,example}=await window.reader.initial()
  await openFiles(files.length?files:[prefs.last||(!prefs.closedAll && example)||''])
  if (!selected) openDoc('')
}
start()
