"""Review sheets and verified PNG delivery; no WebP conversion or assets writes."""
import argparse, hashlib, html, json, shutil
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
ROOT=Path(__file__).resolve().parents[1]
B=ROOT/'output/imagegen/物品汇总/符箓/制作稿/三类符箓_横卷与薄纸_20261126'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
    p=argparse.ArgumentParser();p.add_argument('--downloads',type=Path);p.add_argument('--partial',action='store_true');a=p.parse_args()
    all_rows=json.loads((B/'prompts.json').read_text(encoding='utf-8'))
    rows=[r for r in all_rows if r['status']=='generated_pending_review']
    if not a.partial: assert len(rows)==29
    assert len({r['stem'] for r in rows})==len(rows)
    template=(ROOT/'docs/sources/item-art-approved-template.txt').read_text(encoding='utf-8')
    for r in rows:
        for line in template.splitlines():
            if line.startswith(('Use case:','Style reference:','Priority for this redraw:','Output:')): assert line in r['prompt']
        original=Path(r['original']);small=Path(r['export'])
        assert sha(original)==r['original_sha256'] and sha(small)==r['export_sha256']
        assert sha(Path(r['source']))==sha(original)
        with Image.open(original) as im:
            assert im.mode=='RGBA' and im.width==im.height
            assert im.getchannel('A').getextrema()==(0,255)
            size=im.size
            r['visible_bbox_alpha16']=im.getchannel('A').point(lambda v:255 if v>16 else 0).getbbox()
        with Image.open(small) as im:
            assert im.mode=='RGBA' and im.size==(size[0]//2,size[1]//2)
            assert im.getchannel('A').getextrema()==(0,255)
        if a.downloads:
            dst=a.downloads/r['category']/small.name;dst.parent.mkdir(parents=True,exist_ok=True)
            if dst.exists(): assert sha(dst)==sha(small), 'Refusing to overwrite differing delivered art'
            shutil.copy2(small,dst);assert sha(dst)==sha(small);r['downloads']=dst.as_posix()
    font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',22)
    smallfont=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',15)
    sheets=[]
    for category in ['持续型','即用型','被动型']:
        group=[r for r in rows if r['category']==category]
        if not group: continue
        cols=3 if category=='持续型' else 5
        w=250;h=292
        sheet=Image.new('RGB',(cols*w,64+((len(group)+cols-1)//cols)*h),(36,42,46))
        d=ImageDraw.Draw(sheet);d.text((18,15),category+' · '+str(len(group))+'张 · 待审阅',font=font,fill=(238,229,204))
        for i,r in enumerate(group):
            x=(i%cols)*w;y=64+(i//cols)*h
            with Image.open(r['export']) as im:
                im.thumbnail((230,230),Image.Resampling.LANCZOS)
                sheet.paste(im,(x+(w-im.width)//2,y+(230-im.height)//2),im)
            d.text((x+14,y+237),r['name']+' · '+r['quality'],font=font,fill='white')
            d.text((x+14,y+266),r['code'],font=smallfont,fill=(165,181,188))
        path=B/(category+'-预览.jpg');sheet.save(path,quality=92);sheets.append(path)
    cards=''.join('<figure><img src="50%/'+html.escape(r['category'])+'/'+r['stem']+'.png"><figcaption>'+html.escape(r['name']+' · '+r['quality']+' · '+r['category'])+'</figcaption></figure>' for r in rows)
    (B/'preview.html').write_text('<!doctype html><meta charset="utf-8"><title>三类符箓审阅</title><style>body{background:#252a2e;color:#eee;font:20px sans-serif;margin:28px}main{display:flex;flex-wrap:wrap;gap:18px}figure{margin:0;background:#353c42;border-radius:12px;padding:14px;width:230px}img{width:100%}figcaption{text-align:center}</style><h1>三类符箓 · 待审阅</h1><p>持续型横卷横符，其他薄纸纵符；符文逐件区分。内置image_gen独立生成，原稿保留、宽高各50%交付，未转WebP或写assets。</p><main>'+cards+'</main>',encoding='utf-8')
    manifest=dict(date='2026-11-27',started_on='2026-11-26',status='generated_pending_review' if len(rows)==29 else 'partial_in_progress',count=len(rows),generator='built-in image_gen',rows=rows)
    (B/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    if a.downloads:
        for sheet in sheets:shutil.copy2(sheet,a.downloads/sheet.name)
        shutil.copy2(B/'manifest.json',a.downloads/'manifest.json')
        (a.downloads/'说明.txt').write_text('三类符箓：持续型横卷，其余薄纸。均为透明PNG，宽高各缩小50%。\n本批为审阅稿，尚未替换游戏assets。WebP转换和放入assets由用户操作。\n文件名使用物品标准名；三类子文件夹按用途分类。\n',encoding='utf-8')
    print(json.dumps({'count':len(rows),'categories':{c:sum(r['category']==c for r in rows) for c in ['持续型','即用型','被动型']},'downloads':str(a.downloads),'validation':'original/source/export hashes, RGBA, square, half dimensions, locked prompt blocks'},ensure_ascii=False))
if __name__=='__main__':main()
