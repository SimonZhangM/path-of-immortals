"""Preserve generated PNG originals; export width/height at 50%. Never writes assets."""
from pathlib import Path
from PIL import Image
import argparse, hashlib, json, shutil

ROOT=Path(__file__).resolve().parents[1]
BATCH=ROOT/'output/imagegen/物品汇总/符箓/制作稿/薄纸朱砂重绘_20261126'
GENERATED=Path('C:/Users/Administrator/.codex/generated_images/01a1ab56-fa24-7cd3-bc82-cd6b1d3bfaeb')
FILES=['exec-a49b846e-2d67-454f-a7ba-1a1918afd87c.png','exec-bd5de778-0cb7-4b0b-898e-8837af7ee189.png','exec-226bb110-857b-47ed-8533-7fc3b482dc43.png','exec-1cee6e1e-3842-4410-9355-d262d13b1b9b.png','exec-700677ce-8afc-415e-ba32-8b60b8dd3174.png']
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
    parser=argparse.ArgumentParser();parser.add_argument('--downloads',type=Path);args=parser.parse_args()
    rows=json.loads((BATCH/'prompts.json').read_text(encoding='utf-8'))
    export=BATCH/'50%';export.mkdir(exist_ok=True)
    for row,filename in zip(rows,FILES):
        source=GENERATED/filename;original=BATCH/(row['stem']+'.png');small=export/original.name
        shutil.copy2(source,original)
        with Image.open(original) as im:
            assert im.width==im.height and im.mode=='RGBA'
            assert im.getchannel('A').getextrema()==(0,255)
            size=(im.width//2,im.height//2)
            im.resize(size,Image.Resampling.LANCZOS).save(small)
            row.update(source=source.as_posix(),original=original.as_posix(),original_size=list(im.size),original_sha256=sha(original),export_size=list(size),export_sha256=sha(small),status='重绘交付待审',generator='built-in image_gen')
        with Image.open(small) as im:
            assert im.size==size and im.mode=='RGBA' and im.getchannel('A').getextrema()==(0,255)
        if args.downloads:
            assert args.downloads.is_dir()
            destination=args.downloads/original.name
            if destination.exists() and sha(destination)!=sha(small):
                backup=BATCH/'previous-downloads';backup.mkdir(exist_ok=True)
                shutil.copy2(destination,backup/destination.name)
            shutil.copy2(original,destination)
            # Resize the copied PNG only; original archive remains unchanged.
            with Image.open(destination) as im: reduced=im.resize(size,Image.Resampling.LANCZOS)
            reduced.save(destination)
            assert sha(destination)==sha(small) and sha(original)==sha(source)
            row['downloads']=destination.as_posix()
        print(row['code'],row['original_size'],'->',row['export_size'],'RGBA verified')
    (BATCH/'manifest.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    cards=''.join(f'<figure><img src="50%/{r["stem"]}.png"><figcaption>{r["name"]}</figcaption></figure>' for r in rows)
    (BATCH/'preview.html').write_text('<!doctype html><meta charset="utf-8"><title>五符重绘</title><style>body{background:#252a2e;color:#eee;font:20px sans-serif;margin:28px}main{display:flex;flex-wrap:wrap;gap:18px}figure{margin:0;background:#353c42;border-radius:12px;padding:14px;width:230px}img{width:100%}figcaption{text-align:center}</style><h1>薄纸＋用途图案＋纵向朱砂符文</h1><p>2026-11-26 · 固定模板绘制 · 五张透明PNG · 50%交付 · 待审阅</p><main>'+cards+'</main>',encoding='utf-8')
    (BATCH/'README.md').write_text('# 五符薄纸朱砂重绘\n\n2026-11-26。用户选择“轻羽风行符那种（较宽薄纸＋用途图案）＋简单的纵向朱砂符文”。五图已按固定提示词用内置image_gen独立绘制，取消封套式顶折。参考角色与实际提示词见prompts.json；每张原稿／50%尺寸／SHA256及交付路径见manifest.json。\n\n[五图预览](preview.html) · [提示词](prompts.json) · [交付清单](manifest.json)\n\n原稿1254×1254；50%透明PNG为627×627。原稿保留，Downloads副本已按宽高各50%处理。未转WebP、未写assets；最终采用待用户审阅，用户转换并放入assets后再绑定。\n',encoding='utf-8')
if __name__=='__main__':main()
