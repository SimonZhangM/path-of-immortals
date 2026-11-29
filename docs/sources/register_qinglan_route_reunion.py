from pathlib import Path
from PIL import Image
import json,shutil,numpy as np
ROOT=Path(__file__).resolve().parents[2];out=ROOT/'docs/sources/qinglanzong-routes-20261120'
source=Path('C:/Users/Administrator/AppData/Local/Temp/codex-clipboard-e0f1538a-93ba-43cd-937d-57dfe79413a1.png')
shutil.copy2(source,out/'user-reunion-route.png')
full=np.array(Image.open(out/'user-routes.jpg').convert('RGB')).astype(float)
small=np.array(Image.open(source).convert('RGB')).astype(float)
yy,xx=np.mgrid[3:small.shape[0]-3:3,3:small.shape[1]-3:3];xy=np.stack([xx.ravel(),yy.ravel()],axis=1);colors=small[xy[:,1],xy[:,0]]
keep=~((colors[:,0]>200)&(colors[:,1]<70)&(colors[:,2]<70));keep &= ~((colors[:,0]<70)&(colors[:,1]>100)&(colors[:,2]>180))
xy=xy[keep];colors=colors[keep];best=(1e9,0,0,0)
for scale in np.arange(.415,.450,.0005):
    for dx in range(-5,6,2):
        for dy in range(-5,6,2):
            idx=np.rint((xy-[344,97])/scale+[1023+dx,2113+dy]).astype(int)
            valid=(idx[:,0]>=0)&(idx[:,0]<3339)&(idx[:,1]>=0)&(idx[:,1]<2508)
            delta=np.abs(full[idx[valid,1],idx[valid,0]]-colors[valid]).mean(axis=1)
            score=np.sort(delta)[:int(len(delta)*.85)].mean()
            if score<best[0]:best=(float(score),float(scale),dx,dy)
blue=(small[:,:,0]<60)&(small[:,:,1]>100)&(small[:,:,2]>200)
blue[:150]=False;blue[210:]=False;blue[:,:165]=False;blue[:,220:]=False
by,bx=np.where(blue);center=np.array([bx.mean(),by.mean()]);position=(center-[344,97])/best[1]+[1023+best[2],2113+best[3]]
plan=json.loads((ROOT/'docs/sources/qinglanzong-route-plan-annotated-20261120.json').read_text(encoding='utf-8'));pts=np.array(plan['routes'][0]['points'],float)
samples=[]
for i in range(len(pts)-1):
    a=pts[i];b=a+(pts[i+1]-pts[max(0,i-1)])/8
    d=pts[i+1];c=d-(pts[min(len(pts)-1,i+2)]-pts[i])/8
    for t in np.linspace(0,1,150,endpoint=False):samples.append((1-t)**3*a+3*(1-t)**2*t*b+3*(1-t)*t*t*c+t**3*d)
samples=np.array(samples+[pts[-1]]);lengths=np.r_[0,np.cumsum(np.linalg.norm(np.diff(samples,axis=0),axis=1))]
nearest=int(np.argmin(np.linalg.norm(samples-position,axis=1)));progress=round(float(lengths[nearest]/lengths[-1]),8)
registration={'inset_blue_center':center.tolist(),'scale':best[1],'trimmed_rgb_error':best[0],'mapped_blue_position':position.tolist(),'projected_curve_position':samples[nearest].tolist(),'projection_error_pixels':float(np.linalg.norm(samples[nearest]-position)),'route_progress':progress,'note':'Source-coordinate blue point projected onto R01 Curve2D; no extra graph node.'}
(out/'reunion-registration.json').write_text(json.dumps(registration,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
p=ROOT/'data/quests/qinglan_departure.json';data=json.loads(p.read_text(encoding='utf-8'))
data.get('pending_locations',{}).pop('reunion',None)
data['route_triggers']={'reunion':{'map_id':'base.map.quyu.qinglanzong','route_id':'base.map.quyu.qinglanzong.route.r01','from_point':'base.map.quyu.qinglanzong.point.n01','to_point':'base.map.quyu.qinglanzong.point.n03','progress':progress,'position':[round(float(v),2) for v in samples[nearest]]}}
p.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print(json.dumps(registration))
