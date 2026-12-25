"""Archive seven generated originals and export the requested 50% copies."""
from pathlib import Path
import argparse
import hashlib
import html
import json
import shutil
from PIL import Image
from build_low_grade_additions import ROOT, SOURCE, read, art_filename

OUT = ROOT / 'output/imagegen/物品汇总/低品级增补_20261118'
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--downloads',type=Path)
    args=parser.parse_args()
    prompts=json.loads((OUT/'prompts.json').read_text(encoding='utf-8'))
    sources={r['code']:r for r in prompts['items']}
    manifest=[]
    for row in read(SOURCE)['items']:
        folder='防具' if row['category']=='armor' else '法器'
        original=OUT/folder/(art_filename(row)+'.png')
        original.parent.mkdir(parents=True,exist_ok=True)
        source=Path(sources[row['code']]['source'])
        if original.exists(): assert sha(original)==sha(source), 'Do not replace an existing edited original'
        else: shutil.copy2(source,original)
        with Image.open(original) as opened:
            image=opened.convert('RGBA')
        alpha=image.getchannel('A')
        assert alpha.getextrema()==(0,255), 'Expected real transparency'
        assert image.getpixel((0,0))[3]<=1 and image.getpixel((image.width-1,image.height-1))[3]<=1
        size=(image.width//2,image.height//2)
        small=image.resize(size,Image.Resampling.LANCZOS)
        # User owns WebP conversion and assets placement (2026-11-18).
        # This delivery helper may only observe an already supplied asset.
        asset=ROOT/'assets'/(art_filename(row)+'.webp')
        record=dict(code=row['code'],name=row['name'],id='base.map_item.addition_'+row['code'],size=row['size'],
            material_tags=row['material_tags'],source=str(source),original=str(original),original_dimensions=image.size,
            original_sha256=sha(original),asset=str(asset),asset_sha256=sha(asset) if asset.exists() else None,alpha=True,
            reference_images=['assets/item-armor-fp-tengjiahutui.webp','assets/item-armor-fp-chitongjia.webp','assets/item-armor-fp-yinlingfayi.webp','assets/item-armor-fp-shuiwenhubi.webp'])
        if args.downloads:
            args.downloads.mkdir(parents=True,exist_ok=True)
            download=args.downloads/original.name
            if download.exists():
                with Image.open(download) as existing:
                    assert existing.size==size and existing.convert('RGBA').tobytes()==small.tobytes(), 'Existing download differs; do not overwrite user changes'
            else:
                shutil.copy2(original,download)
                small.save(download,format='PNG')
            with Image.open(download) as verify:
                assert verify.size==size and verify.getchannel('A').getextrema()==(0,255)
            record.update(download=str(download),download_dimensions=size,download_sha256=sha(download))
        manifest.append(record)
    previous=OUT/'manifest.json'
    if not args.downloads and previous.exists():
        old={r['code']:r for r in json.loads(previous.read_text(encoding='utf-8'))['items']}
        for r in manifest:
            for k,v in old.get(r['code'],{}).items():
                if k.startswith('download'): r[k]=v
    record = dict(date='2026-11-18',generator='built-in image_gen',export_scale=.5,items=manifest)
    previous.write_text(json.dumps(record, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    cards=[]
    for r in manifest:
        relative=Path(r['original']).relative_to(OUT).as_posix()
        cards.append(f'<article><img src="{html.escape(relative)}"><h2>{r["name"]}</h2><p>{r["size"][0]}×{r["size"][1]}格 · 原稿 {r["original_dimensions"][0]}×{r["original_dimensions"][1]}</p><p>50%副本 {r["asset_dimensions"][0]}×{r["asset_dimensions"][1]}</p></article>')
    (OUT/'preview.html').write_text('<!doctype html><meta charset="utf-8"><title>七件物品图</title><style>body{background:#202e32;color:#e6e3d6;font:16px sans-serif;padding:32px}main{display:grid;grid-template-columns:repeat(auto-fit,minmax(250px,1fr));gap:20px}article{background:#344247;padding:18px;border:1px solid #657473}img{width:100%;height:340px;object-fit:contain}h2{font-size:21px}</style><h1>低品级新增七件物品 · 2026-11-18</h1><p>原生透明图，项目保留原分辨率；下载副本宽高各缩小50%。</p><main>'+''.join(cards)+'</main>',encoding='utf-8')
    (OUT/'README.md').write_text('# 低品级增补七件配图\n\n2026-11-18，使用内置image_gen逐件生成。\n\n[总览](preview.html) · [完整提示词](prompts.json) · [来源、尺寸、透明通道与哈希清单](manifest.json)。\n\n原稿按防具／法器分类保留。七件为新增独立素材，现有物品图未替换；游戏WebP为原稿宽高50%的无损副本，mipmap开启。Downloads同名PNG宽高各缩小50%，透明背景保留。\n\n机制与三阶段数据见[已确认方案](../../../../docs/low-grade-additions-confirmation-20261118.md)。\n',encoding='utf-8')
    print(json.dumps([dict(name=r['name'],original=r['original_dimensions'],export=r['asset_dimensions'],download=r.get('download')) for r in manifest],ensure_ascii=False))

if __name__=='__main__': main()
