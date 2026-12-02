"""Fill only approved subject/material fields; lock the four shared style lines."""
import json
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
TEMPLATE=(ROOT/'docs/sources/item-art-approved-template.txt').read_text(encoding='utf-8')
ARMOR=ROOT/'output/imagegen/物品汇总/低品级增补_20261118/原模板重绘_20261118/item-armor-fp-qingtengjia.png'

def main():
    specs=[
        ('金髓丹','jinsuidan','丹药','良品','ivory glazed ceramic with muted honey-gold trim, a small deep olive silk cord and amber stopper',
         'One compact, broad round medicine vial with a short neck and a fitted amber-gold domed stopper; ivory body with two simple warm-gold flowing cloud motifs, a small olive side knot and short ribbon. The silhouette is substantial and balanced, distinct from the existing reference bottle. The medicine is a precious fruit-based immediate vitality and stamina restorative; express this through the warm golden glaze, not effects or lettering. No loose accessories beyond the attached knot.',
         'item-danyao-fp-peiyuandan.webp','current medicine vial, porcelain planes and restrained warm trim; create a distinct bottle'),
        ('凝息丹','ningxidan','丹药','凡品','pale blue-green porcelain, dark teal cotton cord, blue-gray ceramic stopper',
         'One small pear-shaped medicine vial, a slender short neck above a rounded tapered body, simple fitted blue-gray stopper, broad pale-cyan painted highlights and a restrained dark teal flowing curl on its belly. A small teal knot with two short cloth tails hugs the neck. Compact diagonal three-quarter posture. This is an instant spirit restorative, conveyed by cool clear color; no luminous aura, no text, no microscopic glaze crackle.',
         'item-danyao-xp-huilingdan.webp','current spirit pill vial: hand-painted ceramic, broad lighting, cloth knot palette; do not repeat its open-lid arrangement'),
        ('清伤丹','qingshangdan','丹药','凡品','warm white ceramic, soft sage-green glazed ornament, gray-green cloth and plain brown cord',
         'One squat oval medicine jar with a slightly flattened broad body and short upright neck, modest sage-green lid and one folded pale cloth pad under the lid, tied with a small simple gray-green knot. One sparse leaf-shaped glazed ornament across the white belly. A clear compact complete silhouette, a gentle medicinal feeling; no detailed leaf veins, no written label, no glow. Distinct from the other two tall-necked vials.',
         'item-danyao-xp-huilingdan.webp','current medicine vial: painted white ceramic and simply folded cloth; create a distinct closed squat jar'),
        ('金纹蕨','jinwenjue','药材','凡品','gray-green fern leaves and short brown rootstock, subdued dark-gold main veins',
         'One harvested fern specimen: three arching fern fronds of different lengths plus one modest tightly curled young tip, attached to a single short rootstock with a few rootlets. Broad clean paired leaflets with restrained dark-gold central veins; plant tissue, not metal. Gray-green faces with simple painted highlights. Natural asymmetric growth, recognizable fern outline, restrained number of leaflets and little vein detail. Complete uprooted plant, no earth mound or pot.',
         'item-cailiao-huilanye.webp','current herbal leaves: gray-green painted planes, natural contour and restrained vein detail; make fern fronds'),
        ('厚土苓','houtuling','药材','凡品','gray-yellow and warm ochre fungal sclerotium, cream inner flesh, a few short brown rootlets',
         'One irregular squat underground medicinal fungal sclerotium, formed by three connected rounded lobes, a few broad earthy folds and shallow dark seams. A small naturally chipped side reveals smooth pale-cream fungal flesh and helps distinguish it from a stone. Only a few short tapered rootlets. Subtle clay-yellow and gray-ochre surfaces, large painted planes, no granular dirt texture, no mushroom umbrella or gills, no earth mound, no pot. Compact diagonal three-quarter specimen.',
         'item-cailiao-shiruzhi.webp','current medicinal fungus: warm organic planes, cream shading and clean edges; create a rootlike underground sclerotium, not a fan mushroom'),
    ]
    manifest=[]
    for name,short,category,quality,material,silhouette,reference,role in specs:
        folder=ROOT/f'output/imagegen/物品汇总/{category}/炼丹增补_20261201'
        folder.mkdir(parents=True,exist_ok=True)
        grade = {'下品': 'xp', '凡品': 'fp', '良品': 'lp'}[quality]
        stem=(f'item-danyao-{grade}-' if category=='丹药' else 'item-cailiao-')+short
        roles='Image 1, approved 青藤甲: authoritative shared painting style, contour and detail density, not the target silhouette. Image 2, '+role+'.'
        prompt=TEMPLATE.format(subject=f'{name}, {quality}, '+('丹药 inventory medicine vial' if category=='丹药' else '草木药材 inventory ingredient'),
            reference_roles=roles,material=material,silhouette=silhouette,columns=1,rows=1,cells=1,
            orientation='Compact centered single-item composition for a square inventory cell.',ratio='1:1')
        for line in TEMPLATE.splitlines():
            if line.startswith(('Use case:','Style reference:','Priority for this redraw:','Output:')): assert line in prompt
        (folder/f'{stem}.prompt.txt').write_text(prompt,encoding='utf-8')
        manifest.append(dict(name=name,stem=stem,category=category,id=('base.map_item.' if category=='丹药' else 'base.material.')+short,
            prompt=prompt,reference_images=[ARMOR.as_posix(),(ROOT/'assets'/reference).as_posix()],original=(folder/f'{stem}.png').as_posix(),status='prepared_not_generated',scale=0.5))
    out=ROOT/'output/imagegen/物品汇总/炼丹增补_20261201.json'
    out.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(out)

if __name__=='__main__':main()
