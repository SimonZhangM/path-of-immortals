// node tools/build_world_map_fog.cjs [--check | --write] (Node 22+)
// Full-size chart coordinates in JSON. Each tile holds one signed distance
// field in half-resolution map pixels, indexed independently of catalog order.
const fs=require('node:fs')
const path=require('node:path')
const {crc32,deflateSync}=require('node:zlib')
const root=path.resolve(__dirname,'..')
const args=process.argv.slice(2)
if(args.length>1 || args.some(x=>!['--check','--write'].includes(x))) throw Error('Use --check or --write')
const write=args[0]==='--write'
const snapshot=new Map()
function read(file){
 const dest=path.join(root,file)
 if(snapshot.has(dest)) return snapshot.get(dest)
 const data=fs.existsSync(dest) ? fs.readFileSync(dest) : null
 snapshot.set(dest,data)
 return data
}
if(write) for(const file of ['assets/world_map_fog/areas.png','assets/world_map_fog/decor.png',
 'data/world/world_map_fog_atlas.json','scripts/map/world_map_fog_layout.gdshaderinc']) read(file)
const {locations,source_size}=JSON.parse(read('data/world/world_map_locations.json'))
const regions=JSON.parse(read('data/world/world_map_fog_regions.json'))

function curve(points) {
 const rounded=[]
 for(let j=0;j<points.length;j++){
  const [x,y]=points[j], [u,v]=points[(j+1)%points.length]
  rounded.push([.75*x+.25*u,.75*y+.25*v],[.25*x+.75*u,.25*y+.75*v])
 }
 return rounded
}
function sdf(poly,x,y) {
 let sq=1e6,inside=false
 for(let i=0,j=poly.length-1;i<poly.length;j=i++){
  const a=poly[i][0],b=poly[i][1],c=poly[j][0],d=poly[j][1],u=c-a,v=d-b
  if(u===0&&v===0)continue
  const t=Math.max(0,Math.min(1,((x-a)*u+(y-b)*v)/(u*u+v*v)))
  sq=Math.min(sq,(x-a-u*t)**2+(y-b-v*t)**2)
  if((b>y)!=(d>y)&&x<a+(y-b)*u/v)inside=!inside
 }
 return Math.sqrt(sq)*(inside?1:-1)
}
function pack(d){return Math.max(0,Math.min(255,Math.round(d+128)))}
const ids=Object.keys(regions)
const missing=Object.keys(locations).filter(id=>!regions[id])
const stale=ids.filter(id=>!locations[id])
const half=p=>[p[0]*.5,p[1]*.5]
if(missing.length || stale.length) {
 for(const id of missing) {
  const [x,y]=half(locations[id].position)
  const adjacent=ids.filter(k=>sdf(regions[k].outline.map(half),x,y)>-90)
  console.error("Review new world marker",id,locations[id].position,"and nearby regions:",adjacent)
 }
 if(stale.length) console.error("Review retired markers",stale)
 throw Error("Resolve catalog changes in data/world/world_map_fog_regions.json before rebuilding world fog.")
}
const pts=ids.map(id=>half(locations[id].position))
const polys=ids.map((id,i)=>{
 const {outline,seconds=2.04}=regions[id]
 if(!Number.isFinite(seconds)||seconds<=0)throw Error("Invalid duration "+id)
 if(outline.length<3||!outline.every(p=>p.length===2 && p.every(Number.isFinite)))throw Error("Invalid outline "+id)
 const p=curve(curve(outline.map(half)))
 const d=sdf(p,...pts[i])
 if(d<=0)throw Error("Marker outside region: "+id)
 for(let j=0;j<pts.length;j++) if(j!==i && sdf(p,...pts[j])>-10) console.warn("Check overlap:",id,ids[j])
 return p
})
// Saturate all four borders at -80 before sampling. Clamping a padded tile
// cannot cut through a fading edge, even when the wind shifts or zoom changes.
const pad=84
const rects=polys.map(poly=>{
 const xs=poly.map(p=>p[0]),ys=poly.map(p=>p[1])
 const x=Math.floor(Math.min(...xs))-pad,y=Math.floor(Math.min(...ys))-pad
 return [x,y,Math.ceil(Math.max(...xs))+pad-x,Math.ceil(Math.max(...ys))+pad-y]
})
const W=Math.max(...rects.map(r=>r[2])),H=Math.max(...rects.map(r=>r[3]))
const cols=Math.ceil(Math.sqrt(ids.length*H/W)),rows=Math.ceil(ids.length/cols)
const data=Buffer.alloc(cols*rows*W*H)
const items=ids.map((id,i)=>{
 const [X,Y,w,h]=rects[i],poly=polys[i]
 const offset=(i%cols)*W+Math.floor(i/cols)*H*W*cols
 for(let y=0;y<h;y++)for(let x=0;x<w;x++)
  data[offset+y*W*cols+x]=pack(1.6*sdf(poly,X+x+.5,Y+y+.5))
 const [cx,cy]=pts[i]
 const radius=Math.ceil(Math.max(...poly.map(([x,y])=>Math.hypot(x-cx,y-cy)))+82)
 return {id,position:locations[id].position,radius,seconds:regions[id].seconds??2.04}
})

