"""Prepare the adopted nine herbs and locked-template prompts; never write assets."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BATCH = ROOT / 'output/imagegen/物品汇总/药材/新增九味_20261128'
TEMPLATE = ROOT / 'docs/sources/item-art-approved-template.txt'
QING = ROOT / 'output/imagegen/物品汇总/低品级增补_20261118/原模板重绘_20261118/item-armor-fp-qingtengjia.png'

# Prices are the user's halved base prices, not purchase prices.
SPECS = [
    ('baisuihua','白穗花','下品',2,'青禾原田埂、普通草坡','乳白花穗，灰绿细叶，清苦中带着淡淡花香。常作清毒与伤药的辅药。','田埂上不起眼的白穗，晒干后仍留一缕清香。','flower',
     'A compact harvested sprig of Bai Sui Hua: three unequal slender upright cream-white flower spikes, simple overlapping ivory florets, narrow gray-sage green leaves and slender stems joining below. Full intact sprig, mild diagonal lean, no root ball, no ribbon. Keep each flower spike legible through a few broad floret clusters; no hundreds of tiny petals.'),
    ('shiruzhi','石乳芝','下品',2,'旧祠阴湿石缝、山脚背阴地','乳白扇状菌盖，质地厚实。药性温和，常作调养气血与体力的辅药。','背阴石缝里长出的白芝，貌不惊人，却是药柜中耐用的一味。','fungus',
     'One Shi Ru Zhi medicinal fungus: a thick ivory fan-shaped cap with a scalloped pale cream rim, short stout curved warm-beige stalk, slightly tilted to reveal a simplified underside. Broad soft sculpted cap planes, two or three restrained growth bands. Whole mushroom, no rock, earth, roots, basket or cut slices. Clearly a harvested fungus, not a shell or jade carving.'),
    ('yanjiegen','岩节根','下品',2,'青岚山道碎石坡','黄褐粗根，节节分明，质地坚韧。常作温养筋骨类药物的辅药。','根在石下缓缓生长，一节一节撑过山间寒暑。','root',
     'One Yan Jie Gen harvested medicinal root: a thick ochre-brown slightly bent rhizome with four distinct irregular bamboo-like swollen joints, a few short branching rootlets and one simple cut end. Diagonal compact silhouette. Clearly underground root tissue, not a bamboo stick, ginseng human figure or coiled vine. Broad faceted root shading, only sparse simple creases, no dense hairs or microscopic bark grain.'),
    ('qingsuizhi','青髓芝','凡品',4,'叠翠峰湿润林下','青绿厚芝，断面呈浅玉色。蕴含温和灵气，可作气血回复类丹药的主药。','林雾浸润芝盖，折处如玉，药香藏在厚实的菌肉里。','fungus',
     'One Qing Sui Zhi medicinal spirit fungus: a broad thick rounded kidney-shaped moss-jade-green cap on a short asymmetrically curved stalk. A small natural break on one edge reveals pale jade-cream flesh; otherwise complete. Two broad painted growth bands, dark green outer edge, substantial opaque living fungus volume. Do not make crystalline jade, a glowing gem, translucent slime, pores or dense gills. Distinct from the ivory fan-shaped Shi Ru Zhi.'),
    ('huilanye','回岚叶','凡品',4,'青岚山道迎风石壁','银青狭叶，自然内卷。叶中留有清润灵气，可作灵力回复类丹药的主药。','山风过处，细叶微卷，将一缕清岚收在叶心。','leaf',
     'A single small connected Hui Lan Ye herb cutting: three long narrow silver-teal leaves, each naturally curling inward along its length, joined to one short curved stem. One main rising S-curve leaf and two smaller supporting leaves make a clean compact fan. Broad silver-green leaf planes with one central vein each, restrained lighter folded edges. No flowers, feathers, ribbon, bundle tie or smoke. Organic botanical leaves, not metal blades.'),
    ('ningluhua','凝露花','凡品',4,'西源药坡溪岸、瀑旁','淡蓝杯状花，花心常凝清露。药性清凉，可作清热护脉与火属性防护类丹药的主药。','瀑边清露凝在花心，日光照来，也不急着散去。','flower',
     'One Ning Lu Hua harvested flowering sprig: a single open pale ice-blue cup-shaped flower with five broad rounded petals and a restrained clear dew bead in its center; short gently curved stem and two simple blue-green leaves. Tilt flower toward viewer, intact compact silhouette. Pale blue petals shaded in broad hand-painted planes, organic unequal petal edges. No surrounding water, splash, icicles, frost particles, jewel core or luminous halo.'),
    ('chixushen','赤须参','凡品',4,'叠翠峰向阳坡地','红褐参身，赤须细长。药性温暖，可作益气与御寒类丹药的材料。','向阳坡上的老参，须根染赤，入药自有一股温厚劲道。','root',
     'One Chi Xu Shen harvested medicinal ginseng root: substantial tapering reddish-brown main root, two irregular short root branches and several long rust-red rootlets curling loosely downward. A short green stem stump with two modest leaves near its top. Full intact root in a compact diagonal composition. Clearly a plant root, not a person or creature. Use a small number of bold readable flowing rootlets, not dense hair or photorealistic wrinkles.'),
    ('fuzhangguo','伏瘴果','凡品',5,'西源药坡潮湿灌丛','暗紫浆果，果皮厚韧。可作木属性防护类丹药的主药，清毒用途依丹方搭配。','湿林灌丛中的紫果藏得很深，拨开厚叶才能看清。','fruit',
     'One small Fu Zhang Guo harvested fruiting twig: three plump dark aubergine-purple oval berries of unequal sizes, attached to a short woody fork with two thick muted deep-green leaves. Readable simple broad purple fruit volumes, restrained plum highlights, one central vein per leaf. No grapes in a huge cluster, poison skull, green mist, thorns, spikes, decorative glow or cut fruit. A compact coherent medicinal-fruit item.'),
    ('jinsuiguo','金髓果','良品',10,'叠翠峰N30·灵果树下','金黄温润的灵果，药性厚而不烈。可作滋养气血、温补筋骨类良品丹药的珍贵主药。','山岩间的老树凝聚灵气，结成金黄温润的果实，常引灵猿据树守候。','fruit',
     'Exactly one Jin Sui Guo spirit fruit: a full round golden-yellow fruit with subtle shallow natural lobes, short brown stem and two thick olive-green leaves. Retain family resemblance to the supplied Shan Ling Guo, but distinctly ripe honey-gold and amber-yellow rather than orange-red. Skin has broad warm painted highlights and a restrained amber richness, no speckles or surface pores. Opaque ripe fruit, not a metallic object, crystal sphere, red peach, gold ornament or glowing orb. No cut-open fruit, basket, tree or monkey.'),
]

def write(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')

def main():
    BATCH.mkdir(parents=True, exist_ok=True)
    if (BATCH/'manifest.json').exists():
        previous=json.loads((BATCH/'manifest.json').read_text(encoding='utf-8'))
        if any(r['status']!='prepared' for r in previous['items']):
            raise SystemExit('Existing generated art/provenance preserved; do not reset this batch.')
    template = TEMPLATE.read_text(encoding='utf-8')
    records = []
    for code,name,quality,price,source,description,flavor,shape,silhouette in SPECS:
        stem = 'item-cailiao-'+code
        ref = ROOT/'assets'/('item-enemy-yanbilingyuan-shanlingguo.webp' if shape=='fruit' else 'item-cailiao-qingtenggen.webp' if shape=='root' else 'item-cailiao-zhixuecao.webp')
        roles = 'Image 1: user-approved 青藤甲, authoritative shared 2D painted RPG-item finish and broad shading only; never copy armor. Image 2: existing approved botanical inventory item, reference for readable organic forms and plant-material color/shading only; create the distinct authored herb.'
        prompt = template.format(subject=f'{name}, {quality} medicinal raw material for 苍澜界', reference_roles=roles, material='Organic harvested medicinal plant or fungus tissue only, as specified below. Large clean painted color planes, sparse defining veins or growth bands; no manufactured trim, cloth, metal, string or detailed surface noise.',silhouette=silhouette,columns=1,rows=1,cells=1,orientation='Square inventory-icon composition, not permission to equip the material in combat. Center the coherent subject and leave roughly 12 percent transparent edge clearance.',ratio='1:1')
        for prefix in ['Use case:', 'Style reference:', 'Priority for this redraw:', 'Output:']:
            assert next(x for x in prompt.splitlines() if x.startswith(prefix)) == next(x for x in template.splitlines() if x.startswith(prefix))
        (BATCH/(stem+'.prompt.txt')).write_text(prompt,encoding='utf-8')
        records.append(dict(id='base.material.'+code,code=code,name=name,quality=quality,base_price=price,source_location=source,description=description,flavor_description=flavor,material_shape=shape,stem=stem,prompt_file=str(BATCH/(stem+'.prompt.txt')),references=[str(QING),str(ref)],planned_icon='res://assets/'+stem+'.webp',status='prepared'))
    write(BATCH/'manifest.json',dict(status='prepared',method='builtin_image_gen',download_scale=.5,items=records))
    write(ROOT/'docs/sources/herb-expansion-20261128.json',dict(status='approved_for_integration',pricing='user_halved_base_prices',harvest=dict(event_id='base.map_event.diecuifeng.encounter_n30',quantity=1,respawn_days=20,days=0,tool_bonus=False),items=records))
    print(BATCH)

if __name__=='__main__': main()
