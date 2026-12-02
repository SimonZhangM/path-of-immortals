"""Archive built-in generations and export requested 50% transparent PNGs."""
import hashlib
import html
import json
from pathlib import Path
import shutil
import sys
from PIL import Image

ROOT=Path(__file__).resolve().parents[1]
BATCH=ROOT/'output/imagegen/物品汇总/暗器/新增暗器_20261202'
MANIFEST=BATCH/'manifest.json'
def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def save(rows):MANIFEST.write_text(json.dumps(rows,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

def record(index,source):
 rows=json.loads(MANIFEST.read_text(encoding='utf-8'));row=rows[index]
 source=Path(source);dest=Path(row['original'])
 assert source.is_file()
 if dest.exists():assert sha(source)==sha(dest),'Refuse to replace an existing original'
 else:shutil.copy2(source,dest)
 with Image.open(dest) as im:
  assert im.width==im.height and im.mode=='RGBA'
  alpha=im.getchannel('A');assert alpha.getextrema()==(0,255)
  box=alpha.point(lambda v:255 if v>=32 else 0).getbbox()
  assert box and box[0]>0 and box[1]>0 and box[2]<im.width and box[3]<im.height
  row.update(source=source.as_posix(),original_size=list(im.size),visible_bbox=list(box),original_sha256=sha(dest),status='generated_pending_user_review',generator='built-in image_gen',transparent_background=True)
 save(rows);print(row['name'],row['original_size'],'archived')

def finish():
 rows=json.loads(MANIFEST.read_text(encoding='utf-8'))
 assert len(rows)==9 and all('source' in r for r in rows)
 folder=BATCH/'50percent';folder.mkdir(exist_ok=True)
 for row in rows:
  dest=folder/(row['stem']+'.png')
  with Image.open(row['original']) as im:
   size=(round(im.width*.5),round(im.height*.5))
   im.resize(size,Image.Resampling.LANCZOS).save(dest)
  row.update(export=dest.as_posix(),export_size=list(size),export_sha256=sha(dest))
 save(rows)
 cards='\n'.join('<article><img src="50percent/'+r['stem']+'.png"><h2>'+html.escape(r['name'])+'</h2><p>'+r['quality']+' · 1×1</p></article>' for r in rows)
 (BATCH/'preview.html').write_text('<!doctype html><html lang="zh-CN"><meta charset="utf-8"><title>新增暗器九图</title><style>body{margin:32px;background:#202624;color:#f4e8cb;font:17px sans-serif}main{display:grid;grid-template-columns:repeat(3,1fr);gap:20px;max-width:1200px;margin:auto}article{background:#303a37;border:1px solid #746b52;border-radius:10px;text-align:center;padding:18px}img{width:100%;height:280px;object-fit:contain}h2{font-size:22px}header{max-width:1200px;margin:auto auto 24px}</style><header><h1>新增暗器 · 九张物品图</h1><p>固定画风模板 · 透明PNG · 50%交付副本 · 生成稿待审</p></header><main>'+cards+'</main></html>',encoding='utf-8')
 lines=['# 新增暗器九张物品图 · 2026-12-02','','生成稿待用户审阅。内置image_gen逐件生成，逐字沿用固定模板四段；认可青藤甲约束画风，现用同材质图为第二参考。全部1×1，原稿透明PNG，副本宽高各50%。未转WebP、未写assets、未替换运行图。','','[九图总览](preview.html) · [完整提示词／参考／来源／哈希](manifest.json)','','| 物品 | 品级 | 原稿 | 50%副本 | 尺寸 |','| --- | --- | --- | --- | --- |']
 for r in rows:lines.append(f"| {r['name']} | {r['quality']} | [PNG]({r['stem']}.png) | [PNG](50percent/{r['stem']}.png) | {r['original_size'][0]}²→{r['export_size'][0]}² |")
 lines+=['','每件的完整提示词另存同名`.prompt.txt`；最终文件名与运行预留名一致，仅后缀为PNG。用户负责转换WebP和放入assets，待明确接入指令后再绑定。','']
 (BATCH/'README.md').write_text('\n'.join(lines),encoding='utf-8')
 print('Nine originals and half-size exports verified; preview and records ready.')

def deliver(folder):
 rows=json.loads(MANIFEST.read_text(encoding='utf-8'));folder=Path(folder).resolve()
 assert folder.is_dir()
 for r in rows:
  target=folder/(r['stem']+'.png')
  if target.exists():assert sha(target) in [r['original_sha256'],r['export_sha256']],f'Refuse to overwrite differing file: {target}'
  # Follow the requested copy-then-shrink operation, preserving the originals.
  shutil.copy2(r['original'],target)
  with Image.open(target) as im:scaled=im.resize(tuple(r['export_size']),Image.Resampling.LANCZOS)
  scaled.save(target);scaled.close()
  assert sha(target)==r['export_sha256']
  r.update(download=target.as_posix(),download_sha256=sha(target),delivered_scale=.5)
 save(rows);print('Delivered and verified 9 half-size PNGs:',folder)

if __name__=='__main__':
 if sys.argv[1]=='--finish':finish()
 elif sys.argv[1]=='--deliver':deliver(sys.argv[2])
 else:record(int(sys.argv[1]),sys.argv[2])
