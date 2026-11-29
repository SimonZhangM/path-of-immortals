"""Keep structured talisman handwriting, not freestyle calligraphic signatures."""
import json, shutil, re
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
B=ROOT/'output/imagegen/物品汇总/符箓/制作稿/三类符箓_横卷与薄纸_20261126'
rows=json.loads((B/'prompts.json').read_text(encoding='utf-8'))
old=B/'旧稿_松散连笔_未采用';old.mkdir(exist_ok=True)
shutil.copy2(B/'prompts.json',old/'prompts-before-structured-handwriting.json')
SCROLL={
'ranrenfu':'LEFT: a compact hooked talisman crown with two unequal tips. BODY: a firm slightly bent horizontal spine crossed by three short slanted brush bars at uneven intervals, with a small angular return tucked under the second bar. RIGHT: a short descending hook flowing into a tapered flame-like tail. Keep all parts attached as one purposeful talisman, not a row of symbols.',
'zhenweifu':'LEFT: a bold split crown with one high and one low prong. BODY: a twice-stepped horizontal spine with a tight knotted brush crossing near the first step and two small upward ticks near the second. RIGHT: a strong short spear-like finishing stroke with a hooked root. No repeated three-bar pattern.',
'huxingfu':'LEFT: a low wrapping hooked crown. BODY: a firm horizontal stem with two close oblique crossing strokes followed by a small open cursive enclosure underneath, drawn unevenly by hand. RIGHT: a curled inward foot and a separate short sealing flick just above it. No broad sweeping arch.',
'bifengfu':'LEFT: two short offset hooked brush starts. BODY: one firm central horizontal axis, a narrow upward fork near the left-middle and a downward hook near the right-middle, joined by one slanting cross-stroke. RIGHT: two unequal tapering brush ends. Compact ritual-script anatomy, no wave flourish.',
'qingshenfu':'LEFT: a light three-tip hooked crown with unequal prongs. BODY: a thin slightly rising horizontal stem, two short downward angled cross-strokes and one tiny open curl held close to the stem. RIGHT: a narrow lifting hook. Sparse but structured talisman writing, not a signature.',
'jielingfu':'LEFT: a small gathered inward-hook crown. BODY: a strong horizontal stem passing through one small irregular brush loop, then a short paired fork angled up and down, followed by a leaning short crossing bar. RIGHT: a tight returning foot that curls back toward the spine. No infinity sign.',
'zhaoyingfu':'LEFT: an open hooked cap with a small isolated vermilion dot beside it. BODY: a slightly stepped horizontal backbone with two small uneven crossing hooks and an off-center open knot below. RIGHT: a long taper with two very short upward ticks at its base. No eye logo in the rune.',
'ruiyifu':'LEFT: an angular hand-brushed hooked crown. BODY: a narrow firm horizontal stroke broken into two deliberate bent sections, a slanted double cross near the middle and one hooked short branch beneath. RIGHT: a forked sharp foot, one tine longer. No flowing wave chain.',
'guyuanfu':'LEFT: a heavy low hooked cap. BODY: a short broad horizontal backbone with three differently angled downward branches, one compact brush crossing above the center and a small half-open hooked return at the lower right. RIGHT: a blunt downward foot with a narrow lifting tip. No battlement geometry.',
}
PAPER={
'liejiafu':'a short forked crown, a deliberately jagged descending main spine crossed by two separated oblique cuts, no loops, finishing in an asymmetrical split hooked foot',
'zhixuefu':'a small lopsided closed top knot, a straight descending spine crossed by three unequal short inward hooks, and a cupped return at the base; no peaked roof and no side loop',
'shumaifu':'a split loose crown, two narrow interwoven descending stems with one open crossing at midheight, one short slanted seal stroke near the bottom and unequal outward curled feet',
'sanlingfu':'a deliberately broken hooked crown, three descending short bent stem segments linked by thin brush traces, small outward hooks at different heights, and a detached tapered finishing stroke; no loop',
'ningshuangfu':'a single bent crown, a narrow vertical spine with three pairs of unequal short oblique branches, a small hooked crossing beneath them and a split pointed foot; not a symmetrical snowflake',
'keleifu':'a double hooked crown, one firmly stepped descending spine with three detached slanted short strokes to the left and a tight curled return at the base; no full circular loop',
'fuzhifu':'a low open hooked crown, a descending stem with two small irregular interlaced knots at different heights, alternate short side hooks and a branching hooked foot',
'xujiafu':'a short heavy cap, a descending backbone joined by three unequal shallow hooked returns, one oblique crossing near the base and a small pointed closing foot; no closed circles',
'yundianfu':'a sharp hooked cap, a stepped descending spine with two compact unequal open knots attached at different heights, one short slanted bar between them and a sharply hooked foot',
'fenmaifu':'a three-pronged uneven crown, two jagged descending stems joined by one deliberate diagonal bridge, one short crossing below and a single long tapered foot; no loops',
'jingtingfu':'a heavy divided crown, a strong stepped vertical axis, one compact angular brush knot in its lower third, two short unequal side ticks and a long straight pointed foot',
'guanjiafu':'one narrow spear-like hooked crown and long descending spine, three compact irregular crossing knots of decreasing size along it, finished by a sharp asymmetrical split foot; no circles or regular diamonds',
'shiyuanfu':'a tight open curled crown, a crooked descending spine crossed only from the left by two short strokes, one small sideways hook below and an inward curling foot',
'qingefu':'a light open hooked cap, a clean vertical main stroke with two outward hooked branches at unequal heights, one small sealing dash near the lower third and a clean tapering foot',
'xuzhangfu':'two nested uneven hooked crown strokes, a short upright spine with two slanted cross-strokes, a small loose open knot beneath and a firm tucked-in foot',
'huixifu':'one loose upper curled crown, a slightly bowed descending spine with three short breath-like slanted ticks on the right, one short crossing near the bottom and an upward hooked foot',
'yuzefu':'a hooked top cap, a descending axis joining three uneven small open knots, one short side seal stroke on the left and a soft cupped closing foot',
'tianjinfu':'an uneven three-tip hooked crown, a short descending crooked spine with two small separated ink dabs beside it, one slanted crossing below and a flaring forked foot',
'jifengfu':'two inward-facing hooked crown strokes of unequal size, a toothed descending axis with one oblique middle cross, a tight small knot at the base and a brief pointed foot',
}
for r in rows:
    redo=r['category']=='持续型' or r['code']=='liejiafu'
    if redo:
        for folder in ('原稿','50%'):
            src=B/folder/r['category']/(r['stem']+'.png')
            if src.exists():
                dst=old/folder/r['category']/src.name;dst.parent.mkdir(parents=True,exist_ok=True);shutil.move(src,dst)
        for key in ['source','original','export','original_size','export_size','alpha_bbox','original_sha256','export_sha256','generator']:
            r.pop(key,None)
        r['status']='pending_generation'
    if r['code']=='chiyanfu':
        r['actual_generation_prompt']=r['prompt']
        continue
    s=r['prompt'].split('\nLatest mandatory cinnabar treatment')[0]
    s=s.replace('connected angular brush strokes, two short crossbars, one small loop, tapering tail','the exclusive structured talisman design specified below')
    s=s.replace('flowing LEFT TO RIGHT in loose organic cursive strokes','arranged LEFT TO RIGHT in organized hand-brushed talisman-script strokes')
    s+='\nMandatory rune construction: match the disciplined HAND-DRAWN TALISMAN SCRIPT on the upright paper references. A recognizable talisman needs a compact hooked head/crown, an organized main spine, deliberately placed crossing short strokes, and a closing foot/tail. Recompose those relationships for the specified orientation. Each rune must be a single coherent ritual-script glyph, NOT casual cursive handwriting, a signature, a row of waves, a doodle, a modern geometric logo, or a repeated decorative border. Strokes should be confident, carefully placed, slightly asymmetric and variable in width, with natural pointed brush endings. Mostly solid cinnabar pigment, clean hand-drawn edges and only minimal broken-brush marks. Do not exaggerate ragged dry-brush texture. No ruler geometry, regular polygons or mechanically equal spacing. Do not copy the reference glyph itself. Preserve the upper purpose illustration and all established object painting qualities. No readable text.'
    design=SCROLL[r['code']] if r['category']=='持续型' else PAPER[r['code']]
    r['sigil_design']=design
    s+='\nExclusive structured rune for this item: '+design+'.'
    s+=('\nRune direction: HORIZONTAL, a single linked talisman structure progressing from LEFT head to RIGHT foot, at least 3:1 width-to-height, centered beneath the purpose illustration. This is the upright talisman construction thoughtfully laid sideways, not Western flowing handwriting.' if r['category']=='持续型' else '\nRune direction: VERTICAL, head above, main spine descending, foot below, centered beneath the purpose illustration.')
    s+='\nOutput canvas exactly SQUARE 1:1 with transparent margins on all sides, whole object visible.'
    r['prompt']=s
    (B/'prompts'/(r['stem']+'.txt')).write_text(s+'\n',encoding='utf-8')
(B/'prompts.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
(B/'sigil-designs.json').write_text(json.dumps({r['code']:r['sigil_design'] for r in rows},ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
p=ROOT/'docs/item-art-style-guide.md';s=p.read_text(encoding='utf-8');anchor='即使用圈结与折笔，也应随手书写而非机械描形。';s=s.replace(anchor,'手绘指现有竖版符箓那种有组织的符咒笔画：明确符头、主笔、穿插短笔与收尾，横卷把这种结构横向组织。不得随意挥写成签名、波浪、草率涂鸦；飞白只作少量点缀，不能靠毛边代替符咒结构。',1);p.write_text(s,encoding='utf-8')
print('Structured talisman script applied, casual-scroll drafts archived')
