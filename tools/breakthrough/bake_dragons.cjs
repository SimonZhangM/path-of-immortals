// Run from the project root with Node and a local Chromium browser.
// The canvas painter is an offline authoring source. Only the two active
// sheets and their motion fields are used by Godot. No browser at runtime.
const fs=require('node:fs'),path=require('node:path'),cp=require('node:child_process')
const {pathToFileURL}=require('node:url')
const chrome=process.env.CHROME_BIN||'C:/Program Files/Google/Chrome/Application/chrome.exe'
const source=fs.readFileSync(path.join(__dirname,'realm-dragons.js'),'utf8')
const out=path.resolve('assets/breakthrough')
const work=fs.mkdtempSync(path.resolve('tmp/dragon-bake-'))
fs.mkdirSync(out,{recursive:true})

// Use the actual spline samples, not image crossfades, to reconstruct the
// motion between cells. Each side stores one strip per configured pair,
// so the early dragons have no phantom wrists in their motion data.
function bake(stage,right,field,ranks){
 const cv=document.createElement('canvas'),c=cv.getContext('2d')
 const w=field?34:320,h=field?58:560
 cv.width=w*12;cv.height=h*6*(field?ranks.length:1)
 const phase=rank=>right||rank===0?0:3
 const pose=(rank,i)=>realmDragon(c,right,i*9.6/72,rank,rank,phase(rank),90,558,true)
 const limit=x=>Math.min(1,Math.max(0,x))
 const mix=(x,y,t)=>x+(y-x)*t
 const lerp=(p,q,t)=>[mix(p[0],q[0],t),mix(p[1],q[1],t)]
 function relative(p,a,b,origin,theta){
   const u=a[origin],v=b[origin],co=Math.cos(b[theta]-a[theta]),si=Math.sin(b[theta]-a[theta])
   const x=p[0]-u[0],y=p[1]-u[1]
   return [v[0]+x*co-y*si,v[1]+x*si+y*co]
 }
 function sample(p,a,b){
   let nearest=0,dist=1e6
   for(let i=0;i<a.bones.length;i++){
     const v=a.bones[i].p,d=(p[0]-v[0])**2+(p[1]-v[1])**2
     if(d<dist){dist=d;nearest=i}
   }
   let q=relative(p,a.bones[nearest],b.bones[nearest],'p','a')
   q=lerp(q,relative(p,a,b,'head','rot'),limit((a.head[1]+54-p[1]+.4*Math.max(0,p[0]-495))/34))
   // Blend along the nearest forearm or hock, then rotate about the palm.
   // The soft margin keeps the limb field off the scales underneath it.
   let best=0,grip
   for(let k=0;k<a.limbs.length;k++){
     const l=a.limbs[k],r=b.limbs[k]
     const x=p[0]-l.origin[0],y=p[1]-l.origin[1]
     const dx=l.palm[0]-l.origin[0],dy=l.palm[1]-l.origin[1]
     const u=limit((x*dx+y*dy)/(dx*dx+dy*dy))
     const reach=limit((Math.sqrt(dist)-a.bones[nearest].w*.65)/11)
     const radius=13+12*u
     const strength=reach*limit((radius-Math.hypot(x-u*dx,y-u*dy))/10)
     if(strength<=best)continue
     best=strength
     grip=lerp(relative(p,l,r,'origin','angle'),relative(p,l,r,'palm','heading'),limit((u-.65)/.35))
   }
   if(best>0)q=lerp(q,grip,best)
   return q
 }
 const poses=field?ranks.map(rank=>Array.from({length:72},(_,i)=>pose(rank,i))):[]
 for(let index=0;index<72*(field?ranks.length:1);index++){
   const i=index%72,x=i%12*w,y=Math.floor(index/12)*h
   if(field){
     const seq=poses[Math.floor(index/72)]
     const a=seq[i],b=seq[(i+1)%72],d=c.createImageData(w,h)
     for(let j=0;j<h;j++)for(let k=0;k<w;k++){
       const p=[384+(k-.5)*8,104+(j-.5)*8],q=sample(p,a,b),r=sample(p,b,a)
       const off=4*(j*w+k)
       for(let z=0;z<2;z++)d.data[off+z]=Math.round(128+8*(q[z]-r[z]))
       d.data[off+3]=255
     }
     c.putImageData(d,x,y)
   }else{
     c.save();c.beginPath();c.rect(x+1,y+1,w-2,h-2);c.clip()
     c.translate(x-480,y-130);c.scale(1.25,1.25)
     realmDragon(c,right,i*9.6/72,stage,stage,phase(stage))
     c.restore()
   }
 }
 document.body.textContent='OK!!'+cv.toDataURL(field?'image/png':'image/webp',.965).split(',')[1]+'!!END'
}
const art=source
const file=path.join(work,'compile.html')
const ids=['fanren','lianqi','zhuji','jiedan','yuanying','huashen']
const pairs=JSON.parse(fs.readFileSync('data/ui/breakthrough_layout.json','utf8')).realm_images.pairs
const ranksBySide=[0,1].map(side=>pairs.map(pair=>ids.indexOf(pair[side])))
if(ranksBySide.flat().includes(-1))throw Error('Unknown realm in layout')
function render(rank,right,field){
 const stem=(right?'next-':'current-')+(field?'velocity.png':ids[rank]+'.webp')
 if(process.argv.length>2&&!process.argv.slice(2).includes(stem))return
 fs.writeFileSync(file,'<body><script>window.onerror=(s,f,n)=>document.body.textContent="ERROR "+s+" "+n;\n'+art+'\n('+bake.toString()+')('+[rank,right,field,JSON.stringify(ranksBySide[+right])].join()+')</script>')
 const res=cp.spawnSync(chrome,['--headless','--disable-gpu','--disable-extensions','--disable-background-networking','--disable-component-update','--disable-sync','--no-first-run','--no-default-browser-check','--user-data-dir='+path.join(work,'profile'),'--dump-dom',pathToFileURL(file).href],{windowsHide:true,timeout:120000,maxBuffer:40e6,encoding:'utf8'})
 if(res.error)throw res.error
 const m=res.stdout.match(/OK!!([A-Za-z0-9+/=]+)!!END/)
 if(!m)throw Error(res.stdout.slice(-380)+res.stderr.slice(-130))
 const buffer=Buffer.from(m[1],'base64')
 fs.writeFileSync(path.join(out,stem),buffer)
 console.log(stem,buffer.length)
}
console.log(work)
for(const right of [false,true])render(0,right,true)
for(let i=0;i<pairs.length;i++){
 render(ranksBySide[0][i],false,false)
 render(ranksBySide[1][i],true,false)
}
