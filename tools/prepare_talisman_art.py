"""Five talismans, with the approved style blocks preserved verbatim."""
from pathlib import Path
import hashlib
import json

ROOT=Path(__file__).resolve().parents[1]
BATCH=ROOT/'output/imagegen/物品汇总/符箓/制作稿/薄纸朱砂重绘_20261126'
def main():
    template=(ROOT/'docs/sources/item-art-approved-template.txt').read_text(encoding='utf-8').strip()
    refs=[ROOT/'output/imagegen/物品汇总/低品级增补_20261118/原模板重绘_20261118/item-armor-fp-qingtengjia.png',ROOT/'output/imagegen/物品汇总/符箓/参考/口袋修仙_20261126/talisman_batch10_057_1x1.webp',ROOT/'assets/item-faqi-xp-huichunyu.webp']
    roles='Image 1, user-approved 青藤甲: authoritative common painting style, broad shaded planes, crisp contours and restrained detail. Image 2, Pocket Cultivation light-feather talisman: STRUCTURE REFERENCE ONLY, a single broad flat thin paper with a small purpose motif, NOT its exact design or texture. Add our own simple vertical cinnabar sigil below the purpose motif. Image 3, current 回春玉: shared 2D painted finish and crisp readable curves only; do not add jade, cords or metal.'
    specs=[
      ('zhenweifu','振威符','warm golden-ochre paper; vermilion cinnabar decorative seal','one single upright rectangular paper talisman, slightly tilted clockwise, a broad simple top fold and gently curved lower tip. One bold symmetrical rising spear-flame emblem in vermilion, a small sun disk above and two strong outward angular strokes below. The emblem is an abstract ornamental seal, not letters or readable writing. No tassels.'),
      ('huxingfu','护行符','warm pale ochre paper; deep cinnabar-red decorative seal','one single rectangular paper talisman, slightly tilted counterclockwise, a shallow folded top lip and nearly straight lower edge. One bold rounded enclosing double-arch shield emblem in deep cinnabar, with a central diamond and two short horizontal protective bars. Abstract ornamental seal, not letters or readable writing. No tassels.'),
      ('bifengfu','避锋符','warm ivory-ochre paper; dark cinnabar-red decorative seal','one single slender rectangular paper talisman, slightly tilted clockwise, subtly bending in an S along its length with a clearly folded lower corner. One large pair of opposing curved crescent blades forming an open diamond emblem, plus two short sweeping red strokes below. The pair signifies two protections; abstract ornamental seal, not letters or readable writing. No tassels.'),
      ('qingshenfu','轻身符','muted pale sage-tinted ochre paper; cinnabar-red decorative seal','one single rectangular paper talisman, slightly tilted counterclockwise, lightweight gently curled bottom corner. One bold flowing wing-and-wind spiral emblem in cinnabar, consisting of three broad feather-like strokes around an open curl, with a short wave below. Abstract ornamental seal, not letters or readable writing. No tassels.'),
      ('jielingfu','节灵符','muted pale blue-gray tinted ochre paper; cinnabar-red decorative seal','one single rectangular paper talisman, slightly tilted clockwise, a shallow upper fold and lower tip gently bending forward. One bold closed circular loop enclosing a small teardrop emblem in cinnabar, with two short inward curling channels beneath it. Abstract ornamental seal, not letters or readable writing. No tassels.'),
    ]
    BATCH.mkdir(parents=True,exist_ok=True)
    (BATCH/'prompts').mkdir(exist_ok=True)
    rows=[]
    for code,name,material,silhouette in specs:
        motifs={
          'zhenweifu':'a small vermilion spearhead with two outward flame-like strokes, symbolizing forceful attack',
          'huxingfu':'a small vermilion enclosing shield-shaped arch around a diamond, symbolizing protection',
          'bifengfu':'two small opposing vermilion curved blade strokes with an open gap, symbolizing evading two blows',
          'qingshenfu':'a small muted green-gray feather with two airy curves, symbolizing conserving physical effort',
          'jielingfu':'a small muted blue spiral enclosing a drop, symbolizing conserving spiritual energy',
        }
        silhouette='A SINGLE exposed flat thin sheet of talisman paper, moderately broad upright rectangle about 0.62 width to height, tilted only 8 degrees; fully visible front face. Natural straight top edge, gently uneven sides, one tiny curled lower corner; no folded-over top, no flap, no envelope, no pouch, no scroll rods, no layered backing, no thick frame. A very fine simple ochre border printed directly on paper. In the upper third place '+motifs[code]+'. Below it, a SIMPLE SPARSE VERTICAL cinnabar-red talisman sigil runs down the central axis: connected angular brush strokes, two short crossbars, one small loop and a tapering tail, with ample bare paper around it. The sigil must read as a magical decorative seal, not a label, not readable characters or numbers. The upper motif is modest, never a giant full-page emblem. No tassels or hanging hardware.'
        prompt=template.format(subject=f'{name}, a 良品 paper talisman for a qi-refining cultivator',reference_roles=roles,material=material+'; matte thin paper shown with broad clean shading, just two subtle soft creases, no dense fibers or surface speckles',silhouette=silhouette,columns=1,rows=1,cells=1,orientation='One compact single paper, broad enough to read as an inventory icon and fully contained within a square.',ratio='1:1')
        for line in template.splitlines():
            if line.startswith(('Use case:','Style reference:','Priority for this redraw:','Output:')): assert line in prompt
        stem='item-talisman-lp-'+code
        (BATCH/'prompts'/f'{stem}.txt').write_text(prompt+'\n',encoding='utf-8')
        rows.append(dict(code=code,name=name,stem=stem,prompt=prompt,reference_images=[p.as_posix() for p in refs],status='pending_generation'))
    (BATCH/'prompts.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    (BATCH/'references.json').write_text(json.dumps([dict(path=p.as_posix(),sha256=hashlib.sha256(p.read_bytes()).hexdigest()) for p in refs],ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('Prepared 5 prompts with fixed template; no assets or save writes.')
if __name__=='__main__': main()
