const pigmentTable=["#210f20","#4c1e2b","#71301d","#963914","#c35419","#ee8c2c","#f5b339","#ffd773","#fff0a7","#fffadd","#fffff9","#daf6ff","#563653","#72accd","#ffeac5","#f48a31","#802219","#a55219","#ffcd75","#c46a24","#8b3523","#5a2228","#3d1e2e","#ffe39c","#e5983b","#ad4820","#762720","#402033","#fff3b7","#ffcf69","#e69030","#ad481d","#693137","#fffee1","#ffedac","#ffd267","#d97a2a","#903b28","#401c25","#42202c","#87351b","#c6571b","#ffb84a","#ffdfa1","#68231c","#c86519","#faa02b","#ffd279","#fff0b1","#aa4821","#ef902c","#ffcd60","#ffecab","#fff8d6","#cb6827","#ffcb59","#ffe694","#fff4ce","#fffff1","#4c202a","#9e3e24","#ef8924","#ffd062","#ffeaba","#702125","#d8611b","#ffac30","#ffdd88","#fffad6","#8b3218","#e28224","#ffcd69","#ffedaa","#fff4cf","#9d563c","#e8d3ae","#fff5c8","#ebb554","#bb5d26","#6d2a25","#b27c48","#ffdf95","#faffff","#ffefb4","#e4ac52","#c56b21","#8e3c22","#ffffeb","#ffefb0","#ffcf64","#d58a25","#883714","#cb731f","#b96018","#ffb44a","#d89a44","#f7b948","#601e1a","#f9a248","#f8c55b","#cc791c","#ffe997","#fbbf3f","#c06614","#a33b11","#4e1d17","#6c2514","#843615","#c55916","#9c633e","#ffbf8b","#fac45c","#c57a2e","#2d1520","#581816"]
// Approved breakthrough dragons, in 1600 x 900 stage coordinates.
// The same rank selects a fixed set of pigments, mane profile and regalia
// on either side of the wheel. The root stream never enters this function.
const ranks=[
  {name:'凡人',finish:'古玉',hair:.57,fin:.26,tail:.58,width:.89,haze:.24,
    hue:'17151b 332929 523f34 766054 8e725b a48e74 bfa88c d3bda0 e9d9ba fff9ed'},
  {name:'炼气',finish:'月白',hair:.86,fin:.48,tail:.84,width:.95,haze:.52,
    hue:'131825 252e40 405167 6a8090 9bafb6 c0d0d0 dce6e0 f1f2e6 fff7e3 fffff8'},
  {name:'筑基',finish:'玄银',hair:.85,fin:1.30,tail:.96,width:1.13,haze:.42,
    hue:'090d15 151925 212637 343d4e 525b6a 798594 a5aeb2 c4cbca eae9d8 fffdf0'},
  {name:'结丹',finish:'赤铜',hair:1.02,fin:1,tail:1.07,width:1.08,haze:.71,
    hue:'1e0e17 401925 622428 8d3930 b55737 dc8051 f6af6c fbc990 ffe592 fffbed'},
  {name:'元婴',finish:'珠玉',hair:1.14,fin:.92,tail:1.32,width:1.02,haze:.73,
    hue:'1e192d 392c4b 59446a 836890 ad93b0 d6b9c9 f1d6d4 fce9d1 fff2d7 fffffa'},
  {name:'化神',finish:'纯金',hair:1.18,fin:1.39,tail:1.51,width:1.13,haze:1.03,
    hue:'210f16 542012 843914 a85310 d68816 fbb42f ffd860 ffee9a fff6ca fffff9'}
]
const swatches=ranks.map(({hue})=>{
  const bank=hue.split(' ').map(h=>[0,2,4].map(i=>parseInt(h.slice(i,i+2),16)))
  return pigmentTable.map(x=>{
    const [r,g,b]=[1,3,5].map(i=>parseInt(x.slice(i,i+2),16))
    if(b>r+12)return x
    const v=Math.max(0,Math.min(8.999,(r*.26+g*.64+b*.10-14)*9/240))
    const i=Math.floor(v)
    return '#'+bank[i].map((n,k)=>Math.round(n+(v-i)*(bank[i+1][k]-n)).toString(16).padStart(2,'0')).join('')
  })
})
const dragonBanks=ranks.map(()=>new Map())

