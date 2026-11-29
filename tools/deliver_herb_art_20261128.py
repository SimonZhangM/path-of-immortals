"""Copy originals to Downloads, then shrink only those copies by 50%."""
import hashlib
import json
import shutil
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from prepare_herb_art_20261128 import BATCH

manifest_path=BATCH/'manifest.json'
manifest=json.loads(manifest_path.read_text(encoding='utf-8'))
destination=Path('C:/Users/Administrator/Downloads')
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert len(manifest['items'])==9
for row in manifest['items']:
    assert row['status']=='generated_pending_user_review'
    assert Path(row['original']).is_file()
    assert not (destination/(row['stem']+'.png')).exists(), 'Do not overwrite existing Downloads art'
    assert sha(Path(row['original']))==row['original_sha256']
for row in manifest['items']:
    path=destination/(row['stem']+'.png')
    shutil.copy2(row['original'],path)
    assert sha(path)==row['original_sha256']
    with Image.open(path) as image:
        reduced=image.resize(tuple(row['scaled_size']),Image.Resampling.LANCZOS)
    reduced.save(path)
    assert sha(path)==row['scaled_sha256']
    row['download']=str(path)
    row['download_sha256']=sha(path)
manifest['status']='delivered_pending_user_review_and_webp'
manifest_path.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
# Contact sheet is review-only; it is never used as an item asset.
sheet=Image.new('RGB',(1080,1200),'#172523')
draw=ImageDraw.Draw(sheet)
font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',25)
for i,row in enumerate(manifest['items']):
    x=(i%3)*360;y=(i//3)*400
    im=Image.open(row['scaled']).convert('RGBA')
    im.thumbnail((320,335),Image.Resampling.LANCZOS)
    sheet.paste(im,(x+(360-im.width)//2,y+10+(335-im.height)//2),im)
    label=row['name']+' · '+row['quality']
    box=draw.textbbox((0,0),label,font=font)
    draw.text((x+(360-(box[2]-box[0]))//2,y+350),label,font=font,fill='#f0dfb6')
sheet.save(BATCH/'九味药材总览.png')
print('Delivered 9 transparent 627x627 PNGs to Downloads root; hashes match project 50% copies.')