// Only the calligraphy and compass need fixed clearances. Fog is free to
// dissolve into the painted clouds on both sides of the former contour.
// Coordinates use the half-resolution field used for all distance queries.
const letters=[[-135,-144],[383,-144],[376,6],[365,26],[376,60],[361,80],[322,99],[296,115],[283,131],[269,140],[266,184],[241,186],[65,185],[45,181],[43,153],[34,140],[-135,136]]
const compass=[[1450,51],[1470,49],[1480,29],[1509,5],[1595,7],[1595,107],[1520,137],[1497,133],[1478,110],[1467,91],[1450,85]]
const width=source_size[0]/2,height=source_size[1]/2
const decor=Buffer.alloc(width*height,255)
for(const poly of [letters,compass]){
 const outline=curve(poly)
 const x0=Math.max(0,Math.floor(Math.min(...poly.map(x=>x[0])))-132)
 const x1=Math.min(width,Math.ceil(Math.max(...poly.map(x=>x[0])))+132)
 for(let y=0;y<320;y++)for(let x=x0;x<x1;x++)
  decor[x+y*width]=Math.min(decor[x+y*width],pack(-sdf(outline,x+.5,y+.5)))
}

// Lossless 8-bit grayscale PNGs use Godot's regular texture import and export.
function u32(n){
 const b=Buffer.alloc(4)
 b.writeUInt32BE(n)
 return b
}
function chunk(type,bytes){
 const content=Buffer.concat([Buffer.from(type),bytes])
 return Buffer.concat([u32(bytes.length),content,u32(crc32(content))])
}
function grayscale(w,h,pixels){
 const rows=Buffer.alloc((w+1)*h) // filter byte 0 before each row
 for(let y=0;y<h;y++)pixels.copy(rows,y*(w+1)+1,y*w,(y+1)*w)
 return Buffer.concat([
  Buffer.from('89504e470d0a1a0a','hex'),
  chunk('IHDR',Buffer.concat([u32(w),u32(h),Buffer.from([8,0,0,0,0])])),
  chunk('IDAT',deflateSync(rows,{level:9})),chunk('IEND',Buffer.alloc(0))
 ])
}
const changes=new Map()
function emit(file,content){
 const current=read(file)
 const data=Buffer.from(content)
 if(current && (typeof content==='string' ? current.toString().replaceAll('\r\n','\n')===content : current.equals(data))) return
 if(!write) throw Error('Stale fog asset: '+file)
 changes.set(path.join(root,file),data)
}
function verify(dest,expected){
 if(expected===null ? fs.existsSync(dest) : !fs.readFileSync(dest).equals(expected))
  throw Error('File changed during fog generation: '+dest)
}
function publish(){
 const prepared=new Map(), written=[]
 try{
  for(const [dest,data] of changes){
   const temp=dest+'.'+require('node:crypto').randomUUID()+'.tmp'
   const fd=fs.openSync(temp,'wx')
   prepared.set(dest,temp)
   try{ fs.writeFileSync(fd,data) }finally{ fs.closeSync(fd) }
  }
  for(const [dest,data] of snapshot) verify(dest,data)
  for(const [dest,temp] of prepared){
   verify(dest,snapshot.get(dest))
   fs.renameSync(temp,dest)
   written.push(dest)
  }
 }catch(error){
  const errors=[error]
  for(const dest of written.reverse()){
   try{
    verify(dest,changes.get(dest))
    const original=snapshot.get(dest)
    if(original===null) fs.unlinkSync(dest)
    else{
     const temp=prepared.get(dest)
     fs.writeFileSync(temp,original,{flag:'wx'})
     fs.renameSync(temp,dest)
    }
   }catch(rollback){ errors.push(rollback) }
  }
  throw new AggregateError(errors,'Fog publication failed')
 }finally{
  for(const temp of prepared.values()) if(fs.existsSync(temp)) fs.unlinkSync(temp)
 }
}
const layout=[
 '// Generated by tools/build_world_map_fog.cjs. Order matches world_map_fog_atlas.json.',
 'const int COUNT = '+ids.length+';',
 'const vec2 cell = vec2('+W+'.0, '+H+'.0);',
 'const vec2 grid = vec2('+cols+'.0, '+rows+'.0);',
 // Godot 4.7.2 retains the name of a global const array when compiling a shader.
 'vec2 fog_tile_origin(int tile_index) {',
 '\tconst vec2 origins[COUNT] = {',
 rects.map(([x,y])=>'\t\tvec2('+x+'.0, '+y+'.0)').join(',\n'),
 '\t};',
 '\treturn origins[tile_index];',
 '}',''
].join('\n')
emit('assets/world_map_fog/areas.png',grayscale(cols*W,rows*H,data))
emit('assets/world_map_fog/decor.png',grayscale(width,height,decor))
emit('data/world/world_map_fog_atlas.json',JSON.stringify({source_size,items},null,2)+'\n')
emit('scripts/map/world_map_fog_layout.gdshaderinc',layout)
if(write) publish()
console.log(ids.length,'registered areas;',W*cols,'x',H*rows,'atlas')