function realmDragon(c,right,time,stage,paint=stage,phaseIndex=0,top=90,bottom=558,poseOnly=false){
  const growth=stage===0?1:phaseIndex/3,preset=ranks[stage]
  const rank={...preset,hair:preset.hair*(.84+.24*growth),tail:preset.tail*(.69+.45*growth),haze:preset.haze*(.72+.37*growth)},pa=swatches[paint],dragonShapes=dragonBanks[paint]
  const inView=(y,r=16)=>y+r>=top&&y-r<=bottom
  const TAU=Math.PI*2
  const {sin,cos,exp,pow,min,max,sqrt,atan2,hypot}=Math
  const t=(time%9.6)*TAU/9.6+(right?1.59:0)
  const f=right?.72:-.38
  const mix=(a,b,u)=>a+(b-a)*u
  const cap=x=>min(1,max(0,x))
  const smooth=x=>cap(x)*cap(x)*(3-2*cap(x))
  const b=(x,w)=>exp(-x*x/(w*w))
  const ease=(a,b,x)=>smooth((x-a)/(b-a))
  const L=(a,b,u)=>[mix(a[0],b[0],u),mix(a[1],b[1],u)]
  const P=(v,x,y)=>[v[0]+x,v[1]+y]
  const ink=pa[0],wine=pa[1],brown=pa[2],dark=pa[3],red=pa[4],orange=pa[5]
  const gold=pa[6],light=pa[7],sun=pa[8],cream=pa[9],white=pa[10]
  const sky=pa[11],dusk=pa[12],cool=pa[13],silk=pa[14],ember=pa[15],ruby=pa[16],ochre=pa[17]
  const rnd=n=>{const x=sin(n*73.413+29.3)*12532.43;return x-Math.floor(x)}
  const color=(a,k)=>a+Math.round(255*cap(k)).toString(16).padStart(2,'0')
  function gradient(x,y,x1,y1,list){
    let q=c.createLinearGradient(x,y,x1,y1)
    list.forEach((s,i)=>q.addColorStop(i/(list.length-1),s));return q
  }
  function draw(q,fill,line,width=1,alpha=1){
    c.globalAlpha=cap(alpha)
    if(fill){c.fillStyle=fill;c.fill(q)}
    if(line){c.strokeStyle=line;c.lineWidth=width;c.stroke(q)}
  }
  function shape(d,fill,edge,width,alpha){
    if(!dragonShapes.has(d))dragonShapes.set(d,new Path2D(d))
    draw(dragonShapes.get(d),fill,edge,width,alpha)
  }
  function orb(x,y,wide,tall,k,a=1){
    const q=new Path2D();q.ellipse(x,y,wide,tall,0,0,TAU)
    draw(q,k,null,0,a)
  }
  // Reuse soft light stamps. Their shape and falloff are fixed.
  function halo(x,y,r,k,alpha,ratio=1){
    if(alpha<.006)return
    let tex=dragonShapes.get(k)
    if(!tex){
      tex=document.createElement('canvas');tex.width=tex.height=96
      const q=tex.getContext('2d'),g=q.createRadialGradient(48,48,0,48,48,48)
      for(const [a,b] of [[0,1],[.16,.68],[.35,.39],[.6,.15],[.81,.034],[1,0]])g.addColorStop(a,color(k,b))
      q.fillStyle=g;q.fillRect(0,0,96,96)
      dragonShapes.set(k,tex)
    }
    const a=c.globalAlpha
    c.globalAlpha=cap(alpha);c.drawImage(tex,x-r,y-r*ratio,2*r,2*r*ratio);c.globalAlpha=a
  }
  function star(x,y,r,hue,a){
    halo(x,y,r*2.9,hue,a*.54)
    c.save();c.translate(x,y);c.scale(r,r)
    shape('M-1.35 0 Q-.065 -.052 0 -1.13 Q.045 -.07 1.35 0 Q.05 .07 0 1.13 Q-.05 .08 -1.35 0',cream,null,0,a)
    c.restore()
  }
  function bez(a,b,d,e,u){
    let h=1-u,w=h*h*h,x=3*u*h*h,y=3*u*u*h,z=u*u*u
    return [a[0]*w+b[0]*x+d[0]*y+e[0]*z,a[1]*w+b[1]*x+d[1]*y+e[1]*z]
  }

  // The two edges of a brushstroke taper separately. The line of light
  // is limited to one edge, so the dark overlaps remain visible.
  function stroke(p,col,w,a=1,lo=.04,hi=.025,peak=.5){
    const q=new Path2D(),N=p.length-1
    if(N<1)return
    const rev=new Float32Array(2*N+2)
    for(let i=0;i<=N;i++){
      const v=i/N,[x,y]=p[i],A=p[max(0,i-1)],Z=p[min(i+1,N)]
      const dx=Z[0]-A[0],dy=Z[1]-A[1]
      const edge=mix(lo,hi,v),taper=edge+(1-edge)*pow(max(0,sin(Math.PI*v)),peak)
      const r=w*.5*taper/max(.0001,hypot(dx,dy))
      q.lineTo(x-dy*r,y+dx*r);rev[2*i]=x+dy*r;rev[2*i+1]=y-dx*r
    }
    for(let j=N;j>=0;j--)q.lineTo(rev[2*j],rev[2*j+1])
    q.closePath();draw(q,col,null,0,a)
  }
  function curve(A,D,E,F,n=16){
    const p=[]
    for(let i=0;i<=n;i++)p.push(bez(A,D,E,F,i/n))
    return p
  }
  function brush(x,y,a,b,d,e,g,h,w,col,alpha=1,base=.04,tip=.02){
    stroke(curve([x,y],[a,b],[d,e],[g,h]),col,w,alpha,base,tip)
  }
  function radial(x,y,r,list){
    const g=c.createRadialGradient(x,y,0,x,y,r)
    list.forEach((s,i)=>g.addColorStop(i/(list.length-1),s));return g
  }
  const detail=c.canvas.width>=1000
  // Static relief, painted once at close-up resolution. Composition and light
  // are still driven by each dragon's own spine, gaze and leading arc.
  function plate(key,x,y,w,h,paint,res=10){
    const saved=c
    if(!dragonShapes.has(key)){
      const tex=document.createElement('canvas')
      tex.width=w*res;tex.height=h*res
      c=tex.getContext('2d')
      c.setTransform(res,0,0,res,-x*res,-y*res)
      c.lineJoin=c.lineCap='round'
      paint()
      c=saved;dragonShapes.set(key,tex)
    }
    c.save();c.globalAlpha=1
    c.drawImage(dragonShapes.get(key),x,y,w,h);c.restore()
  }
  // Fine deposits and gaps in the pigment remain anchored to each surface.
  function grain(x,y,w,h,amount){
    if(!dragonShapes.has('wash')){
      const tex=document.createElement('canvas')
      tex.width=tex.height=384
      const q=tex.getContext('2d'),m=q.createImageData(384,384)
      let k=7182
      const noise=()=>{k=(Math.imul(k,1664525)+1013904223)>>>0;return k/4294967296-.5}
      for(let j=0;j<384;j++){
        let fibre=0
        for(let i=0;i<384;i++){
          const n=(i+j*384)*4
          fibre=.77*fibre+.38*noise()
          const g=noise()+fibre*.95
          m.data[n]=g>0?255:57;m.data[n+1]=g>0?236:15;m.data[n+2]=g>0?169:28
          m.data[n+3]=min(255,Math.abs(g)*226)
        }
      }
      q.putImageData(m,0,0);dragonShapes.set('wash',tex)
    }
    c.save();c.globalCompositeOperation='source-atop';c.globalAlpha=amount
    c.drawImage(dragonShapes.get('wash'),x-1,y-1,w+2,h+2)
    c.restore()
  }
  function lightStroke(p,w,k,a=1){
    stroke(p,k,w*3.4,.12*a)
    stroke(p,k,w*1.73,.28*a)
    stroke(p,cream,w,a)
  }
  function scaleTile(k){
    const key='scale'+k
    if(dragonShapes.has(key))return dragonShapes.get(key)
    const cv=document.createElement('canvas')
    cv.width=96;cv.height=80
    const saved=c;c=cv.getContext('2d')
    c.setTransform(8,0,0,8,4,40)
    const shade=[
      [pa[18],pa[19],pa[20],pa[21],pa[22]],
      [pa[23],pa[24],pa[25],pa[26],pa[27]],
      [pa[28],pa[29],pa[30],pa[31],pa[32]],
      [pa[33],pa[34],pa[35],pa[36],pa[37]]
    ][k]
    const d='M.3 -4.65 C4.82 -4.66 8.52 -3.05 10.02 -.91 Q10.66 -.04 10.14 .66 C8.94 2.57 5.07 4.58 .15 4.64 Q1.19 0 .3 -4.65Z'
    shape(d,radial(7.54,-1.9,7.78,shade),pa[38],.47)
    c.save();c.clip(dragonShapes.get(d))
    halo(6.4,1.7,3.75,k>1?orange:wine,.45)
    halo(9.5,2.3,2.2,cool,k===0?.54:.22)
    shape('M0 -3.75 Q6 -4.91 9.98 -.21 Q5.22 -3.08 3.67 -.3L0 -1Z',cream,null,0,.24)
    for(let j=0;j<13;j++){
      const v=(j-6)*.51
      brush(3.2,v*.81,6,v*.65,6.6,v,9.9,v*.32,.096+.06*rnd(j),j%2?brown:sun,.46)
    }
    for(let j=0;j<3;j++){
      const x=9.7-j*.93
      brush(3,-3.38,x-.83,-3.1,x+2.39,1.76,4,3.54,.155,j===0?wine:cream,.68)
    }
    brush(3.9,-4.1,6.3,-4.28,9.67,-1.97,10,-.57,.7,light,.77)
    brush(6.63,-3.19,8.27,-2.41,10.55,-1.14,10.17,.33,.38,white)
    brush(10.35,.03,9.38,2.05,6.64,3.58,4.23,4.02,.41,k===0?gold:sun,.86)
    brush(9.57,.05,7.85,1.07,5.97,.63,4.43,1.7,.19,cream,.63)
    brush(5.06,-1.66,6.36,-2.1,8.49,-1.32,9.3,-.41,.27,cream,.93)
    for(let i=0;i<54;i++)orb(3+6.42*rnd(i+2*k),rnd(3*i+1)*5-2.5,.09,.07,i%2?brown:cream,.27)
    c.restore()
    c=saved;dragonShapes.set(key,cv);return cv
  }
  // Prefilter the fine lines across the narrow axis of the scale. Without
  // this the interlaced gold filaments sparkle as the tail straightens.
  function ribTexture(k,w,h){
    const key='rib'+k+'-'+w+'-'+h
    if(!dragonShapes.has(key)){
      const tex=document.createElement('canvas')
      tex.width=w;tex.height=h
      const q=tex.getContext('2d');q.imageSmoothingQuality='high'
      q.drawImage(scaleTile(k),0,0,w,h)
      dragonShapes.set(key,tex)
    }
    return dragonShapes.get(key)
  }
  const zoomFactor=hypot(c.getTransform().a,c.getTransform().b)
  const ribs=[0,1,2,3].map(k=>zoomFactor>=7?ribTexture(k,84,37):zoomFactor>=4?ribTexture(k,58,21):ribTexture(k,32,12))
  function scaleAt(pos,xvec,yvec,k,a=1,rib=false){
    c.save();c.globalAlpha=cap(a);c.transform(...xvec,...yvec,...pos)
    c.drawImage(rib?ribs[k]:scaleTile(k),-.5,-5,12,10);c.restore()
  }
  // Thin contour bands share the centerline and normals of each lock.
  // The movement is transmitted along the strand, with a common updraft.
  const current=.71*cos(2*t-.4+f)+.29*sin(3*t+.9)
  function silkBand(px,py,wx,wy,n,offset,width,paint,alpha,twist=0,lo=0,hi=n){
    if(alpha<.01||hi<=lo)return
    const q=new Path2D()
    for(let sign=-1;sign<=1;sign+=2){
      for(let j=lo;j<=hi;j++){
        const i=sign<0?j:hi+lo-j, u=(i-lo)/(hi-lo)
        const v=offset+twist*(2*u-1)+sign*width*(.11+3.56*u*(1-u))
        q.lineTo(px[i]+v*wx[i],py[i]+v*wy[i])
      }
    }
    q.closePath();draw(q,paint,null,0,alpha)
  }
  const px=new Float64Array(45),py=new Float64Array(45),wx=new Float64Array(45),wy=new Float64Array(45)
  function lock(A,D,E,F,w,seed,tone=1,a=1){
    if(A[0]<100){
      const reach=mix(1,rank.hair,ease(25,55,hypot(F[0]-A[0],F[1]-A[1])))
      D=L(A,D,sqrt(reach));E=L(A,E,reach);F=L(A,F,reach)
    }
    const l=hypot(F[0]-A[0],F[1]-A[1])
    const n=detail?(w>3?30:20):(w>3?19:14)
    const phase=.32*seed,flow=2*t+f+phase
    const amp=min(5.4,l*.082),uX=(F[1]-A[1])/max(1,l),uY=(A[0]-F[0])/max(1,l)
    const s=seed<0?-1:1
    for(let j=0;j<=n;j++){
      const u=j/n, v=1-u, k0=v*v*v,k1=3*v*v*u,k2=3*u*u*v,k3=u*u*u
      const wind=amp*u*(.84*sin(flow-4.63*u)+.38*sin(3*t+seed-6.2*u)+.13*u*sin(4*t-10*u+seed))
      px[j]=A[0]*k0+D[0]*k1+E[0]*k2+F[0]*k3+wind*uX
      py[j]=A[1]*k0+D[1]*k1+E[1]*k2+F[1]*k3+wind*uY
    }
    const q=new Path2D()
    for(let i=0;i<=n;i++){
      const u=i/n,L=max(0,i-1),R=min(i+1,n)
      const dx=px[R]-px[L],dy=py[R]-py[L]
      const wide=(1-u)*(.19+.96*sin(Math.PI*pow(u,.59))+.095*cos(8.3*u+phase-t))
      const thick=w*wide/max(.01,sqrt(dx*dx+dy*dy))
      wx[i]=-dy*thick;wy[i]=dx*thick
      q.lineTo(px[i]+wx[i],py[i]+wy[i])
    }
    for(let i=n;i>=0;i--)q.lineTo(px[i]-wx[i],py[i]-wy[i])
    q.closePath()
    const pal=[
      [pa[39],pa[40],pa[41],pa[42],pa[43]],
      [pa[44],pa[45],pa[46],pa[47],pa[48]],
      [pa[49],pa[50],pa[51],pa[52],pa[53]],
      [pa[54],pa[55],pa[56],pa[57],pa[58]]
    ][tone]
    draw(q,gradient(...A,...F,pal),null,0,a)
    const band=(v,w,k,alpha,tw=0,lo=0,hi=n)=>silkBand(px,py,wx,wy,n,v*s,w,k,a*alpha,tw*s,lo,hi)
    band(-.52,.45,tone===0?ink:brown,.53,.105)
    band(.32,.53,tone===0?orange:sun,.39,-.13)
    band(.64,.116,tone===0?gold:cream,.87,-.12)
    band(-.78,.077,light,.83,.067)
    if(w<1.58)return
    band(-.08,.09,red,.57,.24,1,n-2)
    band(.26,.06,cream,.74,.15,2)
    if(detail){
      band(.928,.033,white,.68,-.084,2,n-3)
      band(-.411,.049,gold,.81,.12)
      band(.123,.037,ochre,.53,-.163,3,n-1)
      band(-.95,.053,wine,.69,.07,1)
    }
    // Silk sheen travels with the fold, never along a rigid stripe.
    const sheen=pow(.5+.5*cos(flow+.88*phase),3)
    if(sheen>.01)band(.28,.31,cream,.58*sheen,-.42,Math.floor(n*.14),Math.floor(n*.81))
    if(w>3){
      band(-.89,.11,tone===0?gold:sky,.48+.16*current,-.045,Math.floor(n*.34))
      band(.68,.072,white,.38+.49*sheen,.245,Math.floor(n*.31))
    }
    if(l>21){
      const i=Math.floor(n*.48),k=Math.floor(n*.76)
      const side=(rnd(4*seed)>.46?1:-1)
      const r=side*w*(.79+.5*sin(flow-3.14))
      brush(px[i],py[i],px[k]+uX*r,py[k]+uY*r,px[n]+uX*r*1.37,py[n]+uY*r*1.37,px[n]-uY*w*1.46,py[n]+uX*w*1.46,.21+.18*rnd(seed),tone===0?gold:cream,.62*a*ease(21,31,l))
    }
  }
  const inhale=.5+.5*sin(t*2-.6+f)
  const release=pow(.5+.5*sin(2*t-.78+f),2.75)
  const nod=pow(.5+.5*cos(t-.7),7)
  const head=[532+9.3*sin(t*2+f)+3*cos(t)+4*nod,218+7.8*cos(t*2+f)-5*sin(t)+2*nod+(right?3:0)]
  const rot=-.285+.125*sin(2*t+.6+f)+.052*sin(3*t+1)+.07*nod
  const x0=head[0],y0=head[1]
  function at(x,y){return [x0+cos(rot)*x-sin(rot)*y,y0+sin(rot)*x+cos(rot)*y]}
  const winding=(z,p)=>sin(2*t-z*6.2+p)+.32*cos(3*t-z*10+f)
  const side=451+8*winding(.29,-1), y1=285+7.3*winding(.28,.65)
  const haunch=490+8*winding(.59,-.66), y2=367+8*winding(.61,.84)
  const endX=493+7.4*winding(.8,0), y3=421+7.8*winding(.82,1.1)
  const tailSlope=7.65+4.8*sin(2*t+.57)
  const knots=[
    [at(-7,1),at(-42,1),[side-3.5,y1-44],[side,y1]],
    [[side,y1],[side+2.8,y1+35.2],[haunch+1.2,y2-34],[haunch,y2]],
    [[haunch,y2],[haunch-.84,y2+23.8],[endX-tailSlope,y3-22],[endX,y3]],
    [[endX,y3],[endX+tailSlope,y3+22],[525+10.2*winding(1.07,0),454+7.3*sin(2*t)],[507+12.3*sin(2*t+.72),482+7*cos(3*t-.62)]]]
  // Resample the spine by arc length so each row of scales turns with its ribs.
  const arc=[knots[0][0]],lens=[0]
  for(const k of knots)for(let j=1;j<=40;j++){
    const p=bez(...k,j/40),p0=arc[arc.length-1]
    lens.push(lens[lens.length-1]+hypot(p[0]-p0[0],p[1]-p0[1]));arc.push(p)
  }
  const total=lens[lens.length-1],bones=[]
  const steps=164
  for(let j=0,i=1;j<=steps;j++){
    const u=j/steps,dist=total*u
    while(lens[i]<dist&&i<arc.length-1)i++
    const p=L(arc[i-1],arc[i],(dist-lens[i-1])/(lens[i]-lens[i-1]))
    const prev=arc[max(0,i-2)],next=arc[min(160,i+1)]
    const w=(12+(1.81+1.17*inhale)*b(u-.24,.16)+.63*sin(u*15-t*2))*1.065*rank.width*(1-.52*pow(u,1.1))*(1-.99*ease(.64,1,u))
    const a=atan2(next[1]-prev[1],next[0]-prev[0])
    bones.push({p,n:[-sin(a),cos(a)],w,a})
  }
  for(let i=1;i<steps;i++){
    const a=bones[i-1].p,d=bones[i+1].p
    const h=atan2(d[1]-a[1],d[0]-a[0])
    bones[i].n=[-sin(h),cos(h)]
  }
  function bone(u){
    const x=cap(u)*steps, i=min(steps-1,Math.floor(x)), k=x-i
    const a=bones[i],d=bones[i+1]
    return {p:L(a.p,d.p,k),n:L(a.n,d.n,k),w:mix(a.w,d.w,k)}
  }
  function B(u,v,extra=0){
    const {p,n,w}=bone(u),d=w*v+extra
    return P(p,n[0]*d,n[1]*d)
  }
  function stripe(start,end,offset,thickness,col,a=1){
    const q=new Path2D()
    const n=Math.ceil((end-start)*100)
    for(let s=0;s<2;s++)for(let i=0;i<=n;i++){
      const u=mix(start,end,s===0?i/n:1-i/n),v=offset+(s-.5)*thickness
      q.lineTo(...B(u,v*(1-ease(.753,.811,u))))
    }
    q.closePath();draw(q,col,null,0,a)
  }
  // Share the exact attachment, joint and wrist transforms with the motion baker.
  // Only the major realm grows limbs. Phase changes never add or remove a pair.
  const lift=sin(2*t-1.9)
  function limb(hind,far){
    const u=hind?(far?.589:.639):(far?.331:.389)
    const origin=B(u,far?(hind?-.32:-.63):-.14)
    const w=2*t-3.22+f+(far?.92:0),swing=sin(w)
    const angle=hind?(far?-.445+.062*swing:.254+.099*swing)
      :(far?-.467+.056*sin(2*t-.94)+.034*current:-.138+.095*lift+.043*current)
    const k=far?.744:.91
    const scale=hind?[k,k]:(far?[1.005,.826]:[1,1])
    const wrist=hind?[28.3,11.67]:[31.12,7.61]
    const turn=hind?(far?.19:.34)+.166*sin(w-.67):-.08+.185*cos(2*t-2.3)+.055*sin(3*t-2.13)
    const x=wrist[0]*scale[0],y=wrist[1]*scale[1]
    const palm=P(origin,x*cos(angle)-y*sin(angle),x*sin(angle)+y*cos(angle))
    const heading=angle+atan2(scale[1]*sin(turn),scale[0]*cos(turn))
    return {origin,angle,scale,wrist,turn,palm,heading,far,swing}
  }
  const limbs=[]
  if(stage>=2)limbs.push(limb(false,true),limb(false,false))
  if(stage>=4)limbs.push(limb(true,true),limb(true,false))
  if(poseOnly)return {bones,head,rot,limbs}
  c.save();c.lineCap='round';c.lineJoin='round'
  // Draw the entire figure. The separate foreground signs occlude its scales.

  // Backlit silhouette, with cooler reflected light on the inner bend.
  for(let i=1;i<=22;i++){
    const h=i/23, [x,y]=B(h,0)
    if(!inView(y,52))continue
    halo(x,y,48*(1-h*.52),orange,rank.haze*(.117+.04*pow(.5+.5*sin(3*t+12*h),3)))
    halo(x,y,28*(1-h*.52),gold,.18*rank.haze)
    halo(...B(h,-1.13),16*(1-h*.44),cool,.125)
  }
  halo(x0,y0,62,gold,rank.haze*(.28+.08*inhale))
  // Follow the moving rib cage with a flexed forelimb.
  function foreleg({origin,angle,scale,wrist,turn,far}){
    c.save()
    c.translate(...origin);c.rotate(angle);c.scale(...scale)
    halo(6,3,13,ink,.52)
    shape('M-3 -4 C-1 -7 6 -7 11 -2 Q16 2 18 8 C22 8 24 4 30 4 Q35 3 37 8 L35 11 C27 11 24 17 18 16 C11 14 11 8 6 7 Q-5 7 -3 -4Z',gradient(11,-3,5,11,[light,gold,orange,red,brown,ink]),brown,.51)
    shape('M-4 -5 C4 -6 10 -5 14 4 Q14 6 17 9 Q10 7 9 4 Q4 -1 -4 -2',gradient(5,-4,3,6,[cream,gold,ochre]),null)
    shape('M17 11 Q24 6 29 5 Q35 4 35 7 Q28 7 24 11 L20 13Z',light,null)
    brush(5,-5,14,-2,13,5,18,8,.85,sun)
    brush(10,7,14,13,19,21,28,10,1,light,.72)
    brush(18,11,24,8,27,4,35,5,.68,cream)
    const shoulder='M-4 -1 Q-4 -7 4 -5 Q11 -4 15 7.3 Q6 5 5.9 6 Q-5 6 -4 -1Z'
    shape(shoulder,radial(5,-3,11,[light,gold,ochre,wine]),null)
    c.save();c.clip(dragonShapes.get(shoulder))
    for(let i=4;i>=-2;i--){
      for(let j=2;j>=0;j--){
        const x=i*2.78+(j%2)*1.43-1.7, f=max(0,x/13)
        scaleAt([x,-4.82+.058*x*x+j*3.36],[.48,.58*f],[-.35*f,.52],2-j)
      }
    }
    c.restore()
    for(let j=0;j<4;j++){
      const y=j*1.07
      lock([5+j,-3.7+y],[3,-10+y],[-2,-4+y],[-9-j*1.61,-10+y*2+.91*lift+sin(j*2)*2],2.01,j*.41,1+j%2)
    }
    brush(-5,1,1,9,9,3.25,16,13,1.07,light,.94)
    // Cast the shoulder shadow before the individual plates turn at the elbow.
    halo(11.6,7.2,5.5,wine,.43)
    brush(5.18,3,11.71,3.75,13.32,12.43,19.17,12.17,.94,ochre,.6)
    brush(6.19,4.1,12.31,4.2,13.82,12.05,19.41,12.65,.51,sun,.88)
    for(let i=3;i>=0;i--){
      const u=i/4
      scaleAt([8.6+u*5.6,.25+u*6.6],[.39,.295],[-.17,.32],i===2?1:2,.91)
    }
    for(let j=0;j<5;j++){
      c.save();c.translate(18.3+j*2.4,11.6-j*.89);c.rotate(-.38)
      shape('M0 -2.7 Q2 -3.1 3.45 -2.42 L3.1 2.6 Q1.5 3.6 -.3 2.7 Q1 .3 0 -2.7',gradient(0,-3,0,3,[sun,gold,red,wine]),brown,.28)
      brush(.6,-2.5,1.3,-1.9,1.4,-.34,.75,1.3,.48,cream,.73)
      c.restore()
    }
    for(let i=0;i<4;i++){
      const y=14+i*2
      lock([19-i*.66,12],[13,y],[12-i*2,11+i*1.9],[5-i*1.9,y+3+sin(i+2*t)],2.2-i*.25,i*.96,1+i%2)
    }
    brush(18,11,21,8,31,3,34,4.27,.53,sun)
    c.translate(...wrist);c.rotate(turn)
    talons(far?-.83:0)
    c.restore()
  }
  function talons(delay){
    shape('M-4 -2 Q-1 -7 5 -4 C11 -1 8 5 3 5 L-5 2Z',radial(2,-2,8,[sun,orange,brown]),brown,.68)
    for(const j of [0,3,1,2]){
      c.save()
      c.rotate(j===3?1.87+.07*cos((t*2-delay)):-.66+j*.62+.09*sin((2*t-delay)-j*.73)+.088*(j-1)*release)
      c.translate(j===3?.82:2.55,j===3?-1:(j-1)*2.19)
      if(j===3)c.scale(.73,.67)
      shape('M-1.2 -2 Q2.4 -3.55 5.3 -2 C8.9 -2.5 9 -1 10.9 1.15 L11 3.57 Q9.4 4.12 7.8 2.4 L4.25 1.45 Q2.95 2.27 -1.2 1.54',gradient(6,-2.4,5,2.4,[cream,gold,orange,dark,wine]),brown,.46)
      brush(-1,-1,2,-3,5,-1.2,8,-1.5,.63,cream)
      brush(5,-2,6,-1.5,4.2,1,3.6,1.4,.32,wine)
      brush(3,-2.28,4,-1.61,4,-.3,3.19,1.42,.38,light)
      brush(6,-1.8,7,-1.3,6.86,.77,6.06,2,.34,light)
      brush(8,-1,9,.2,7.6,1,7.45,2.2,.44,brown)
      // Distal phalanx bends a fraction later than the wrist.
      c.save()
      c.translate(9.91,2.1)
      c.rotate(.05+.093*sin((2*t-delay)-2.92-j*.48))
      c.translate(-9.91,-2.1)
      shape('M9.6 .55 C13 1 16.3 4.45 14.24 9.68 Q13.9 5.86 9.28 3.52 Q10.6 2.4 9.6 .55',gradient(11,4,14.2,1.1,[ochre,gold,cream,white]),brown,.39)
      brush(9.78,3.26,12.21,3.81,14.64,6.2,14.23,9.48,.47,'#88abb8',.89)
      brush(10,1,12.5,1.6,15,5,14.27,8.96,.49,white)
      brush(10.42,1.25,11.98,1.81,11.67,3.52,10.67,4,.42,ochre)
      brush(10.8,1.59,12.31,1.92,12.02,3.66,11,4.46,.31,cream)
      brush(11.1,2.48,13.51,3.68,14.16,5.61,14.41,8.64,.26,orange)
      halo(11.92,2.64,2.27,sky,.34)
      c.restore()
      for(let q=2;q<5;q++){
        const a=q*1.64,y=-1.83+.08*q*q
        brush(a-.47,y,a+.62,y+.42,a+1.15,y+1.02,a-.17,y+3.57,.27,brown,.77)
        brush(a-.22,y,a+.93,y+.16,a+1.37,y+.82,a+.36,y+3.28,.17,sun,.91)
      }
      c.restore()
    }
    // Carpal scales overlap the first row of finger scales and soften the wrist.
    const palm='M-6.37 -2.37 Q-3.7 -4.65 .05 -4.81 Q3.7 -4.41 5.37 -2.52 Q3.86 -1.47 4.84 -.3 Q3.61 .43 4.57 1.91 Q1.83 4.41 -1.25 3.9 Q-4.47 3.31 -6.53 2.46 Q-4.17 .45 -6.37 -2.37Z'
    shape(palm,radial(-2,-3.82,8,[sun,gold,orange,brown]),null)
    c.save();c.clip(dragonShapes.get(palm))
    for(let j=2;j>=0;j--){
      for(let i=2;i>=0;i--){
        const x=-7.21+i*3.12-(j%2)*1.48,y=-3.14+j*2.57
        scaleAt([x,y-.37],[.59,.02+.06*(j-1)],[0,.39],2-j,.91)
      }
    }
    c.restore()
    brush(-6,-2.6,-2.2,-5.7,1.7,-5.1,4.71,-2.62,.51,cream)
    brush(-6,2.41,-2,4.2,1.98,4.38,4.41,1.7,.54,light)
    brush(-6.28,-2.42,-5.13,-1.13,-4.56,1.09,-6.37,2.43,.77,ochre,.85)
    brush(-6.37,-2.37,-5.55,-1.22,-5.02,1.11,-6.63,2.66,.58,sun,.93)
    brush(-7,-1.79,-4.71,-3.11,-2.38,-1.88,-2.33,.45,.44,gold,.88)
    brush(-7,1.8,-5.32,2.41,-3.12,1.88,-2.33,.45,.32,light,.87)
    grain(-17,-10,33,19,.18)
    halo(2.72,-2.95,4.7,light,.2)
  }
  // A compact haunch folds into a hock, then opens again to the toes.
  // The ankle lags behind the pelvis; the rear pair trail the forefeet.
  function haunchLeg({origin,angle,scale,wrist,turn,far,swing}){
    c.save()
    c.translate(...origin);c.rotate(angle);c.scale(...scale)
    halo(2,2,10,ink,.53)
    const leg='M-5 -4 C-2 -12 8 -8 14 -3 Q21 0 16 7 L12 12 Q17 12 23 9 L31 9 L31 15 Q23 14 17 18 Q8 21 5 16 Q3 12 7 8 Q-7 5 -5 -4Z'
    shape(leg,gradient(7,-8,7,18,[cream,gold,ochre,brown,gold,orange,brown]),wine,.66)
    const thigh='M-6 -4 Q-6 -10 2 -9 Q14 -7 17 0 Q14 6 8 7 Q-4 7 -6 -4Z'
    shape(thigh,radial(3,-5,14,[cream,light,orange,red,wine]),brown,.26)
    brush(-4,2,6,9,9,4,14,8,1.32,cream,.93)
    c.save()
    c.clip(dragonShapes.get(thigh))
    for(let j=3;j>=-1;j--)for(let i=6;i>=-1;i--){
      const x=i*3.32-3+(j%2)*1.61
      const y=-8+j*3.81+.033*x*x
      scaleAt([x,y],[.62,.031*x],[-.019*x,.57],j===0?2:j<2?1:0)
    }
    c.restore()
    brush(-6,-4,-3,-14,14,-6,17,-1,.92,cream)
    brush(-5,2,1,9,12,9,16,.5,.82,light)
    brush(15,2,15,8,6,10,8,15,1.74,wine)
    brush(14,2,13,6,5,10,7,14,.84,cream)
    for(let j=0;j<4;j++){
      const y=1.4*j
      lock([3+j,-6+y],[-2,-10+y],[-6,-7+y],[-11-1.88*j,-18+2*y+2*swing],2.1,j*.36,1+j%2)
      lock([8+j,13],[4,11+y],[-1,19+y],[-6-j*1.5,12+y+3.1*swing],2.13-.28*j,j*.8,1+j%2)
    }
    for(let j=0;j<6;j++){
      c.save()
      c.translate(11.7+j*2.67,15-j*.58)
      c.rotate(-.23)
      shape('M-.54 -2.9 Q1.3 -3.87 3.3 -2.42 L3.57 2.36 Q1.9 3.46 -.4 2.61 Q.78 -.2 -.54 -2.9',gradient(0,-3,0,3,[sun,gold,orange,brown]),brown,.33)
      brush(-.3,-2.79,.72,-2.04,1.23,.84,-.21,2.4,.54,cream,.94)
      c.restore()
    }
    brush(9,14,11,11,22,8,29,10,.68,cream)
    brush(7,17,10,21,22,13,30,15,.75,light)
    halo(9,13,4,orange,.4)
    c.translate(...wrist);c.rotate(turn)
    c.scale(.97,.92)
    talons(.92+(far?.61:0))
    c.restore()
  }
  function neckArc(extent,ray){
    // A thin reflection lifts off the inside of the neck, then tapers
    // back into the scales. It takes longer to follow a mature creature.
    const ref=[]
    for(let j=0;j<=44;j++){
      const s=j/44,u=.065+(extent-.042)*s
      const gap=pow(sin(Math.PI*s),.85)*(5+3.05*phaseIndex+2*sin(2*t-8*s))
      ref.push(B(u,-.96,-gap))
    }
    stroke(ref,light,4,.15+.06*ray)
    stroke(ref,cream,1.14,.72+.25*ray)
    for(let j=0;j<=phaseIndex;j++){
      const s=44*(.48+.09*cos(2*t+j*1.13)+(j-phaseIndex/2)*.217)
      const n=Math.floor(s),q=L(ref[n],ref[n+1],s-n)
      halo(...q,7.9,light,.68)
      star(...q,2.13+1.28*(.5+.5*cos(j*2.9-2*t)),cream,.96)
    }
  }
  // The far limbs emerge from behind the scales and never share the
  // outline of the near limbs. Foreshortening keeps the fingers distinct.
  if(limbs.length){
    neckArc([.172,.318,.506,.722][phaseIndex],.5+.5*sin(2*t-.87))
    if(inView(limbs[0].origin[1],61))foreleg(limbs[0])
    if(limbs[2]&&inView(limbs[2].origin[1],61))haunchLeg(limbs[2])
  }
  // Fin spines rise from the dark side of each rib and stream outwards.
  for(let i=18;i>=0;i--){
    const u=.145+i*.032,h=rank.fin*(1-u)*(.6+.58*rnd(18+i))*(17+4*sin(7*u))
    const a=B(u,.59),d=B(u+.07,.94,h),z=B(u+.038,.94,h*.8)
    if(!inView(a[1],45))continue
    lock(a,B(u+.006,1,h*1.08),z,d,4.8*(1-u*.6),i*.3,0)
    const tip=B(u+.067,1.01,h*.96)
    stroke(curve(B(u,.76),B(u+.02,1,h),B(u+.047,1,h*.41),tip),gold,1.43*(1-u*.52),.82)
  }
  // Layered plates grow directly out of the outer ribs.
  if(stage===2||stage===5){
    for(let j=7;j>=0;j--){
      const u=.16+j*.043,r=(1-j*.078)*(stage===2?19:23)
      const base=B(u,.58),tip=B(u+.038,.9,r),join=B(u+.076,.71)
      const edge=curve(base,B(u+.006,1.18),B(u+.023,1,r*.88),tip)
      const path=new Path2D();path.moveTo(...base)
      path.bezierCurveTo(...B(u+.002,1.28),...B(u+.022,1,r*.77),...tip)
      path.quadraticCurveTo(...B(u+.045,1,r*.22),...join);path.closePath()
      draw(path,gradient(...tip,...base,[cream,light,ochre,wine]),brown,.64)
      for(let h=0;h<4;h++){
        const w=h*.0028
        stroke(curve(B(u+.026+w,.74),B(u+.024+w,.88,r*.38),B(u+.028+w,.88,r*.76),tip),h%2?brown:cream,.58,.9)
      }
      stroke(edge,cream,1.05,.95)
      stroke(curve(B(u+.031,.88),B(u+.03,1.34),B(u+.044,.93,r*.51),tip),sun,.71,.88)
    }
  }
  if(stage>=4){
    // A pair of narrow currents trails the mane. Both strands follow the spine.
    for(let j=0;j<(stage===4?2:3);j++){
      const path=[]
      for(let i=0;i<=64;i++){
        const v=i/64,u=.125+v*(.54+j*.04)
        const drift=sin(v*9.7-2*t+j*1.3+f)*8*cos(v*1.5)
        path.push(B(u,.74,(16+5.35*j+drift*.70)*pow(sin(v*Math.PI),.91)+v*5))
      }
      stroke(path,light,4,.13)
      stroke(path,cream,.85,.86)
      stroke(path.map(p=>P(p,2,.48)),sun,.42,.54)
      const turn=(t*2/TAU+j*.38)%1
      const n=62*turn,k=Math.floor(n)
      star(...L(path[k],path[k+1],n-k),3.1,light,sin(Math.PI*turn)**2)
    }
  }
  // A common, arc-length sampled tail with a soft return at the tip.
  // Caudal barbs splay around the same axis. The roots are welded to ribs
  // and longer barbs retain the direction of the preceding bend.
  function plumes(front){
    if(!inView(450,87))return
    const n=detail?42:31, phase=2*t-.2+f*.22
    const center=B(.968,0),end=B(1,0)
    const wave=sin(phase-.88),tipX=end[0]-6+10*wave
    const plume=(m,span,w,tone,alpha,index)=>{
      const along=phase-.35*m, sign=m<0?-1:1
      const spread=rank.tail*(17.55+1.91*cos(along-1.06))
      const root=front?.684+.044*(m+.42)+.009*sin(index*1.6):.711+.009*cos(index*1.4)
      const L=span*(1.054-root)*(.77+.22*rank.tail)
      for(let j=0;j<=n;j++){
        const u=j/n,h=span*u,d=root+L*u
        const q=d<=1?B(d,0):P(end,(end[0]-center[0])*(d-1)/.032,(d-1)*272)
        const flow=sin(along-4.32*h)
        const fan=m*(4.51+spread*pow(sin(Math.PI*.93*h),2)*h*1.79)
        const taper=ease(.52,1,h)
        const edge=5.2*sign*sin(h*6+index*.45+phase)*u*u
        px[j]=mix(q[0],tipX+20*m+11*sin(phase-5.32+m),.79*taper)+
          fan+edge+5.8*h*flow+sin(8*h-3*t+index*.36)*h*2.34
        py[j]=q[1]-11.3*h*m*m+3.7*m*sin(4*h-phase)*u+
          (3.2*sin(phase-2.8*h+index*.44)+4.2)*u*u
      }
      const path=new Path2D()
      for(let j=0;j<=n;j++){
        const v=j/n,A=max(0,j-1),Z=min(n,j+1),dx=px[Z]-px[A],dy=py[Z]-py[A]
        const bulge=.33+1.04*sin(Math.PI*pow(v,.86))+.16*sin(9*v-phase+.31*index)
        const width=w*bulge*ease(0,front?.24:.15,v)*pow(1-v,.72)/max(.01,sqrt(dx*dx+dy*dy))
        wx[j]=-width*dy;wy[j]=width*dx
        path.lineTo(px[j]+wx[j],py[j]+wy[j])
      }
      for(let j=n;j>=0;j--)path.lineTo(px[j]-wx[j],py[j]-wy[j])
      path.closePath()
      const pigment=[
        [pa[59],pa[60],pa[61],pa[62],pa[63]],
        [pa[64],pa[65],pa[66],pa[67],pa[68]],
        [pa[69],pa[70],pa[71],pa[72],pa[73]]
      ][tone]
      draw(path,gradient(px[0],py[0],px[n],py[n],pigment),null,0,alpha)
      const pen=(v,w,k,a,drift=0)=>silkBand(px,py,wx,wy,n,v,w,k,a*alpha,drift)
      pen(-.52,.43,wine,.47,.19)
      pen(.23,.34,sun,.39,.25)
      pen(.64,.081,cream,.96,-.19)
      pen(-.68,.07,gold,.94,.13)
      pen(-.14,.055,orange,.91,.22)
      if(detail){
        pen(.88,.042,cream,.71,-.07)
        pen(.07,.035,cream,.92,.05)
        pen(-.42,.045,light,.87,-.33)
      }
      const i=Math.floor(n*.64)
      const ax=px[n],ay=py[n]
      const dx=ax-px[n-2],dy=ay-py[n-2],k=1/max(.01,hypot(dx,dy))
      const drift=sin(phase-5.6-.57*m)
      const ex=dx*k,ey=dy*k, length=7.1+2.5*cos(index+.36)+1.57*drift
      const last=[ax+ex*length+ey*drift*2.18,ay+ey*length-ex*drift*2.18]
      const filament=curve([ax,ay],[ax+ex*3.7,ay+ey*3.7],P(last,-ex*2.9+.48*ey,-ey*2.9-.48*ex),last)
      filament.unshift([px[n-2],py[n-2]],[px[n-1],py[n-1]])
      stroke(filament,light,.32,.89*alpha,.91)
      if(Math.abs(m)>.53){
        const r=sign*(3.4+1.85*sin(phase-4+.6*m))
        const wisp=[]
        for(let q=i-8;q<=n;q++){
          const v=(q-i+8)/(n-i+8)
          wisp.push([px[q]+r*1.53*sin(v*2.68),py[q]+2.16*v*v])
        }
        stroke(wisp,light,.33,.79*alpha)
      }
      if(front){
        const u=n*(.42+.45*(.5+.5*sin(phase-2.63+m))),j=Math.floor(u)
        const spark=[mix(px[j],px[j+1],u-j),mix(py[j],py[j+1],u-j)]
        halo(...spark,6.04,light,.29)
        if(index===11||index===3)star(...spark,1.77,gold,.87*pow(.5+.5*cos(phase-3.69+m*5),5))
        halo(px[n],py[n],5.32,gold,.37)
      }
    }
    if(!front){
      for(let j=0;j<9;j++){
        const m=(j-4)/4
        if((stage===0&&j%2)||(stage===1&&(j===1||j===7)))continue
        plume(m,.964-.274*m*m+.064*cos(j*2.21),5.6-1.48*m*m,j%2,.93,j)
      }
    }else{
      if(stage>0)plume(-.57,.8,4.39,1,.97,11)
      if(stage>0)plume(.58,.84,4.54,1,.96,7)
      plume(.22,.927,3.77,1,.97,3)
      plume(-.15,1.042,3.35,2,.97,1)
      if(stage>=4){plume(-.85,.81,3.38,2,.86,13);plume(.87,.79,3.57,2,.94,14)}
    }
  }
  plumes(false)
  stripe(0,.81,0,2.08,ink)
  stripe(0,.81,0,2,ochre)
  stripe(0,.81,.145,1.59,brown)
  // Curved ventral scutes catch light reflected off the central vortex.
  for(let i=44;i>=0;i--){
    const u=i/58
    if(!inView(bones[Math.round(u*steps)].p[1],22))continue
    const p=[B(u,-.98),B(u+.014,-.97),B(u+.022,-.78),B(u+.013,-.34),B(u-.003,-.38)]
    const q=new Path2D()
    q.moveTo(...p[0]);q.lineTo(...p[1]);q.quadraticCurveTo(...p[2],...p[3]);q.lineTo(...p[4]);q.closePath()
    draw(q,gradient(...p[0],...p[3],[pa[74],pa[75],pa[76],pa[77],pa[78],pa[79]]),brown,.34)
    if(stage===2||stage===5||detail){
      stroke(curve(B(u+.006,-.97),B(u+.014,-.8),B(u+.013,-.73),B(u+.003,-.56),7),ochre,.28,.56)
      stroke(curve(B(u+.004,-.96),B(u+.009,-.8),B(u+.012,-.77),B(u+.001,-.56),7),gold,.38,.81)
    }
    stroke(curve(B(u+.002,-.94),B(u+.01,-.79),B(u+.006,-.61),B(u,-.44),7),cream,.62,.73)
  }
  const pts=(v,a=0,z=1)=>{
    const list=[]
    for(let i=Math.floor(a*steps);i<=Math.floor(z*steps);i++){
      const {p,n,w}=bones[i]
      list.push(P(p,n[0]*w*v,n[1]*w*v))
    }
    return list
  }
  // Each overlapping scale is projected into the spine's local tangent plane.
  // At the crown the scales are deepest. At the rim only thin edges show.
  const rows=[-.497,-.324,-.134,.069,.276,.48,.654,.8,.909]
  // The moving reflection follows the curvature of each rib. Resolve it on
  // a few neighboring scales, keeping the shadow between the rows.
  const key=(u,v,n)=> {
    const turn=.25*n[0]-.67*n[1]
    const roll=.29+.193*sin(2*t-6.82*u)+.119*turn
    const band=b(v-roll,.259)
    const a=.5+.5*cos(14.61*u+2*t+f+1.17*turn-.61*v)
    return band*(.084+.916*a**5)
  }
  for(let i=55;i>=0;i--){
    if(i===51)plumes(true)
    if(!inView(bones[Math.round(i*.01423*steps)].p[1],25))continue
    for(let j=rows.length-1;j>=0;j--){
      const u=.0005+(i+.5*(j%2)+.046*sin(i*1.03+j*.6))*.01423
      const v=rows[j]+.08*sin(12*u-2*t)*(1-Math.abs(rows[j]))
      const p=B(u,v),p2=B(u+.023,v),n=bone(u).n
      const fc=.312*bone(u).w*(.92+.09*rnd(j*64+i))*(1-.47*pow(Math.abs(v),3))
      const k=[0,0,1,2,2,2,1,1,0][j]+(rnd(i*69+j)>.71?1:0)
      const fade=i<=51?1-ease(.694,.751,u+.058*Math.abs(v-.2)):1-ease(.731,.78,u)
      scaleAt(p,[(p2[0]-p[0])*.099,(p2[1]-p[1])*.099],[n[0]*fc*.11,n[1]*fc*.11],k,fade,true)
      // Only the scales turning towards the key light catch a moving crescent.
      const ray=key(u,v,n)*fade
      if(ray>.106&&u<.747){
        const root=B(u+.012,v-.15),tip=B(u+.0231,v),l=ray*(.41+.59*rnd(i*61+j))
        stroke(curve(root,B(u+.016,v-.13),B(u+.021,v-.076),tip,7),white,.7,l)
        if(l>.2)halo(...B(u+.018,v-.06),2.93,sun,.81*l)
      }
    }
  }
  stripe(.39,.752,.98,.053,light,.64)
  const glaze=(v,w,n,k,a)=>{
    const path=pts(v,0,.791)
    for(let i=n;i>0;i--)stroke(path,k,w*i/n,a*(1-.6*i/n),.48,0,.83)
  }
  glaze(-.35,8,6,wine,.12)
  glaze(-.492,3,4,dusk,.16)
  glaze(-.91,3.1,4,sky,.18)
  glaze(.241,7,5,sun,.063)
  glaze(.696,5,4,orange,.082)
  glaze(.865,3.4,4,brown,.13)
  for(const v of [-.99,-.536,.945]){
    const p=pts(v,0,.769)
    stroke(p,v<-.7?cream:gold,v===-.536?.84:1.1,.83,.88)
  if(stage===2||stage>=4){
    const rim=pts(.96,.087,.704)
    stroke(rim,stage===2?cream:"#f8ce72",1.25,.9)
  }
  }
  for(let i=0;i<32;i++){
    const u=i*.023+.015,n=bone(u).n,v=.29+.193*sin(2*t-6.82*u)+.119*(.25*n[0]-.67*n[1]),e=key(u,v,n)
    halo(...B(u,-.36),7,wine,.31)
    halo(...B(u,.7),7,orange,.145)
    halo(...B(u,.99),9,orange,.31)
    if(i%4===0)stroke(pts(.98,u,u+.08),cream,1.21,.48+.49*e)
    if(e>.07){
      c.save();c.globalCompositeOperation='lighter'
      halo(...B(u,v),8-3*u,gold,.5*e**2)
      halo(...B(u,-.84),6,sky,.31*e**2)
      if(i%7===1)star(...B(u,v),2.67,light,e**2)
      c.restore()
    }
  }
  for(let i=0;i<3;i++){
    const m=(t*2/TAU+i/3)%1,u=.722-.61*m
    stroke(curve(B(u,.86),B(u+.03,.84),B(u+.06,.85),B(u+.09,.85)),sun,1.07,sin(Math.PI*m)*.83)
    halo(...B(u,.87),9,gold,sin(Math.PI*m)*.56)
    halo(...B(u,.23),15,light,sin(Math.PI*m)*.27)
  }
  // Sweep of the cool sky along the inside of the neck.
  for(let j=0;j<3;j++){
    const points=[]
    for(let i=0;i<=32;i++){
      const u=.176+i*.014+.018*j, g=sin(i*.52-2*t+.35*j)
      points.push(B(u,-1.06,-1.17-j*1.48-g*(1+.52*j)))
    }
    stroke(points,j?gold:cream,j?.2:.43,.4)
  }
  // Within a realm the same scales open a line of reflected light,
  // neck first. This neither changes the pigment bank nor adds new regalia.
  if(stage>0){
    const extent=[.172,.318,.506,.722][phaseIndex]
    const ray=.5+.5*sin(2*t-.87)
    const rib=pts(.193,.075,extent)
    stroke(rib,light,3.5,.115+.17*ray)
    stroke(rib,cream,.62,.43+.23*ray)
    for(let j=0;j<29;j++){
      const u=.081+j*.023
      if(u>=extent)break
      const w=(.61+.38*pow(.5+.5*cos(3*t+10*u),4))*ease(0,.04,extent-u)
      const p=B(u,.19)
      halo(...p,4.8,light,.53*w)
      stroke(curve(B(u,.01),B(u+.008,.07),B(u+.013,.26),B(u+.005,.4),7),cream,.98,w)
      if(j%3===0)orb(...B(u+.009,.19),.91,.76,white,.84*w)
    }
    const pt=B(extent-.011,.19)
    halo(...pt,8,sun,.39+.43*ray)
    star(...pt,2.25+1.28*ray,cream,.9)
    if(!limbs.length)neckArc(extent,ray)
    if(phaseIndex===3){
      const u=.713-.63*((2*t/TAU+.15)%1)
      halo(...B(u,.18),10,cream,.55*sin(Math.PI*(u-.083)/.63))
      stroke(pts(.18,u,u+.034),cream,1.24,.86)
    }
  }
  if(limbs[1]&&inView(limbs[1].origin[1],61))foreleg(limbs[1])
  if(limbs[3]&&inView(limbs[3].origin[1],61))haunchLeg(limbs[3])
  for(let i=0;i<7;i++){
    const u=.143+.037*i, h=rank.fin*(9+12*(1-u)*rnd(i+3))
    lock(B(u,.88),B(u+.02,1,h*.7),B(u+.076,.93,h*.65),B(u+.121,1,h*.62),3.75-i*.24,i*.9,i%2+1,.91)
  }
  if(top<332){
  c.save();c.translate(x0,y0);c.rotate(rot)
  const blow=.5+.5*sin(t*2-.7+f)
  const toss=sin(2*t-1.32+f)
  // A short hand-painted highlight and its warm occlusion shadow.
  const trace=(s,width,col,a=1)=>shape(s,null,col,width,a)
  const fang=gradient(0,-2,0,6,[pa[80],pa[81],cream,pa[82]])
  // The beard and swept cheek locks have their own delayed tip motion.
  function tuft(A,D,E,F,w,z,shade){
    const ends=detail?6:3
    for(let i=0;i<ends;i++){
      const n=i/ends,r=rnd(i*1.341+z)
      const sway=sin(3*t+z+n*2.55),dy=(n-.5)*w
      const g=curve(P(A,0,.36*dy),P(D,.8*dy,dy*.89),P(E,1.7*dy,dy*1.67+.41*w*sway),P(F,(r-.5)*w*2+3*sway,dy*2+w*.47*sin(2*t+z-n)),28)
      stroke(g,i%4===0?ochre:i%2?shade:light,.12+.23*r,.29+.51*r)
    }
  }
  // The breath leaves between the fangs, reaches the moving air outside
  // the muzzle, then unrolls towards the central arc. Delay grows with distance.
  const breathPhase=2*t-.78+f
  function breathe(){
    const wave=(u)=>pow(.5+.5*sin(breathPhase-2.14*u),3.3)
    const arc=(u,v)=>{
      const curl=sin(2*t+f-4.94*u),h=u*u
      const x=27.5+(38+28*growth)*u-4.41*h*h+v*h*4.3
      const y=4.32+1.56*blow +u*(4.25+.6*toss)+h*(17-54*(rot+.22)+4.8*sin(2*t-.87))+
        u*(1-u)*(21*curl-1.68)+v*u*(12+3.7*cos(5.4*u-2*t))
      return [x,y]
    }
    if(wave(.42)+release+wave(.87)<.014)return
    const beams=(offset,phase,dist)=>{
      const path=[]
      for(let k=0;k<=34;k++){
        const u=k/34*dist
        const v=offset+.34*sin(2*t-6.63*u+phase)+.127*cos(4*t-8.41*u+phase*2)
        path.push(arc(u,v))
      }
      return path
    }
    c.save();c.globalCompositeOperation='lighter'
    for(let i=0;i<2+Math.min(2,phaseIndex);i++){
      const p=beams((i-1.55)*.44,i*1.84,.94+.07*sin(i*4))
      const shade=gradient(...p[0],...p[34],Array.from({length:6},(_,q)=>{
        const u=q/5
        return color(i===1?cream:sun,wave(u)*(.93-.22*u)*(1-ease(.64,1,u)))
      }))
      stroke(p,shade,4.37-.44*i,.078,.34,.06)
      stroke(p,shade,1.22,.146,.24,.01)
      stroke(p,shade,i===1?.52:.27,i===1?.82:.57,.45,.01)
    }
    // A thin wisp peels off and bends back in the slower air above the stream.
    const drift=sin(2*t+f-1.95)
    const start=arc(.36,-.06),turn=arc(.85,-.04)
    const q=curve(start,P(start,18,-1.15+drift*6.37),P(turn,6,-11),P(turn,2.55,-.41),24)
    q.push(...curve(q[24],P(turn,.22,5.5),P(turn,-9,-.7),P(turn,-3,-3.65),19).slice(1))
    const glimmer=wave(.79)
    stroke(q,light,1.93,.078*glimmer)
    stroke(q,cream,.34,.51*glimmer)
    // A few larger motes lift from the leading edge of the exhalation.
    // Their roll follows the filaments, with a different drift per mote.
    for(let j=0;j<13;j++){
      const z=rnd(j+3.83),u=(t*6/TAU+z+.17*j)%1
      const a=wave(u)*sin(Math.PI*u)**.77
      if(a<.018)continue
      const h=.34+.48*rnd(7*j+12)
      const [x,y]=arc(u,(rnd(j*3)-.5)*1.91+.39*sin(4*u-2*t+.77*j))
      halo(x,y,6.1*h,orange,.84*a)
      halo(x,y,3.12*h,sun,.56*a)
      orb(x,y,h,h*.88,cream,.91*a)
      if(j%4===1)star(x,y,h*1.95,light,a*.69)
    }
    for(let i=0;i<9;i++){
      const u=.04+.096*i
      halo(...arc(u,0),6.7+9*u,orange,wave(u)*.161*(1-u),.61)
    }
    c.restore()
  }
  if(stage>0)breathe()
  // Long far whisker makes a separate loop behind the muzzle.
  const plumeLag=.76*sin(2*t-2.95+f)+.24*cos(3*t-2)
  const trail=curve([30,-6],[56,-20+4*toss],[55,14+7.1*toss],[72,2+4.2*plumeLag],35)
  const farTip=trail[35]
  const exit=trail[34],returnLag=sin(2*t-4.77+f)
  trail.push(...curve(farTip,P(farTip,(farTip[0]-exit[0])*5.5,(farTip[1]-exit[1])*5.5),[81,-11+4.3*plumeLag],[87.11+2*plumeLag,-7+4.78*returnLag],16).slice(1))
  stroke(trail,brown,1.17,.78,1)
  stroke(trail.slice(1).map(p=>P(p,0,-.24)),gradient(...trail[0],...trail[51],[light,cream,gold,sun]),.78,.95,1)
  stroke(trail.slice(2,43).map(p=>P(p,0,-.49)),white,.207,.93)
  // The antler follows the brow line, with a single continuous rearward beam.
  // Forks grow out of its upper ridge; both antlers turn rigidly with the skull.
  function horn(back){
    c.save()
    c.translate(back?-4.9:-10.9,back?-11.7:-11.05)
    const turn=sin(2*t+f-.74)
    c.rotate(back?.351+.012*turn:-.018)
    const growth=[.51,.72,.85,.95,1.035,1.104][stage]
    c.scale(growth*(back?.647:.995),growth*(back?.95:1))
    plate('antler '+stage+':'+back,-76,-66,84,78,()=>{
      const edge=back?wine:brown,spine=back?light:cream
      const tip=stage===0?[-40,-37]:stage<3?[-57,-42]:stage===3?[-61,-46]:[-67,-48]
      if(back){tip[1]-=stage===0?1:6}
      const curve0=stage===0?[[0,1],[-10,-20],[-30,-13],tip]:
         [[0,2],[-17,-27],[-51,-12],tip]
      // A smooth, slightly flattened cross section. Fine striations bend with
      // the branch rather than intersecting the long edges at the fork.
      function limb(path,r,main=false){
        const N=40,steps=curve(...path,N),ribs=[]
        for(let i=0;i<=N;i++){
          const f=i/N,A=steps[max(i-1,0)],Z=steps[min(i+1,N)]
          const vx=Z[0]-A[0],vy=Z[1]-A[1],inv=1/hypot(vx,vy)
          const swell=main?1+.14*b(f-.31,.083)+.15*b(f-.61,.084):1+.095*b(f-.15,.21)
          const w=r*pow(1-f,.76)*swell*(1+.022*cos(41*f))
          ribs.push([steps[i],[vy*inv*w,-vx*inv*w]])
        }
        function point(i,v){
          const [p,n]=ribs[i]
          return P(p,n[0]*v,n[1]*v)
        }
        function inlay(l,h,col,a=1,from=0,to=N){
          const q=new Path2D()
          for(let i=from;i<=to;i++)q.lineTo(...point(i,l))
          for(let i=to;i>=from;i--)q.lineTo(...point(i,h))
          q.closePath();draw(q,col,null,0,a)
        }
        function vein(d,w,col,a=1,start=0,end=N){
          const pts=[]
          for(let i=start;i<=end;i++)pts.push(point(i,d+.044*sin(i*.34+d*11)))
          stroke(pts,col,w,a,.025,.01)
        }
        inlay(-1,1,edge)
        inlay(-.91,.87,gradient(...path[0],...path[3],[dark,orange,gold,light,spine]))
        inlay(-.82,-.3,back?orange:sun,.85)
        inlay(-.51,.12,light,.54)
        inlay(.24,.76,ochre,.59)
        inlay(.65,.87,edge,.38)
        vein(-.92,.44,cream,.95)
        vein(-.61,r*.34,spine,back?.53:.88)
        vein(-.31,.39,white,.89,6)
        vein(.63,.38,sun,.85)
        vein(.21,.32,brown,.73)
        for(let i=0;i<9;i++){
          const v=-.79+i*.185
          vein(v,.12+.1*rnd(i*5),i%2?cream:edge,.52,1+i%4,38-i%7)
        }
        if(main)for(let i=4;i<29;i+=3){
          const q=point(i,-.7),z=point(i+1,.81),m=point(i+2,.06)
          stroke(curve(q,m,m,z,9),i%3?brown:light,.3,.41)
          stroke(curve(P(q,-.25,-.15),P(m,-.25,-.15),P(m,-.25,-.15),P(z,-.25,-.15),9),cream,.19,.78)
        }
        if(back)inlay(-1,1,ink,.22)
        return steps
      }
      const atU=u=>bez(...curve0,u)
      const forks=[]
      if(stage>=1){
        const origin=atU(stage===1?.424:.38)
        const end=[stage>=4?-25:-27,[-28,-40,-43,-44,-47,-49][stage]]
        forks.push([origin,P(origin,-14,-8),P(end,5,13),end,4.3])
      }
      if(stage>=2){
        const origin=atU(.69)
        const end=stage>=4?[-51,-49]:[-47,-43]
        forks.push([origin,P(origin,-11,-7),P(end,7,11),end,3.52])
      }
      if(stage>=3&&!back){
        const origin=atU(.52)
        forks.push([origin,P(origin,-10,0),[-42,-14],[-55,-24],2.57])
      }
      if(stage>=4&&!back){
        const p=bez(...forks[0].slice(0,4),.47)
        forks.push([p,P(p,-6,-4),[-37,-38],[-38,-46],2.56])
      }
      if(stage===5){
        const p=bez(...forks[1].slice(0,4),.5)
        if(!back)forks.push([p,P(p,-4,-3.5),[-59,-43],[-60,-55],2.47])
        const q=atU(.207)
        forks.push([q,[-15,-20],[-3,-22],[-7,-37],3.74])
      }
      for(const [A,D,E,F,w] of [...forks].reverse())limb([A,D,E,F],w)
      limb(curve0,stage===0?6.62:6.33,true)
      for(const [A,D,E,F,w] of forks){
        if(w<2.6){
          // Inner spurs share the parent ridge. Keep their glint inside the junction.
          const m=bez(A,D,E,F,.55)
          stroke(curve(P(A,-.36,1.21),P(A,-.68,-.56),L(A,D,.71),m),light,.83,.8)
          continue
        }
        const end=bez(A,D,E,F,.37)
        stroke(curve(P(A,5.5,2.15),P(A,-1.2,1),L(D,A,.48),end),sun,.46*w,.69)
        stroke(curve(P(A,4.5,2.9),P(A,-2.4,.25),P(A,-5,-4),end),ochre,.21*w,.67)
        stroke(curve(P(A,3.6,1.35),A,L(A,D,.59),end),cream,.49,.86)
      }
      halo(-2,0,9,wine,.5)
      brush(-12,-15,-8,-10,-3,-10,3,-1,1.07,spine,.88)
      brush(-9,-6,-6,-9,-3,-7,4,-3,.92,light,.84)
    },7)
    if(!back&&stage>=1){
      const s=.28+.46*(.5+.5*cos(2*t+f))
      const glint=bez([0,2],[-17,-27],[-51,-12],stage<3?[-57,-42]:stage===3?[-61,-46]:[-67,-48],s)
      halo(...glint,5,cream,.31)
      star(...glint,1.43,cream,.42+.21*cos(t*2))
    }
    c.restore()
  }
  horn(true)
  for(let j=0;j<5;j++){
    lock([9-j*2,-9],[6-j*2,-16],[-7,-12-j],[-14-j*2,-23+1.4*j+1.33*toss],2.38,j*.31,1+j%2)
  }
  // Face-framing mane: arcs of different lengths fall behind the jaw.
  for(let j=0;j<13;j++){
    const u=j/12,dy=sin(t*2+u*5+f)*5.6
    const x=-51-28*rnd(5*j+2)-6*blow
    const y=-27+u*47+dy-4*cos(8*u)
    lock([-5,-11+u*22],[-32,-19+u*31],[-44,y+9+6*sin(j*.66)],[x,y],4+2.3*rnd(j+3),2+u*5,j%3,.99)
  }
  if(stage>0){
    tuft([-19,-8],[-42,-33],[-61,-12-5*blow],[-88,-21+6*toss],4.78,.56,sun)
  tuft([-17,-2],[-35,-21],[-66,4+7*toss],[-90,-8+5*toss],6.61,1.79,cream)
  }
  // A dark crescent behind the ear unites the root of the mane and neck.
  shape('M-9 -13 Q-32 -17 -47 2 C-39 -1 -37 4 -30 10 Q-33 12 -39 16 Q-35 16 -25 14 C-14 16 -6 8 2 10Z',gradient(-26,-10,-20,20,[red,ochre,brown,wine,brown]),null)
  for(let j=0;j<8;j++){
    const u=j/7,dy=sin(2*t+u*4.4)*4.6
    lock([-15,-11+u*18],[-28,-22+u*19],[-48,-5+u*26+dy],[-69-12*rnd(j),-15+u*46+dy],4.58+1.46*rnd(j),-1+u*4,1+j%2,.98)
  }
  // The long outer locks have a slower arc than the hairs on the brow.
  for(let j=0;j<(stage===0?0:stage>=4?5:4);j++){
    const dy=sin(2*t+j*.65+f)
    lock([-9,-10+j*2],[-33,-36+4*j],[-63,-9+8*dy+2*j],[-86-j*4,-23+j*5+8*dy],3.54-j*.41,.6+j*.72,1+j%3)
  }
  for(let j=0;j<(stage===0?0:3);j++){
    const p=curve([-19,-14],[-41,-29+3*j],[-62*rank.hair,-8+7*toss],[-16+(-71+4*j)*rank.hair,-21+3*j+4*toss],30)
    lightStroke(p,.48+j*.11,light,.68)
  }
  halo(-35,-14,15,orange,.17)
  horn(false)
  for(let j=0;j<6;j++){
    const m=j/5
    lock([-3,-9-m*3],[-15,-13-m*9],[-18,-7-m*8],[-33-12*m,-19+4*m+3*toss],1.86+m*.62,.9*m+1.1,1+j%3)
  }
  // Slender pointed ear with a recessed fold and a fine rim.
  const listen=pow(.5+.5*cos(t+f-3.515),23)
  c.save()
  c.translate(-14,-6);c.rotate(.061*current+.117*listen);c.translate(14,6)
  plate('pinna',-48,-17,42,21,()=>{
  shape('M-9 -9 C-22 -18 -34 -6 -46 -14 C-39 -4 -31 2 -16 -.4 Q-12 -2 -9 -9',gradient(-26,-12,-24,0,[cream,gold,ochre,pa[97],orange]),brown,.57)
  shape('M-39 -10 C-30 -6 -24 -12 -15 -8 Q-20 -3 -29 -4Z',radial(-22,-6,13,[ink,wine,ochre]),gold,.42)
  brush(-45,-13,-35,-6,-25,-15,-15,-10,.92,sun)
  brush(-38,-9,-32,-7,-22,-7,-17,-9,.56,light)
  brush(-39,-10,-33,-6,-29,-3,-21,-5,.74,orange)
  for(let i=0;i<8;i++){
    const r=rnd(12*i)
    brush(-16.3,-6.67,-23,-5.98+i*.35,-29-r*6,-4.72+i*.53,-40-r*3,-11.7+i*.66,.19+r*.21,i%2?light:ochre,.76)
  }
  brush(-36,-5.14,-31,.1,-26,1.9,-18,.46,.55,silk,.71)
  brush(-44.12,-12.48,-37.71,-7.11,-35.2,-3.12,-28.45,-2.83,.47,sky,.74)
  brush(-35.24,-8.34,-26.91,-6.52,-23.61,-9.39,-18.43,-7.43,.33,orange,.67)
  })
  c.restore()
  // Open mouth in three planes. Inner tissue stays behind articulated jaw.
  shape('M-13 -4 Q0 -14 20 -4 L34 -2 C30 0 26.6 4.8 27 8.4 L32 11 L18 15 L-9 10Z',radial(14,3,18,['#170d18','#380e18','#701822','#c74824']),ink,.45)
  brush(9,5.79,15,-1,28,-1,33,-1,1.15,'#9e4f42',.69)
  for(let i=0;i<5;i++)brush(16+i*2.41,2,14+i*2.5,4,15+i*2.2,4,15+i*2.42,7,.44,'#95384a',.41)
  halo(27,5,6,'#e33e28',.21+.39*release)
  halo(31,4.52,9,gold,.43*release,.57)
  shape('M10 6 Q22 10 28 4.42 Q25 10 11 10Z',gradient(15,6,17,9,['#ff9957','#ca3240',wine]),ruby,.36)
  brush(12,7,22,7.6,26,5.8,28,4.4,.61,'#ffb778')
  halo(26.47,5.12,6.41,ember,.32*release)
  brush(22.14,6.36,25.91,6.09,27.45,5.43,28.18,4.72,.4,sun,.31+.53*release)
  tuft([7,11],[-5,29],[-21,17+7*blow],[-46,33+4*toss],6.4,2.77,silk)
  c.save();c.translate(5,5);c.rotate(-.028+.171*blow+.048*nod+.016*release);c.translate(-5,-5)
  // Chin, underlip, recurved teeth and beard.
  for(let j=0;j<8;j++){
    const x=30-j*1.54, dy=3.9*sin(t*3-j*.4)
    lock([x,11],[x+1.5,20],[x-10+dy,20+j*1.5],[x-12-j*4,29+dy+j*.52],2.28-j*.13,j*.43,j%3+1)
  }
  shape('M-6 9 C11 9.25 17 11.21 28 7 Q33 4.4 35 7.8 C35.7 10.5 32.2 11.4 33 13 Q31 17 21.12 15.1 C10.2 12.57 4.24 20.74 -8 14Z',gradient(21,7,23,16,[ruby,red,light,'#f2bb53',ochre,wine]),brown,.51)
  const tooth=(x,y,w,h,up=false)=>{
    c.save();c.translate(x,y);c.scale(w/4,h/7*(up?-1:1))
    shape('M-1.96 -.49 Q-1.62 3.65 -3.81 7.22 Q.96 5.1 1.69 -.46Z',fang,'#6d2b20',.41)
    brush(-1.81,-.21,-1.8,2.7,-2,4.56,-3.5,6.8,.67,'#904031',.66)
    brush(-.41,-.21,.32,1.15,-1.39,4.92,-3.6,7,.51,'#b6dbe2',.8)
    brush(-1.9,.12,-.7,.86,1.11,.72,1.57,.23,.61,'#a76935',.7)
    brush(1.11,.22,1.06,2.17,-.71,4.8,-3.22,6.76,.54,cream)
    c.restore()
  }
  tooth(29.8,8.33,3.18,5.61,true)
  tooth(24.5,9.11,2,2.77,true)
  tooth(20.98,9.65,1.72,2.43,true)
  tooth(17.49,9.87,1.4,1.82,true)
  brush(4,9,18,14,34,4,34.18,8.86,1.43,pa[98],1,.63)
  brush(7,10.5,19,13.48,30,7,34.46,9,.68,sun)
  brush(16,13.6,24,14.65,29,16.1,33,10.18,.66,light)
  for(let j=0;j<6;j++){
    const x=24+j*1.68
    lock([x,12.48+sin(j*.71)*.8],[x+1,18.8],[x-3,23-j*1.32],[x-22+j*2.11+3*toss,25-j+4*blow],1.95,j*.4+1,j%2+2)
  }
  tuft([27,14.12],[24,18],[23,26+3*toss],[-4+4*toss,29+6*blow],3.3,.3,sun)
  shape('M19 13.88 Q22 11.1 32.88 10.08 C32 12.42 30.67 13.85 28.26 13.32 Q25.7 14.67 23.22 13.6Z',gradient(24,10,25,14,[gold,pa[99],pa[100]]),null)
  brush(17,14.14,24,10.84,32,12.8,34,9.51,.66,light)
  brush(21,12.39,27,11.56,30,13.94,32,11.97,.45,cream)
  brush(22,13.5,27,12.71,29,16,31.8,13,.36,sun)
  brush(10,12.57,14,11.99,26.7,9.77,33,9.2,1.41,light,.99)
  brush(18.47,12,26.34,9.51,31.91,9.64,33.7,8.78,.42,cream,.97)
  for(let i=0;i<7;i++){
    const x=13+i*2.55
    brush(x,11.7-i*.25,x+1,12,x,12.8,x-.7,13.5,.21,ochre,.71)
  }
  c.restore()
  // Broad cheek and a separate plane for the snout.
  plate('muzzle',-30,-17,74,34,()=>{
  const skull='M-28 -1 C-23 -6 -20 -13 -12 -13 C-8 -15 1 -14 8 -10.3 Q12 -9 15 -7.18 Q21 -6 25 -9.4 C30 -14.6 37 -12 39 -8.7 Q41 -3 37.72 -1.25 Q35.74 .46 30 -.9 C23 -.55 15.5 1.85 12.12 6.36 Q6 14 -4 14.3 Q-14 14 -25 6 L-19 3Z'
  shape(skull,radial(-4,-9,24,[pa[101],pa[102],pa[103],pa[104],pa[105]]),brown,.55)
  c.save();c.clip(dragonShapes.get(skull))
  for(let i=0;i<8;i++)for(let j=0;j<4;j++){
    const x=6-3.78*i-1.91*(j%2), y=-9+3.97*j+.009*x*x
    scaleAt([x,y],[-.57,.135],[.11,.48],j<2?2:1,.82)
  }
  halo(-4,1,15,orange,.37)
  halo(-15,6,13,brown,.37)
  c.restore()
  shape('M-6 -6 Q8 -16 15 -7.33 Q22 -6.36 27 -10 L37 -7 L33.51 -1.1 Q15 1.35 11.5 7.3 Q4 10 -2 12 C8 4 1 3 -6 -6Z',gradient(14,-10,17,3,[light,gold,ochre,red,pa[106]]),null)
  brush(10,-8.3,17,-4,21,-5.4,29,-10,1.64,sun)
  brush(18,-5.6,19,-3.5,23,-4,23.3,-6.34,.47,brown)
  brush(15,-6.9,18,-3.1,19,-3.56,22,-4.9,.39,cream)
  for(let i=0;i<3;i++){
    brush(15.7+3*i,-6.5-i*.22,17.46+3*i,-6.68-i*.2,18.15+3*i,-4,18+3*i,-3.89,.74,ochre)
  }
  for(let j=0;j<4;j++){
    const x=13+j*3.18,y=-5.8-.135*j*j
    brush(x,y,x+.84,y-2.41,x+1.77,y+1.89,x+3.24,y+1.64,.64,pa[107],.77)
    brush(x+.39,y-.1,x+.96,y-2.64,x+2.21,y+1.07,x+3.6,y+1.4,.29,sun,.95)
  }
  // Sculpted upper lip and nose with a cool reflection underneath.
  shape('M9 7.1 C13.7 -.11 19.8 -2.61 25.3 -5.8 Q25.2 -11.5 31 -12.35 C35.7 -12.53 39 -11 40 -7 C41.7 -.2 37 -1.26 35 -.92 Q32 -2.07 26 -.61 Q16.8 .43 9 7.1Z',radial(32,-11,12,[sun,light,orange,pa[108],brown]),brown,.5)
  shape('M27 -6.68 C28 -11.68 36.2 -12.6 37.56 -7.55 Q37.4 -4.6 32 -4.47 Q29 -3.6 27 -6.68',radial(34,-6.7,7,[ink,wine,ochre,gold]),light,.49)
  shape('M30 -6.31 Q32 -9.99 35.34 -8.14 Q37 -6.97 34 -6.16 Q29 -5.1 30 -6.31',ink,null)
  brush(28.12,-6.7,29,-11,37,-12,37.31,-7.57,.78,cream)
  brush(29.9,-6.31,31.8,-9.71,34,-9.77,36,-8.16,.54,orange)
  brush(33,-11.7,38.15,-11.78,39.3,-7.59,39.3,-6.1,.92,cream)
  brush(25,-6.6,26.41,-7.8,24.84,-12.2,32.6,-12.34,.63,white)
  brush(31,-10.93,28,-8.17,29.2,-5.83,30.5,-5.52,.45,sun)
  brush(29,-5.71,31,-7.26,36.28,-4.04,37.84,-7.7,.62,pa[109])
  brush(31,-5.47,33,-4.78,36,-4.87,37.8,-7.42,.33,cool)
  for(let j=0;j<16;j++){
    const x=22+5.43*rnd(j*.87), y=-3.33+1.1*rnd(j)-.43*(x-22)
    orb(x,y,.19,.115,ink,.56)
    orb(x+.11,y-.19,.19,.14,cream,.73)
  }
  for(let j=0;j<3;j++){
    const x=21.67+j*1.42
    brush(x,-3.31-j*.5,x+.3,-6.36-j*.6,x+3,-4.38,x+4.91,-8.26,.28,light,.92)
  }
  tooth(34.98,-1.29,4.4,7.4)
  tooth(29,-1.32,2.27,3.07)
  tooth(25.79,-.65,2.17,2.88)
  tooth(22.47,.23,2.32,3.63)
  tooth(18.45,1.56,2.67,4.18)
  tooth(15.36,3.4,1.68,2.03)
  brush(8,9,16,-1.61,31,-4.01,38.37,-1.45,2.11,ruby)
  brush(8,8,17,-2,31.31,-5.11,39.3,-2.17,1.07,light)
  brush(11,6,19,-.87,31,-4,39,-1.51,.31,pa[110])
  halo(16,.31,6,orange,.23,.58)
  brush(6,9,13,.9,20,-3.29,26.2,-3.26,.6,cream)
  brush(9,4.25,14,-.1,23,-7.18,25.6,-6.97,.65,gold)
  // The short arc of pressure folds above the fangs turns towards the nose.
  for(let j=0;j<7;j++){
    const x=14.3+1.83*j,y=1.43-.65*j
    brush(x,y,x+1.23,y-1.24,x+1.23,y-1.68,x+1.06,y-2.12,.15,ochre,.82)
    brush(x+.32,y-.055,x+1.5,y-1.09,x+1.51,y-1.61,x+1.38,y-2.09,.105,cream,.79)
  }
  brush(26.87,-7.24,26.33,-3.29,32.48,-3.78,36.77,-5.74,.48,light,.86)
  brush(37.79,-9.31,39.1,-7.05,38.71,-4.26,35.47,-3.11,.34,sky,.89)
  grain(11,-13,29,17,.26)
  },13)
  halo(34,2.82,6.59,gold,.49*release)
  halo(36,4.4,4.9,cream,.4*release,.49)
  // The tear line, iris and glint share an eyelid mask. Keep the pupil
  // round through the blink and occlude it from above.
  for(let j=0;j<6;j++){
    const u=j/5
    lock([-6-j,3+j*.69],[-21+7*u,12+6*u],[-27,4+11*u],[-34-20*u,11+16*u+5*toss],4.25-j*.22,-.2+j*.34,j%3+1)
  }
  shape('M-9 -3 Q-1 -5 13 -3 Q12 .5 7.13 2.59 Q3.7 3.94 3 7 Q.7 12.11 -10 14 C-6.5 12.46 -7.24 9.41 -12 9.44 Q-20 9.07 -25 12 Q-20 6 -16 5.1 Q-21 5.5 -28 3.63 Q-15 3 -9 -3',gradient(-9,-2,-7,14,[red,brown,pa[111],orange,wine]),brown,.39)
  shape('M-21 4.25 Q-10 6 -6 1.04 Q2 -1 5 -1 Q3 4 -4 6 Q-13 5.5 -21 4.25',gradient(-8,0,-8,6,[wine,brown,gold]),null)
  brush(-22,10,-11,5.87,-6,10.85,4,2,1.01,light)
  brush(-15,9.77,-6,9,2,7,4.55,1,.57,cream)
  brush(-20,5,-13,6,-7,4,-4,.04,.78,sun)
  brush(-10,14,-1.98,11.22,1.35,9.38,3.83,5,.57,gold)
  brush(-4,11,9,6.39,6,.5,16,-2.7,.73,gold)
  brush(-5,12,6,10,9,1,11,-.2,.42,sun)
  brush(-14,7,-4,7,1.6,3,2.7,1,.61,ochre)
  // Warm relief on the cheekbone meets the cool reflected light of the sky.
  plate('zygomatic',-26,-3,44,19,()=>{
    for(let i=0;i<12;i++){
      const y=i*.36
      brush(-24+i*.84,6+y,-18,4.91+y,-8.12,8-y,-1,1-y*.8,.13+.26*rnd(i),i%3===1?ink:sun,.62)
      brush(-10,13.51-y*.3,1.88,10-y,4,5-y,5.65,1,.12+.21*rnd(4+i),i%2?cream:brown,.65)
    }
    for(let j=0;j<8;j++){
      const x=-17+j*2.51,y=3.96-.27*j
      brush(x-1,y-.09,x+.31,y-1.53,x+1.72,y-1.15,x+2.9,y-2.45,.44,light,.93)
      brush(x-1.7,y-.23,x-1.4,y+.68,x+.09,y+1.2,x+2.9,y-2.45,.38,pa[112],.92)
    }
    brush(-14,9.89,-8,12.21,-1,7.57,1.16,5.72,.72,sky,.67)
    halo(-8,6,6,sun,.36,.5)
  })
  // Deep, warm orbital shadow. Dark markings curve up behind the eye.
  shape('M-12 -4.68 C-5 -4 -5.71 -6.65 -.81 -6.87 Q6.47 -7.01 12.33 -3.65 C12.47 -.9 8.5 1.65 6.42 1.71 Q1 2.1 -1.27 -1.22 Q-6 -4 -10 -2.53 Q-6.8 -4 -12 -4.68Z',radial(6,-2,11,[ink,pa[113],pa[114],ochre]),brown,.54)
  brush(-11,-2,-3,-4,3,6,11,-1,.66,red)
  brush(-6,-3,0,-.73,3.48,4.18,9.22,1.01,.75,sun)
  // Glassy iris: a dark limbus, a gold radial stroma, a contracting pupil
  // and reflected skylight that slips over the cornea as the head rises.
  const closed=b(sin((t-2.74)*.5),.037)
  const eyeOpen=(1-closed)*(.99-.068*inhale+.034*nod)
  const slit=new Path2D()
  const upper=curve([-2.68,-4.65],[.09,-1.87-4.71*eyeOpen],[7.17,1.96-6.87*eyeOpen],[11.91,-3.18],30)
  slit.moveTo(-2.68,-4.65)
  slit.bezierCurveTo(.09,-1.87-4.71*eyeOpen,7.17,1.96-6.87*eyeOpen,11.91,-3.18)
  slit.bezierCurveTo(7.17,1.96,.09,-1.87,-2.68,-4.65)
  const ex=5.81+.54*sin(2*t+f)+.16*sin(3*t-.24),ey=-2.14+.18*cos(2*t+.14)
  const lightX=1.01+.31*cos(2*t+f),lightY=-.98-.25*sin(2*t+f)
  c.save();c.clip(slit)
  draw(slit,radial(5.84,-.55,8.1,[cream,sun,'#ed8c26','#be4018','#531522']))
  c.save();c.translate(ex,ey)
  plate('eye',-4,-4,8,8,()=>{
    orb(0,0,3.21,3.16,'#1e101e')
    orb(0,0,2.96,2.98,radial(-.24,.83,3.42,['#ffdf48','#ffa400','#ed6617','#87312a','#1d1725']))
    orb(0,0,2.55,2.68,radial(.42,-.33,3.5,[ink,'#903213','#e88b15','#ffe04c','#c74f12']))
    for(let i=0;i<96;i++){
      const a=i*TAU/96,co=cos(a),si=sin(a),r=rnd(i+1),l=2.96-.5*r
      const color=i%3===0?brown:i%3===1?cream:gold
      brush(.24*co,1.78*si,co*1.9,si*1.77,co*1.75+si*.2,si*2.41,co*l,si*l,.055+.078*r,color,.35+.4*r)
    }
    stroke(curve([-2.76,.3],[-2.6,3.13],[1.08,4.2],[2.7,.84]),sun,.25,.96)
    stroke(curve([-2.59,.18],[-2.47,2.83],[1.12,3.91],[2.55,.71]),cream,.13,.91)
    for(let i=0;i<41;i++){
      const a=3.21*rnd(i+2), u=1.62+rnd(2*i+8)
      orb(u*cos(a),u*sin(a),.06,.07,cream,.8)
    }
    halo(1.7,1.37,1.7,cream,.41)
  },20)
  c.save();c.scale(.91-.19*nod+.05*sin(3*t),1)
  shape('M0 -3 Q2.44 -.48 .03 2.73 Q-2.14 -.29 0 -3',gradient(0,-2,0,2.6,['#0e1930','#170918','#300d15']),'#9a4718',.16)
  c.restore()
  halo(-.91,-1.73,4.26,'#72ccff',.32,.45)
  brush(-2.91,-1,-1.89,-2.68,1.51,-2.24,2,-1.28,.47,sky,.69)
  orb(lightX,lightY,.52,.53,white)
  halo(-1.53,.26,1.64,light,.44)
  const flash=.66+.26*sin(t*2+f-.49)
  brush(-2.44,.46,-2.01,1.78,-1.21,2.29,-.6,2.19,.3,sun,flash)
  brush(-2.22,.77,-1.71,2.13,-.32,2.85,1.76,1.31,.18,cream,flash)
  orb(-1.38,.93,.13,.12,white,flash)
  halo(-1.83,1.32,1.29,orange,.46*flash)
  orb(-1.56,.52,.19,.16,sun,.94)
  orb(lightX-.64,lightY-.2,.16,.16,sky)
  orb(-1.27,.96,.14,.14,cream)
  halo(lightX,lightY,1.42,cream,.63)
  c.restore()
  stroke(upper,ink,1.91,.43)
  stroke(upper,ink,.91,.43)
  halo(ex+lightX,ey+lightY,1.29,white,.59)
  orb(ex+lightX,ey+lightY,.43,.43,white)
  c.restore()
  const lid=new Path2D()
  lid.moveTo(-2.68,-4.65)
  lid.bezierCurveTo(.09,-6.86,7.17,-5.21,11.91,-3.18)
  lid.bezierCurveTo(7.17,1.96-6.87*eyeOpen,.09,-1.87-4.71*eyeOpen,-2.68,-4.65)
  draw(lid,gradient(4,-6,4,.51,[ink,'#a1481e','#e69936','#873513']),null,0,.88*closed)
  stroke(upper.map(p=>P(p,0,-.81)),ochre,1.38,.67)
  stroke(upper.map(p=>P(p,0,-.43)),light,.39,.94)
  stroke(upper,ink,.56,.98)
  trace('M-2.68 -4.65 C.09 -1.87 7.17 1.96 11.91 -3.18',.32,ink)
  brush(-4.21,-3.9,-1.61,-1.32,6,3.69,11.74,-2.56,.66,orange)
  brush(-1.67,-2.27,3.52,1.91,8.13,1,11.16,-1.83,.31,silk)
  brush(7.9,1.6,11,.65,11.71,-2.64,14.64,-3.13,.37,light)
  halo(5.33,.12,4.3,gold,.16*eyeOpen,.53)
  lightStroke(curve([2.12,-.41],[4.7,.93],[9.42,.67],[11.62,-2.86]),.18,sun,.85)
  // Sweep of the eyebrow, threaded with separate tapered filaments.
  shape('M14 -3 C10 -8 4 -14 -7 -13 Q-15 -13 -22 -20 Q-21 -15 -16 -12 Q-25 -11 -30 -15 Q-28 -10 -21 -9 Q-25 -7 -31 -8 Q-27 -4 -18 -5 Q-12 -4 -7 -5 Q3 -7.32 14 -3Z',gradient(0,-13,-2,-3,[cream,gold,orange,ochre,wine]),brown,.48)
  for(let j=0;j<5;j++){
    const x=10.91-3.2*j,y=-4.89-.86*j
    lock([x,y],[x-12,y-8.3+j*.92],[-18,-6.58-j*2.32],[-27-2*j,-9.24-3*j+1.78*toss],2.19-.19*j,.44*j,j%2+2)
  }
  tuft([10,-5.33],[.1,-14],[-10,-5.81],[-32,-14+1.3*toss],3.47,.82,cream)
  for(let i=0;i<7;i++){
    const y=-7.21-i*.59
    brush(-24-rnd(i)*8,-9-i*.92,-9,y+1.81,1.33,y-3.31,12,-4.27,.11+.18*rnd(i),i%2?ochre:silk,.83)
  }
  brush(-25,-12,-12,-11,4,-14,12,-4.04,1.15,cream)
  brush(-13,-5,-7,-8.7,4,-8,11.6,-3.24,.83,light)
  brush(-16,-4,-9,-7.5,3,-8.94,12.88,-3.35,.48,cream)
  brush(11,-2.94,14,-5.1,8,-10.36,4,-11.87,.85,sun)
  brush(3,-12,12,-12,15,-7,15,-3,.74,light)
  brush(10,-10.05,14,-8,13.72,-7,15.4,-6.81,.55,brown)
  for(let j=0;j<5;j++){
    const y=2.17+j*.37
    brush(-22+j,8.18+j*.41,-13,4.13+j*.6,-6,8+j,1,y,.25,j%2?brown:light,.69)
    brush(-8,13.92+j*.13,-1,10+j*.9,11,10,13+j,3+j,.24,j%2?ochre:gold,.69)
  }
  brush(-4.76,14.52,5,12,8,7.41,11.2,4.64,.75,light,.87)
  // Blend the beard roots into the cheek before the free tips lift.
  // A moving highlight, coloured reflection under the jaw, and whiskers.
  brush(-3,14,3,13,13,11.1,16,13.4,.53,sky,.85)
  for(let i=0;i<5;i++){
    lock([-4-i*.8,10-i*.21],[-10-i,16],[-24-i*2,14+2*i],[-34-4*i,26+3*i+sin(2*t+i)*4],1.32+i*.18,-i*.54,1+i%3)
  }
  tuft([-4.61,10],[-21,21],[-26,12+7*toss],[-49,30+6*blow],6.34,4.12,sun)
  // A few longer, almost weightless hairs cross the silhouette.
  for(let i=0;i<4;i++){
    const z=i/4
    brush(-4-i,9.57,-20,23,-37+6*toss,8+z*13,-60+z*16,34+z*10+7*sin(t*2+z),.14+.17*rnd(i),i%2?light:cream,.72)
  }
  shape('M-12 7.32 C-6.88 8.57 -.7 7.93 3.6 5.3 Q1.8 9.56 -4.72 12.53 Q-3.66 11.59 -3.01 10.3 Q-6.32 12.19 -12.08 12.32 Q-10.42 11.41 -8.48 9.78 Q-12.88 10 -16.69 9.63Z',gradient(-5,7,-4,12,[ochre,gold,orange,brown]),null)
  brush(-16,9.6,-9.92,7.58,-3.5,11.08,3.62,5.1,.64,sun)
  brush(-13,12.69,-9.1,11.5,-4.7,8.51,1.65,7.54,.41,light)
  brush(-13,11.88,-9.1,11.16,-3.65,8.29,1.87,7.61,.22,cream)
  brush(-6.12,13.4,-2.5,11.47,1.3,9.17,4.1,5.23,.78,light)
  halo(-6,10,6,orange,.35,.76)
  grain(-50,-23,95,53,.156)
  if(stage>=3){
    // A breathing pearl sits beneath the jaw. Later stages open a thin double setting.
    const x=21+1.45*sin(2*t),y=34+1.72*cos(2*t+.6)
    const r=stage===3?5.5:stage===4?6.1:6.6
    const wash=stage===3?'#ffb84f':stage===4?'#fff1e7':'#ffdf54'
    halo(x,y,24,wash,.33+.18*inhale)
    c.save();c.translate(x,y)
    if(stage>=4){
      c.save();c.rotate(-.44+.29*cos(2*t))
      for(const dir of [-1,1]){
        const p=[]
        for(let j=0;j<=24;j++){
          const a=dir*1.58+.124*sin(t)+j/24*2.6
          p.push([cos(a)*1.92*r,sin(a)*1.26*r])
        }
        stroke(p,cream,.84,.91)
        star(...p[2],1.6,sun,.87)
      }
      c.restore()
    }
    orb(0,0,r+.7,r+.7,light,.84)
    orb(0,0,r,r,radial(-r*.26,-r*.38,r*1.18,[white,cream,wash,orange,ochre,brown]))
    orb(-.25*r,-.39*r,.29*r,.19*r,white,.98)
    brush(-.89*r,.1*r,-.49*r,.99*r,.66*r,.98*r,.9*r,0,.65,cream)
    star(-.3*r,-.42*r,1.85+2.41*inhale**6,cream,.97)
    c.restore()
  }
  const whisk=curve([31.1,-4.19],[60,-4.65+3*toss],[43,26+6*toss],[7,30.3+4.2*plumeLag],44)
  const edge=whisk[44],prev=whisk[43]
  whisk.push(...curve(edge,P(edge,(edge[0]-prev[0])*7.4,(edge[1]-prev[1])*7.4),[-15+6*plumeLag,25+4.2*plumeLag],[-27+3*plumeLag,36+3.57*returnLag],30).slice(1))
  const extended=whisk[74],lead=whisk[72]
  whisk.push(...curve(extended,P(extended,(extended[0]-lead[0])*3,(extended[1]-lead[1])*3),[-34,46+3.4*returnLag],[-42+2.74*returnLag,44+2.18*cos(3*t)+4.17*sin(2*t+f-5.86)],20).slice(1))
  stroke(whisk,brown,1.22,.93,1)
  stroke(whisk.map(p=>P(p,-.03,-.18)),gradient(3,31,37,-2,[gold,cream,light,sun]),1.04,.99,1)
  stroke(whisk.slice(8,86).map((p,i)=>P(p,.38*cos(.081*i),.34*sin(.081*i))),orange,.28,.78)
  const wa=.5+.5*sin(2*t+.6)
  const slip=57*wa+13,index=Math.floor(slip)
  const pos=L(whisk[index],whisk[index+1],slip-index)
  halo(...pos,4.45,light,.32)
  const waft=.5+.5*sin(2*t+f-.93)
  stroke(whisk.slice(18,89).map((p,i)=>P(p,.18*sin(i*.066),.27*cos(i*.082))),sky,.225,.39+.39*waft)
  star(...pos,1.17+.53*waft,light,.76*waft**6)
  stroke(whisk.slice(0,42).map(p=>P(p,-.12,-.37)),white,.37,.99,.74)
  brush(28.32,-4.47,30.6,-5.6,35.6,-5.71,38.51,-4.04,.52,cream)
  halo(4.9,-2,8.6,gold,eyeOpen*.12)
  halo(-14,-8,13,light,.11)
  const shine=pow(.5+.5*cos(t-4.21),22)
  star(ex+lightX,ey+lightY,.39+shine*1.31,sun,shine*eyeOpen)
  halo(33,-9,7,light,.18)
  c.save();c.globalCompositeOperation='lighter'
  halo(-16,-8,17,gold,.14)
  halo(-28,6,19,light,.09)
  halo(7,-4,6,light,.075*eyeOpen)
  halo(-16,-15,15,light,.19+.09*inhale)
  halo(-20,9,11,orange,.21)
  halo(-44,4,24,gold,.148)
  halo(-36,-33,12,sun,.124+.08*inhale)
  halo(31,-9,9,sun,.16)
  star(31,-11,.98+inhale*.56,light,.46)
  c.restore()
  c.restore()
  }
  for(let j=0;j<(stage+1)*4;j++){
    let u=(j*.61803+t*2/TAU)%1
    let p=B(1-u,j%2===0?1:-1,sin(j*21.67+u*3)*26)
    let a=sin(u*Math.PI)*(.5+.4*cos(t*4+j))
    halo(...p,5+j%4,gold,a*.74)
    if(j%7===0)star(...p,2+j%3,gold,a)
    else orb(...p,.89,.83,sun,a)
  }
  c.restore()
}

