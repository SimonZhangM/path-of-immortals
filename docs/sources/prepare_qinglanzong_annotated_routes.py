"""Archive user route references and register the shop inset against the full map."""
from pathlib import Path
from PIL import Image
import numpy as np,json,shutil,hashlib
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'docs/sources/qinglanzong-routes-20261120';OUT.mkdir(exist_ok=True)
refs=[('C:/Users/Administrator/AppData/Local/Temp/codex-clipboard-660340db-c74d-402c-b971-c38d36a84f3a.jpg','user-routes.jpg'),('C:/Users/Administrator/AppData/Local/Temp/codex-clipboard-cb4c75b6-fc3a-4fb1-8b32-a104acdb89f8.png','user-shop18.png')]
for src,name in refs:
    dest=OUT/name
    if dest.exists():assert dest.read_bytes()==Path(src).read_bytes()
    else:shutil.copy2(src,dest)
full=np.array(Image.open(OUT/'user-routes.jpg').convert('RGB')).astype(float)
small=np.array(Image.open(OUT/'user-shop18.png').convert('RGB')).astype(float)
yy,xx=np.mgrid[3:201:4,3:387:4];xy=np.stack([xx.ravel(),yy.ravel()],axis=1)
colors=small[xy[:,1],xy[:,0]]
keep=~((colors[:,0]>200)&(colors[:,1]<70)&(colors[:,2]<70))
keep &= ~((colors[:,0]<70)&(colors[:,1]>100)&(colors[:,2]>180))
xy=xy[keep];colors=colors[keep]
best=None
# Red 15 anchors approximate corresponding locations; optimize translation as well.
for scale in np.arange(.35,.601,.001):
    pos=(xy-np.array([310,73]))/scale+np.array([2326,1862])
    idx=np.rint(pos).astype(int)
    valid=(idx[:,0]>=0)&(idx[:,0]<3339)&(idx[:,1]>=0)&(idx[:,1]<2508)
    delta=np.abs(full[idx[valid,1],idx[valid,0]]-colors[valid]).mean(axis=1)
    score=np.sort(delta)[:int(len(delta)*.85)].mean()
    if best is None or score<best[0]:best=(score,scale,0,0)
for scale in np.arange(best[1]-.004,best[1]+.0041,.00025):
    for dx in range(-8,9,2):
        for dy in range(-8,9,2):
            idx=np.rint((xy-[310,73])/scale+[2326+dx,1862+dy]).astype(int)
            valid=(idx[:,0]>=0)&(idx[:,0]<3339)&(idx[:,1]>=0)&(idx[:,1]<2508)
            delta=np.abs(full[idx[valid,1],idx[valid,0]]-colors[valid]).mean(axis=1)
            score=np.sort(delta)[:int(len(delta)*.85)].mean()
            if score<best[0]:best=(score,scale,dx,dy)
blue=(small[:,:,0]<60)&(small[:,:,1]>100)&(small[:,:,1]<220)&(small[:,:,2]>200)
blue[:90]=False;blue[155:]=False;blue[:,:90]=False;blue[:,145:]=False
by,bx=np.where(blue)
center=np.array([float(np.mean(bx)),float(np.mean(by))])
position=np.rint((center-[310,73])/best[1]+[2326+best[2],1862+best[3]]).astype(int).tolist()
out={'inset_blue_center':center.tolist(),'red15_inset_anchor':[310,73],'red15_full_anchor':[2326+best[2],1862+best[3]],'scale':best[1],'trimmed_rgb_error':best[0],'shop18_position':position,'map_sha256':hashlib.sha256((ROOT/'assets/map-qinglanzong.png').read_bytes()).hexdigest()}
(OUT/'shop18-registration.json').write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(out))
