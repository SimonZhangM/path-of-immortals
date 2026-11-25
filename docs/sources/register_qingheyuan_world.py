"""Locate the user-marked world position by normalized image correlation."""
from pathlib import Path
from PIL import Image
import numpy as np
import json, shutil

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'docs/sources/qingheyuan-world-20261119'
OUT.mkdir(exist_ok=True)
source = Path('C:/Users/Administrator/AppData/Local/Temp/codex-clipboard-a3b28b68-204c-476d-a56d-83bb6ebe9671.png')
shutil.copy2(source, OUT / 'annotation.png')
world = Image.open(ROOT / 'assets/map-worldmap.webp').convert('L')
ref = Image.open(source).convert('RGB')
box = (400, 180, 700, 400)
patch = np.asarray(ref.crop(box).convert('L').resize((60,44)),dtype=float)
patch -= patch.mean()
def correlate(scale):
    im = np.asarray(world.resize((round(world.width*scale), round(world.height*scale))),dtype=float)
    h,w = patch.shape
    shape=(im.shape[0]+h-1,im.shape[1]+w-1)
    conv=np.fft.irfft2(np.fft.rfft2(im,shape)*np.fft.rfft2(patch[::-1,::-1],shape),s=shape)[h-1:im.shape[0],w-1:im.shape[1]]
    def sums(a):
        v=np.pad(a,((1,0),(1,0))).cumsum(0).cumsum(1)
        return v[h:,w:]-v[:-h,w:]-v[h:,:-w]+v[:-h,:-w]
    variance=np.maximum(sums(im*im)-sums(im)**2/(h*w),1)
    corr=conv/np.sqrt(variance*(patch*patch).sum())
    y,x=np.unravel_index(corr.argmax(),corr.shape)
    return float(corr[y,x]),scale,x,y
best=max(correlate(float(s)) for s in np.arange(.25,.421,.005))
best=max(correlate(float(s)) for s in np.arange(best[1]-.005,best[1]+.0051,.00025))
score,scale,x,y=best
ratio=.2/scale
origin=np.array([x/scale,y/scale])-np.array(box[:2])*ratio
pixels=np.asarray(ref)
part=pixels[525:566,570:610]
mask=(part[:,:,0]>230)&(part[:,:,1]<110)&(part[:,:,2]<120)
yy,xx=np.nonzero(mask)
red=np.array([xx.mean()+570,yy.mean()+525])
mapped=origin+red*ratio
result={'correlation':score,'reference_to_world_scale':ratio,'origin':origin.tolist(),'red_center':red.tolist(),'world_position':mapped.tolist(),'rounded_position':np.rint(mapped).astype(int).tolist()}
(OUT/'registration.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
print(json.dumps(result))
