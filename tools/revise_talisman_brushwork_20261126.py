"""Record latest user requirement: unique, visibly hand-brushed cinnabar glyphs."""
from pathlib import Path
import json, shutil
ROOT=Path(__file__).resolve().parents[1]
B=ROOT/'output/imagegen/物品汇总/符箓/制作稿/三类符箓_横卷与薄纸_20261126'
GESTURES={
'ranrenfu':'a low wandering sweep that rises unevenly, interrupted by three differently sized flicking hooks, a tangled wet-brush crossing near the left, and a dry split exit to the right; fiery but abstract',
'zhenweifu':'an abrupt heavy descending start near the left, then a brisk rising sweep with uneven leaning cross-strokes, one loose hooked return and a long tapering rightward slash; forceful and restless',
'huxingfu':'a broad sheltering bowed brushstroke with uneven drooping ends, two loosely interwoven short strokes beneath it, and a soft heavy stop near the right; grounded yet distinctly asymmetric',
'bifengfu':'two airy offset sideways sweeps of unequal length with a small quick scrawled tangle between them and a sharp upward flick at the far right; rapid evasive rhythm',
'qingshenfu':'a light meandering sideways cursive stroke, several irregular short feathering flicks at its left, and a loose open curling exit; delicate alternating wet and dry brush pressure',
'jielingfu':'two loose unequal cursive loops linked by a gently dipping sweep, one loop partly open and the other compressed, a small slanted tick above, ending with a short absorbed brush stop',
'zhaoyingfu':'a broken sideways stroke that gathers into an off-center open eye-like cursive knot, scattered short uneven brush ticks above, and a thin wavering exit to the right',
'ruiyifu':'a fast angular sweep moving rightward through two irregular hooked turns, a thick compressed knot near the left, and a very fine extended rising tip; sharp without ruler-straight lines',
'guyuanfu':'a slow broad lateral brushstroke interrupted by three low unequal humps and two short downward drags, plus one rough supporting stroke below; heavy settled brush rhythm',
'chiyanfu':'a hooked descending stroke with a loose flaring crown, two unequal oblique crossing flicks, a small open knot on the right and a long sinuous dry-brush tail; vigorous flame-like cursive rhythm',
'liejiafu':'an abrupt broken descending stroke with rough staggered turns, two uneven lateral cuts crossing it at different angles, and a frayed forked ending; fractured cursive rhythm',
'zhixuefu':'a soft enclosed but lopsided top curl, a heavy slow descending stroke with several small inward brush catches, and a short cupped return at the bottom; gentle gathered rhythm',
'shumaifu':'two softly interwoven vertical cursive strokes of different weight, one loose open crossing in the middle, ending in unequal outward curls; relaxed flowing rhythm',
'sanlingfu':'a gradually thinning descending gesture broken into three irregular detached brush segments, with small stray side flicks moving away; open dispersing calligraphic rhythm',
'ningshuangfu':'a slender downward stroke with irregular alternating short side ticks, an off-center hooked start and a dry split tail; crisp pauses and restrained angular movement',
'keleifu':'a sharply turning descending brushstroke with three uneven slanting side dashes, ending in a small hastily curled hooked return; terse angular cursive rhythm',
'fuzhifu':'a wavering vine-like main stroke winding through two loose uneven cursive tangles, a few alternating caught-brush side hooks, ending in two unequal root-like drags',
'xujiafu':'a stack of three irregular cupped brush turns joined by a slightly leaning descending stroke, a heavy loose cap and a short hooked foot; compact mending rhythm',
'yundianfu':'two loosely curled open brush knots at unequal heights joined by a quick wavering stroke, a brief slanted dash between them and a long pointed exit below; coiled restless rhythm',
'fenmaifu':'two jagged wavering downward gestures converging into one long taper, bridged by a loose slanting stroke, with a few upward brush flicks near the uneven crown; scorching tangled rhythm',
'jingtingfu':'a thick sudden brush start splitting into irregular short branches, followed by a forceful descending series of hooked turns and a long dry ending; thunderous rapid cursive rhythm',
'guanjiafu':'one long leaning spear-like brushstroke, three loose irregular crossing knots of decreasing size along it, a blunt wet start and a dry split ending; penetrating continuous movement',
'shiyuanfu':'a lopsided loose spiral feeding into a crooked descending stroke, two short uneven leftward dashes and an open hooked return near the bottom; inward pulling rhythm',
'qingefu':'a loose airy open top loop, a slender descending stem with two uneven outward sweeping gestures at different heights, ending in a clean taper; light releasing rhythm',
'xuzhangfu':'two loosely nested sheltering brush turns of unequal size, a small rough central descending mark, a detached short hook below and one lifted corner flick; rebuilding layered rhythm',
'huixifu':'a long softly wavering descending S-like brush motion, one loose upper curl, a few short uneven slanting breath marks beside it, ending in an upward trailing flick',
'yuzefu':'three loose falling curls connected by a wandering stroke, the upper curl broad and wet and lower curls smaller and lighter, with a soft catching brush sweep below',
'tianjinfu':'several short unequal rising flame-like flicks feeding into a hooked descending stem, two small irregular brush dabs to the left and a frayed flaring finish; ember-like rhythm',
'jifengfu':'two inward swinging sharp but uneven brush hooks catching a crooked downward stroke, tangled into a small loose lower knot and released as a brief tapered downward cut',
}
rows=json.loads((B/'prompts.json').read_text(encoding='utf-8'))
old=B/'旧稿_几何符文_未采用';old.mkdir(exist_ok=True)
shutil.copy2(B/'prompts.json',old/'prompts-before-hand-brush.json')
for r in rows:
    for folder in ('原稿','50%'):
        src=B/folder/r['category']/(r['stem']+'.png')
        if src.exists():
            dst=old/folder/r['category']/src.name;dst.parent.mkdir(parents=True,exist_ok=True)
            shutil.move(src,dst)
    for key in ['source','original','export','original_size','export_size','alpha_bbox','original_sha256','export_sha256','generator']:
        r.pop(key,None)
    r['status']='pending_generation'
    s=r['prompt'].split('\nUnique cinnabar sigil design')[0]
    s=s.replace('one sparse HORIZONTAL cinnabar sigil below, running clearly LEFT TO RIGHT across the scroll','one sparse HAND-BRUSHED HORIZONTAL cinnabar talisman inscription below, flowing LEFT TO RIGHT in loose organic cursive strokes')
    s=s.replace('a SIMPLE SPARSE VERTICAL cinnabar-red talisman sigil','a SIMPLE SPARSE HAND-BRUSHED VERTICAL cinnabar-red talisman sigil')
    s+='\nLatest mandatory cinnabar treatment: the talisman rune must unmistakably look freely WRITTEN BY HAND with a soft Chinese calligraphy brush dipped in vermilion pigment. Organic, slightly lopsided cursive talisman writing, varying brush pressure, thick-to-thin transitions, bent hand-guided strokes, tapered lifting ends, a few restrained dry-brush breaks and pigment pooling at turns. Keep it elegant, readable at icon scale and moderately sparse. NO geometric logo, vector icon, ruler-straight lines, perfect circle, regular polygon, mirrored symmetry, evenly spaced repeats, solid uniform-width ribbon, stencil or mechanically printed symbol. The reference images still control the object painting style; do NOT copy their mechanically clean cinnabar shapes. These brush irregularities apply locally to the cinnabar marks, not dense texture across the paper. No readable words or modern lettering.\nDistinct handwritten gesture for THIS talisman: '+GESTURES[r['code']]+'.'
    s+=('\nWrite the rune freely across the lower paper from LEFT TO RIGHT with overall width about 3 times its height, with uneven natural calligraphic rhythm. Keep the separate purpose illustration modest in the upper area.' if r['category']=='持续型' else '\nWrite the rune freely DOWNWARD beneath the separate modest purpose illustration, with uneven natural calligraphic rhythm.')
    s+='\nCanvas requirement: exactly SQUARE 1:1 transparent image, full object surrounded by transparent margins; canvas shape independent of scroll shape.'
    r['prompt']=s;r['sigil_design']=GESTURES[r['code']]
    (B/'prompts'/(r['stem']+'.txt')).write_text(s+'\n',encoding='utf-8')
(B/'prompts.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
(B/'sigil-designs.json').write_text(json.dumps(GESTURES,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
p=ROOT/'docs/item-art-style-guide.md';s=p.read_text(encoding='utf-8');anchor='不能只替换用途图案。';s=s.replace(anchor,anchor+'朱砂必须具有自然手书笔意：粗细与提按变化、不完全规则的转折、少量飞白和墨色聚散；不得画成规整几何图形、对称标志或等宽矢量符号。即使用圈结与折笔，也应随手书写而非机械描形。',1);p.write_text(s,encoding='utf-8')
print('All29 updated to unique freehand brushwork; previous five outputs preserved as superseded')
if __name__=='__main__': pass
