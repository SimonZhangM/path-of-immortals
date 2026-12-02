"""Prepare per-item imagegen prompts and directories; never generate/edit pixels."""
from pathlib import Path
import json
ROOT=Path(__file__).resolve().parents[1]
review=json.loads((ROOT/'docs/sources/equipment-master-review-2026-11-15.json').read_text('utf-8'))
out=ROOT/'output/imagegen/物品汇总/装备扩充_20261116'
out.mkdir(parents=True,exist_ok=True)
refs={
 'sword':'item-weapon-fp-chiwenjian.webp','spear':'item-weapon-xp-changqiang.webp',
 'axe':'item-weapon-xp-chaifu.webp','bow':'item-weapon-xp-liegong.webp',
 'armor':'item-armor-xp-tiejia.webp','cloth':'item-armor-xp-cubujia.webp',
 'guard':'item-armor-fp-shuiwenhubi.webp','jade':'item-faqi-xp-huichunyu.webp'}
rows=[]
for x in review['items']:
    cat=x['category'];c,r=x['size'];code=x['code']
    typ='jade'
    if cat=='武器':
        typ='spear' if x['form']=='枪' else 'bow' if x['form']=='弓' else 'axe' if x['form'] in ['斧','锤'] else 'sword'
    if cat=='防具': typ='guard' if c==r==1 else 'cloth' if x['armor_type'] in ['轻甲','灵甲'] else 'armor'
    refpaths=[str(ROOT/'assets'/refs[typ])]
    if typ not in ['jade','guard']:refpaths.append(str(ROOT/'assets'/refs['jade']))
    folder=ROOT/'output/imagegen/物品汇总'/cat/'制作稿'/x['name']/'20261116'
    folder.mkdir(parents=True,exist_ok=True)
    filename='item-'+{'武器':'weapon','防具':'armor','法器':'faqi'}[cat]+'-'+('fp' if x['quality']=='凡品' else 'lp')+'-'+code+'.png'
    prompt=f'''Use case: stylized-concept. Create ONE finished transparent 2D inventory illustration for the Chinese xianxia game 苍澜界.
Subject: {x['name']} ({x['quality']}, {cat}, {x['form']}). This is a NEW item. Reference images only establish the existing game's painting style, NOT objects to repeat.
Authored material: {x['material_detail']}. Authored silhouette and detail: {x['art']}
Inventory footprint: {c} columns x {r} rows ({c*r} cells), not rotatable. {'Clearly horizontal long axis with fully straight shaft; a very slender natural spear, no forced thickness.' if c>r and x['form']=='枪' else 'Horizontal broad silhouette.' if c>r else 'Tall narrow vertical silhouette.' if r>c else 'Compact square overall silhouette.'} Use a {c}:{r} canvas aspect ratio; fit the whole object with balanced transparent margin, no cropping. For 2x2 heavy equipment show broad substantial bulk rather than elongating.
Style reference: match supplied current item artwork: precise hand-painted fantasy RPG cutout, crisp dark outer contour, simplified readable planes, detailed but restrained real material texture, narrow bright metallic highlights, soft cloth/leather shading, polished translucent jade where specified. Mild three-quarter perspective, consistent upper-left light, restrained warm metal trim, earthy midtones. Quality comparable to references even for simple equipment. Clear silhouette at small size.
Output: true transparent background, full intact object only, no ground plane, no drop-shadow panel, no scenery, no character or hands, no frame, grid, labels, writing, numbers, watermarks, UI, extra unrelated items, explosive glow or particles. Keep straight handles absolutely straight. Decorative motifs are carved/embroidered, not written labels. Preserve the authored identity and low-grade equipment restraint.'''
    (folder/'prompt.txt').write_text(prompt,encoding='utf-8')
    rows.append(dict(index=x['review_no'],name=x['name'],id='base.map_item.expansion_'+code,category=cat,size=x['size'],refs=refpaths,prompt=prompt,destination=str(folder/filename),status='pending'))
manifest=out/'manifest.json'
if manifest.exists():
    old={x['id']:x for x in json.loads(manifest.read_text('utf-8'))['items']}
    for row in rows:
        if row['id'] in old:
            for k in ['status','source','sha256','width','height','alpha']:
                if k in old[row['id']]:row[k]=old[row['id']][k]
manifest.write_text(json.dumps(dict(date='2026-11-16',tool='built-in image_gen',items=rows),ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print(str(manifest))
