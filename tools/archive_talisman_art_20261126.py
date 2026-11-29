"""Archive independent built-in generations and user-authorized 50% PNG copies."""
import argparse, hashlib, json, shutil
from pathlib import Path
from PIL import Image

ROOT=Path(__file__).resolve().parents[1]
BATCH=ROOT/'output/imagegen/物品汇总/符箓/制作稿/三类符箓_横卷与薄纸_20261126'
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
    p=argparse.ArgumentParser()
    p.add_argument('index',type=int)
    p.add_argument('source',type=Path)
    a=p.parse_args()
    rows=json.loads((BATCH/'prompts.json').read_text(encoding='utf-8'))
    r=rows[a.index]
    original=BATCH/'原稿'/r['category']/(r['stem']+'.png')
    reduced=BATCH/'50%'/r['category']/original.name
    original.parent.mkdir(parents=True,exist_ok=True)
    reduced.parent.mkdir(parents=True,exist_ok=True)
    if original.exists() and sha(original)!=sha(a.source):
        raise RuntimeError('Archive exists; preserve previous generation')
    shutil.copy2(a.source,original)
    with Image.open(original) as im:
        assert im.width==im.height and im.mode=='RGBA'
        assert im.getchannel('A').getextrema()==(0,255)
        size=im.size
        half=(im.width//2,im.height//2)
        im.resize(half,Image.Resampling.LANCZOS).save(reduced)
        bbox=im.getchannel('A').getbbox()
    r.update(status='generated_pending_review',generator='built-in image_gen',source=a.source.as_posix(),original=original.as_posix(),export=reduced.as_posix(),original_size=list(size),export_size=list(half),alpha_bbox=bbox,original_sha256=sha(original),export_sha256=sha(reduced))
    assert sha(original)==sha(a.source)
    (BATCH/'prompts.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({'name':r['name'],'size':size,'half':half,'bbox':bbox},ensure_ascii=False))
if __name__=='__main__': main()
