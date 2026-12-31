// Rebuild the game atlases from the approved local Canvas preview, not its video.
// Run from the project root. Only the generated assets and motion data ship.
const fs = require('node:fs'), path = require('node:path'), cp = require('node:child_process')
const {pathToFileURL} = require('node:url')
const chrome = process.env.CHROME_BIN || 'C:/Program Files/Google/Chrome/Application/chrome.exe'
const src = 'output/vfx/breakthrough-golden-lotus-20261230/'
const seats = 'output/imagegen/tupo-fanren-20261230/'
const work = fs.mkdtempSync(path.resolve(process.env.BAKE_TMP || 'tmp','bake-success-'))
const output = 'assets/breakthrough/'
const inputs = ['output/imagegen/jinlian-20261230/UI-tupo-jinlian.png',
  ...['male','female'].map(g=>seats+'jinguang/UI-tupo-'+g+'-fanren-jinguang.png'),
  'assets/UI-tupo-bg.webp','assets/UI-tupo-chenggong.png',
  'assets/UI-tupo-chonggong-tupochenggong.webp',
  'assets/UI-tupo-chonggong-fupanxiangqing.webp','assets/UI-tupo-chonggong-queren.webp',
  ...['health','stamina','spirit','level'].map(icon=>'assets/UI-player-status-'+icon+'.webp'),
  ...['male','female'].map(g=>seats+'rouguang/UI-tupo-'+g+'-fanren-rouguang.png')]
const files = inputs.map(file=>'data:image/'+path.extname(file).slice(1)+';base64,'+fs.readFileSync(file).toString('base64'))
// Expose the painter's existing calibrated surfaces only in the bake process.
const source = ['lotus','soft-light','radiance'].map(n=>fs.readFileSync(src+n+'.js','utf8')).join('\n')
  .replace('return function draw(t,mode,gender){',
    'return {lotus,portraitAt,mist,plume,star,dust,fog,sprite,grains,streams,layer};return function draw(t,mode,gender){')
async function bake(files) {
 const images = await Promise.all(files.map(url=>new Promise((resolve,reject)=>{
   const im=new Image()
   im.onload=()=>resolve(im)
   im.onerror=()=>reject(Error('Image failed: '+url.slice(0,25)))
   im.src=url
 })))
 const out = {}
 function save(name,canvas,png=false) {
   const data=canvas.toDataURL(png?'image/png':'image/webp',.985)
   out[name+(png?'.png':'.webp')]=data.split(',')[1]
 }
 const canvas=document.createElement('canvas')
 canvas.width=640; canvas.height=410
 const p=successStage(canvas,images,portraitLight)
 const c=canvas.getContext('2d')
 for(const gender of ['male','female']){
   // Two exposures on a shared silhouette. Keep the stone and robe separate.
   const atlas=p.layer(1600,880), ink=atlas.getContext('2d')
   for(const x of [0,800]){
     const {base,hero}=p.portraitAt(x?2.53:0,gender)
     ink.drawImage(hero,0,0,800,648,x,0,800,648)
     ink.drawImage(base,0,576,800,224,x,656,800,224)
     ink.globalAlpha=.93
     ink.drawImage(p.sprite('#4a210c'),x+132,675,536,52)
     ink.globalAlpha=1
   }
   const a=ink.getImageData(0,0,800,880).data,b=ink.getImageData(800,0,800,880).data
   for(let i=3;i<a.length;i+=4)if(a[i]!==b[i])throw Error('Silhouette changed: '+gender)
   save('seat-'+gender,atlas)
 }
 // 17 individual petals. Store 12-bit positions of their vertices, not rendered
 // frames: the GPU interpolates the moving geometry, keeping the veins sharp.
 const petal=p.layer(1080,2160), pen=petal.getContext('2d')
 const coords=p.layer(451,17*65), ctx=coords.getContext('2d')
 const field=ctx.createImageData(coords.width,coords.height)
 const tips=[]
 for(let frame=0;frame<65;frame++){
   for(const part of p.lotus.render(frame/20)){
     const id=part.index-1
     if(!frame){
       const tex=pen.createImageData(213,537)
       new Uint32Array(tex.data.buffer).set(part.tex)
       pen.putImageData(tex,1+216*(id%5),1+540*Math.floor(id/5))
       tips.push([part.delay,part.duration])
     }
     if(!(frame%2))tips[id].push(...part.tip.map(v=>Math.round(v*.256*10)))
     part.verts.forEach(({x,y},i)=>{
       const a=Math.round(2*x), b=Math.round(2*y)
       if(a<0||a>4095||b<0||b>4095)throw Error('pose overflow')
       field.data.set([a>>4,b>>4,(a&15)*16+(b&15),255],4*((frame*17+id)*451+i))
     })
   }
 }
 ctx.putImageData(field,0,0)
 save('lotus-motion',coords,true)
 save('lotus-silk',petal)
 save('aura',p.mist)
 // A straight feather brush is sampled along each arc's local normal in Godot.
 c.fillStyle='black';c.fillRect(0,0,640,410)
 c.save(); c.scale(2,2)
 p.plume({length:216,at:(u,d)=>[50+216*u,49+d]},1,1,1,1,.8)
 c.restore()
 c.globalCompositeOperation='lighter'
 for(let i=0;i<2;i++){
   const col=i?'#1889ff':'#ffac26'
   p.star(100+200*i,306,40,1,col)
   p.dust(459+110*i,306,12,1,col)
 }
 save('gleam',canvas,true)
 const tracks=p.streams.map(s=>[s.weight,s.phase,Math.round(s.length),...Array.from({length:121},(_,i)=>s.at(i/120).map(n=>Math.round(n*10))).flat()])
 out.motion={tracks,tips,grains:p.grains.flat()}
 document.body.textContent='START!!'+JSON.stringify(out)+'!!END'
}
console.log(work)
const file = path.join(work,'compile.html')
fs.writeFileSync(file,'<body><script>window.onerror=(msg,_,n)=>document.body.textContent=msg+" at "+n;</script><script>\n'+source+'\n('+bake.toString()+')('+JSON.stringify(files)+').catch(e=>document.body.textContent=e.stack)</script>')
const res=cp.spawnSync(chrome,['--headless','--disable-gpu','--disable-extensions','--disable-background-networking','--disable-component-update','--disable-sync','--no-first-run','--no-default-browser-check','--user-data-dir='+path.join(work,'profile'),'--virtual-time-budget=60000','--dump-dom',pathToFileURL(file).href],{windowsHide:true,timeout:120000,maxBuffer:48e6,encoding:'utf8'})
if(res.error)throw res.error
const m=res.stdout.match(/START!!(\{.+\})!!END/)
if(!m)throw Error(res.stdout.slice(0,300)+res.stderr.slice(-160))
const result=JSON.parse(m[1])
fs.mkdirSync(output,{recursive:true})
for(const [id,data] of Object.entries(result)){
 if(id==='motion')fs.writeFileSync('data/ui/breakthrough_success_motion.json',JSON.stringify(data)+'\n')
 else fs.writeFileSync(path.join(output,id),Buffer.from(data,'base64'))
 console.log(id,JSON.stringify(data).length)
}
