"""Archive a builtin result and the authorized 50% PNG copy, never convert WebP."""
import argparse
import hashlib
import json
import shutil
from pathlib import Path
from PIL import Image
from prepare_herb_art_20261128 import BATCH

parser=argparse.ArgumentParser()
parser.add_argument('index',type=int)
parser.add_argument('source',type=Path)
args=parser.parse_args()
manifest_path=BATCH/'manifest.json'
manifest=json.loads(manifest_path.read_text(encoding='utf-8'))
row=manifest['items'][args.index]
dest=BATCH/(row['stem']+'.png')
assert not dest.exists(), 'Preserve an existing result instead of overwriting it'
im=Image.open(args.source)
assert im.mode=='RGBA' and im.width==im.height and im.getextrema()[3][0]==0
shutil.copy2(args.source,dest)
small_dir=BATCH/'50%'
small_dir.mkdir(exist_ok=True)
small=small_dir/dest.name
size=(round(im.width*.5),round(im.height*.5))
im.resize(size,Image.Resampling.LANCZOS).save(small)
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(dest)==sha(args.source)
row.update(status='generated_pending_user_review',generated_source=str(args.source),original=str(dest),size=list(im.size),original_sha256=sha(dest),scaled=str(small),scaled_size=list(size),scaled_sha256=sha(small))
manifest['status']='drawing' if any(r['status']=='prepared' for r in manifest['items']) else 'generated_pending_delivery'
manifest_path.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print(json.dumps(dict(name=row['name'],original_size=list(im.size),scaled_size=list(size)),ensure_ascii=False))
