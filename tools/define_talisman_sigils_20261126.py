"""Persist unique abstract cinnabar designs after user's latest art direction."""
from pathlib import Path
import json, shutil
ROOT=Path(__file__).resolve().parents[1]
B=ROOT/'output/imagegen/物品汇总/符箓/制作稿/三类符箓_横卷与薄纸_20261126'
DESIGNS={
'ranrenfu':'a long left-to-right rising angular stroke, THREE short upward flame-hook branches spaced along it, one diamond knot near the left end, and a split flame-fork tail at the right; no circles',
'zhenweifu':'a wide symmetrical wing-like zigzag, a central downward spear-point, two short outward hooked side strokes, and two separated short dots underneath; no circle or diamond',
'huxingfu':'a low broad enclosing arch open at the bottom, TWO square corner knots at its ends, and a short central horizontal bar within; sturdy protective geometry, no long tail',
'bifengfu':'TWO offset parallel sweeping horizontal crescent strokes with a small open triangle between them and one sharp backward hook on the right; no enclosing ring',
'qingshenfu':'a single long flowing S-curve laid horizontally, three short feather-like diagonal branches at its left, and a small loose spiral finishing at the right',
'jielingfu':'a broad continuous horizontal infinity-like double loop with an angular central crossing, a short vertical tick above each loop, and a tapered rightward exit stroke',
'zhaoyingfu':'an open diamond at the center of a straight horizontal brush axis, THREE separated short ray strokes above the diamond and one small hooked end on either side',
'ruiyifu':'a strong rightward chevron spear line, TWO nested open triangular teeth along its middle, with a short descending hook at its left root; no loops',
'guyuanfu':'THREE connected low square battlements in a horizontal row, a broad separate foundation stroke beneath them, and small downturned hooks at both outer ends',
'chiyanfu':'a peaked open roof at the top, one central angular descending stem crossed by TWO broad bars, a round loop jutting to the right below the bars, ending in a long sinuous flame-like tail; preserve this distinctive approved-paper-like form only on this talisman',
'liejiafu':'a jagged descending lightning-like main stem cutting through TWO staggered broken square brackets, finished by a sharp fork pointing down; no circles and no roof',
'zhixuefu':'a droplet-shaped closed loop at the top, a straight downward stem with THREE paired short inward-facing hooks, and a small flat-bottom U-shaped cup at the base; no crossbars',
'shumaifu':'TWO interlacing flowing vertical curves joining at one oval knot in the middle, ending in two gently outward curled roots; airy and open, no angular roof',
'sanlingfu':'THREE separated diminishing angular chevrons descending around a broken central stem, with two short rays escaping to either side; open dispersed form without loops',
'ningshuangfu':'a narrow central vertical stem with SIX symmetrical short diagonal branches like an abstract ice crystal, capped by a tiny diamond and ending in a two-prong point',
'keleifu':'a single descending sharply stepped zigzag, THREE short detached parallel slashes on its left, and a small squared spiral at its bottom right',
'fuzhifu':'a gently curved vertical vine-like stem encircled by TWO angular loose knots at different heights, three alternating side hooks, and a split root end',
'xujiafu':'THREE stacked shallow square U shapes joined by a short vertical spine, a separate broad cap above, and a single pointed diamond foot; no circles',
'yundianfu':'TWO small open circular loops stacked vertically on a sharp central zigzag, one short right-side horizontal tick between the loops, and a tapered hooked foot',
'fenmaifu':'TWO vertical jagged flame-like stems converging into one sharp lower tip, joined by a single oblique diagonal bridge at midheight, with three tiny upward hooks at the crown',
'jingtingfu':'a bold vertical lightning zigzag with a wide trident crown, one broken rectangular knot at its lower third, ending in a long straight spear point',
'guanjiafu':'a long straight descending spear axis piercing THREE separate open diamonds, largest at top and smallest below, ending with a sharply split two-prong tip',
'shiyuanfu':'a counterclockwise open spiral crown feeding into a descending angular hooked stem, TWO short bars only on the left, and an open crescent foot on the right',
'qingefu':'a wide open circular crown with a clean gap at top, a calm straight vertical stem below it with TWO mirrored outward crescent branches, ending in a small downward triangle',
'xuzhangfu':'TWO stacked squared arches enclosing a central short vertical line, a tiny diamond suspended underneath, and outward-facing hooks at the upper corners',
'huixifu':'a long soft vertical S-shaped main stroke with ONE loose loop near its upper third, three short diagonal breath-like strokes on the right, and an upward-curling tail',
'yuzefu':'THREE descending open teardrop loops joined along a wavy vertical axis, with a short curved bowl stroke below the final drop; no straight crossbars',
'tianjinfu':'a compact three-prong flame crown on a narrow hooked vertical stem, TWO detached diamond-shaped ember marks to the left, and a short flaring split tail',
'jifengfu':'TWO inward-facing sharp crescent hooks framing a vertical saw-tooth stroke, meeting at a single hollow diamond knot at the base and ending in a short downward point',
}
rows=json.loads((B/'prompts.json').read_text(encoding='utf-8'))
old=B/'旧稿_纵符横卷_未采用';old.mkdir(exist_ok=True)
shutil.copy2(B/'prompts.json',old/'prompts-before-unique-sigils.json')
for r in rows:
    if r['code'] in ('ranrenfu','zhenweifu'):
        for folder in ('原稿','50%'):
            src=B/folder/r['category']/(r['stem']+'.png')
            if src.exists():
                dst=old/folder/r['category']/src.name;dst.parent.mkdir(parents=True,exist_ok=True)
                shutil.move(src,dst)
        for key in ['source','original','export','original_size','export_size','alpha_bbox','original_sha256','export_sha256','generator']:
            r.pop(key,None)
        r['status']='pending_generation'
    s=r['prompt']
    if r['category']=='持续型':
        s=s.replace('one compact sparse VERTICAL cinnabar sigil below, connected angular brush strokes with two short crossbars and one tapering tail','one sparse HORIZONTAL cinnabar sigil below, running clearly LEFT TO RIGHT across the scroll')
    s+='\nUnique cinnabar sigil design (mandatory, overrides any generic symbol wording): '+DESIGNS[r['code']]+'. Treat this as ONE distinct abstract brush-drawn magical seal, not letters or readable text. Do not reuse the seal visible in the references. '
    s+=('Make its overall width at least THREE times its height; the rune itself reads horizontally from left to right, NOT a vertical symbol rotated on the page. ' if r['category']=='持续型' else 'Keep this unique sigil vertically oriented below the purpose motif. ')
    s+='Canvas requirement: output exactly a SQUARE 1:1 image with transparent margins on all sides; the object shape does not determine canvas aspect ratio.'
    r['prompt']=s;r['sigil_design']=DESIGNS[r['code']]
    (B/'prompts'/(r['stem']+'.txt')).write_text(s+'\n',encoding='utf-8')
(B/'prompts.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
(B/'sigil-designs.json').write_text(json.dumps(DESIGNS,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print('29 unique sigils defined; sustained runes horizontal; two superseded scrolls archived')
