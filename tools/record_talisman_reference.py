"""Archive source indices and rejected drafts; no edits to the reference game."""
from pathlib import Path
import json, shutil, hashlib

root=Path(__file__).resolve().parents[1]
game=Path('D:/SteamLibrary/steamapps/common/口袋修仙 Demo')
catalog=game/'ModSDK/reference/domains/items/base-item-public-catalog.json'
source=game/'resources/public/assets/generated/item-icons/release'
dest=root/'output/imagegen/物品汇总/符箓/参考/口袋修仙_20261126'
dest.mkdir(parents=True,exist_ok=True)
rows=[r for r in json.loads(catalog.read_text(encoding='utf-8'))['items'] if r['category']=='talisman']
manifest=[]
for row in rows:
    file=source/(row['iconBasename']+'.webp')
    manifest.append(dict(id=row['numericId'],name=row['name'],shape=row['shape'],icon=file.as_posix(),exists=file.exists()))
(dest/'catalog.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
chosen=[700019,700013,700020,700016,700014,700017]
md=['# 口袋修仙符箓造型参考','',f'2026-11-26。ModSDK公开目录共{len(rows)}种符箓；原图位于游戏resources/public/assets/generated/item-icons/release。此处只作外部造型参考，不作为苍澜界运行资产。','',f'目录来源：`{catalog.as_posix()}`。','', '## 对照图','']
for row in manifest:
    if row['id'] not in chosen: continue
    file=Path(row['icon']);shutil.copy2(file,dest/file.name)
    row['sha256']=hashlib.sha256(file.read_bytes()).hexdigest()
    md += [f"### {row['name']}（{row['id']}）",'',f"![{row['name']}]({file.name})",'']
md+=['## 本批修订依据','','用户指出振威／护行首稿像信封。宽纸片、顶部整条翻折和中央大徽章是偏差；取消封口式折边。聚霆符可参考窄长黄纸与纵向连贯朱砂符纹，轻羽风行符为图案薄纸，护身符为卷轴。造型选择待用户回复；画质继续使用固定模板，不能把外部写实纸纹替换为新画风。','']
(dest/'README.md').write_text('\n'.join(md),encoding='utf-8')
batch=root/'output/imagegen/物品汇总/符箓/制作稿/首批五符_20261126'
gen=Path('C:/Users/Administrator/.codex/generated_images/01a1ab56-fa24-7cd3-bc82-cd6b1d3bfaeb')
for code,filename in [('zhenweifu','exec-45417bfd-7d66-41a2-928f-ed2f84a505fb.png'),('huxingfu','exec-6db33e81-fb0c-4d12-b9c7-f5cbb7dc978d.png')]:
    shutil.copy2(gen/filename,batch/f'item-talisman-lp-{code}.png')
(batch/'README.md').write_text('# 首批五符首稿（未采用）\n\n2026-11-26。已绘振威、护行两张；用户指出“像信封”，停止此造型续绘。未复制Downloads，未转WebP，未写assets。避锋调用中断，未取得成图，其余两张尚未调用。提示词保留，后续以新目录承载修订，固定画风模板继续生效。\n',encoding='utf-8')
print('Indexed',len(rows),'talismans; archived6 external references and2 rejected drafts.')
