"""Copy an imagegen output without altering pixels, and record review metadata."""
from pathlib import Path
from PIL import Image
import json,sys,shutil,hashlib,html
ROOT=Path(__file__).resolve().parents[1]
folder=ROOT/'output/imagegen/物品汇总/装备扩充_20261116'
manifest=folder/'manifest.json'
data=json.loads(manifest.read_text('utf-8'))
if len(sys.argv)>2:
    index=int(sys.argv[1]);source=Path(sys.argv[2]);row=data['items'][index]
    dest=Path(row['destination'])
    if dest.exists():
        if hashlib.sha256(dest.read_bytes()).digest()!=hashlib.sha256(source.read_bytes()).digest():
            raise SystemExit('Destination already exists with different bytes; preserve prior draft.')
    else: shutil.copy2(source,dest)
    with Image.open(dest) as im:
        alpha=im.getchannel('A') if 'A' in im.getbands() else None
        row.update(source=str(source),width=im.width,height=im.height,alpha=alpha is not None and alpha.getextrema()[0]==0,
            sha256=hashlib.sha256(dest.read_bytes()).hexdigest(),status='待用户审阅')
        assert row['alpha'],'image must have real transparency'
    manifest.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({k:row[k] for k in ['index','name','width','height','alpha','status']},ensure_ascii=True))
adopted=data.get('runtime_adopted',False)
introduction='51张用户提供的透明WebP已正式接入游戏，无损导入并开启mipmap。[现用文件与SHA256](adopted-images.json)。原始透明PNG及提示词保存在制作稿目录。' if adopted else '内置imagegen逐件绘制；依据现用物品原图，按列×行占格组织形态。当前均为制作稿，未接入游戏。原始生成图保留，分类目录保存原字节透明PNG。'
cards=[];table=['# 51件装备配图与采用记录' if adopted else '# 51件装备配图审阅','', '[打开分类预览](preview.html) · [完整清单与提示词](manifest.json)','',
 introduction,'',
 '| 编号 | 物品 | 分类 | 占格 | 状态 |','| --- | --- | --- | --- | --- |']
for row in data['items']:
    dest=Path(row.get('runtime_archive',row['destination']));rel='../'+dest.relative_to(folder.parent).as_posix()
    ready=dest.exists();size='×'.join(map(str,row['size']))
    table.append(f'| {row["index"]} | [{row["name"]}]({rel}) | {row["category"]} | {size} | {row["status"]} |' if ready else f'| {row["index"]} | {row["name"]} | {row["category"]} | {size} | 待制作 |')
    visual=f'<a href="{html.escape(rel)}"><img loading="lazy" src="{html.escape(rel)}" alt="{row["name"]}"></a>' if ready else '<div class="pending">待制作</div>'
    cards.append(f'<article data-category="{row["category"]}">{visual}<h2>{row["index"]} {row["name"]}</h2><p>{row["category"]} · {size} · {row["status"]}</p></article>')
(folder/'README.md').write_text('\n'.join(table)+'\n',encoding='utf-8')
page='''<!doctype html><html lang="zh-CN"><meta charset="utf-8"><title>51件装备图 · 待审稿</title><style>
body{background:#18201e;color:#ece7d8;font:16px system-ui;margin:32px}h1{font-size:28px}nav button{padding:10px 20px;margin:8px;background:#34433d;color:#eee;border:1px solid #768777;border-radius:6px;cursor:pointer}main{display:grid;grid-template-columns:repeat(auto-fill,minmax(260px,1fr));gap:18px}article{background:#27332e;padding:15px;border:1px solid #536357;border-radius:12px}article a,.pending{display:flex;height:320px;align-items:center;justify-content:center;background:repeating-conic-gradient(#39423b 0% 25%,#303a33 0% 50%) 50%/24px 24px;border-radius:6px}img{max-height:300px;max-width:100%;object-fit:contain}h2{font-size:20px}p{color:#bdc5b5}a{color:#cedbaa}</style>
<h1>51件装备图片 · 制作稿审阅</h1><p>已接数值；图片尚未替换游戏素材。点图查看原始透明PNG。画风基于项目现用物品，形态对应实际占格。</p><nav>'''
page+=''.join(f'<button onclick="filter(\'{c}\')">{c}</button>' for c in ['全部','武器','防具','法器'])
page+='</nav><main>'+''.join(cards)+'''</main><script>function filter(c){document.querySelectorAll('article').forEach(a=>a.hidden=c!=='全部'&&a.dataset.category!==c)}</script></html>'''
if adopted:
    page=page.replace('51件装备图 · 待审稿','51件装备图 · 已采用').replace('51件装备图片 · 制作稿审阅','51件装备图片 · 游戏现用图').replace('已接数值；图片尚未替换游戏素材。点图查看原始透明PNG。画风基于项目现用物品，形态对应实际占格。','51张用户WebP已接入游戏。点图查看采用的透明WebP，形态对应实际占格。')
(folder/'preview.html').write_text(page,encoding='utf-8')
