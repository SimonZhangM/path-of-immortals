"""Prepare nine item prompts with the user's four locked style paragraphs."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BATCH = ROOT / 'output/imagegen/物品汇总/暗器/新增暗器_20261202'
TEMPLATE = (ROOT/'docs/sources/item-art-approved-template.txt').read_text(encoding='utf-8')
ARMOR = ROOT/'output/imagegen/物品汇总/低品级增补_20261118/原模板重绘_20261118/item-armor-fp-qingtengjia.png'

SPECS = [
 ('bojiabiao','cool gray steel blade and a small warm ivory tooth insert, dark metal binding',
  'ONE compact armor-peeling throwing dart, diagonally oriented from lower left sharp point to upper right short butt. A broad asymmetrical leaf-shaped steel cutting head with three shallow backward-facing cutting notches along one side; a single broad raised central ridge, two large readable steel faces. A narrow ivory tooth wedge is inset near the base, gripped by a plain dark iron collar. Short integrated metal tail, no sword hilt or long handle, no tassel. Distinct, practical, complete silhouette.',
  'item-anqi-fp-liuyebiao.webp','approved throwing blades: steel planes and edge treatment, not the three-blade count or tassels'),
 ('liaoyading','a warm ivory beast fang with a narrow dark iron collar and simple iron cap',
  'ONE slightly curved beast-fang throwing spike, diagonally from lower left pointed tip to upper right thick root. The long fang tapers continuously to a sharp natural point; its rounded base is held in a short dark iron sleeve with two broad bands. A small flat iron end cap, no handle and no feathers. One restrained groove and broad ivory-to-warm-gray shaded faces convey bone; avoid cracks covering the whole surface. Clearly a crafted fang spike rather than a dagger or loose tooth specimen.',
  'item-enemy-heiweicishu-yingmenchi.webp','approved tooth: bone color planes and natural taper, adapted into one iron-collared throwing spike'),
 ('fuzusuochui','dark gray iron weights joined by muted gray-brown cord braided with spider silk',
  'ONE complete two-ended cord-weight throwing tool: exactly two modest rounded faceted iron weights, one at each end of ONE continuous short flexible cord. Arrange the cord in a loose shallow S-shaped curve so both attached weights and both attachment loops are clearly visible; upper-left weight slightly larger in perspective, lower-right weight slightly farther away. The cord is moderately thick with only a few broad braid divisions. Compact balanced square silhouette, neither tangled nor a long whip, no hand grip, no loose additional weights.',
  'item-weapon-xp-pibian.webp','approved whip: clear broad braided cord and flexible curve treatment, not the long handle or leather material'),
 ('zhuifengyubiao','silver-gray steel with muted teal accents and two pale gray-green feathers',
  'ONE streamlined feather throwing dart, diagonally from lower left blade point to upper right fletching. The steel head is a slim leaf-shaped cutting blade with a slightly swept profile and one restrained curved channel. At the short narrow butt are exactly two natural pale gray-green feathers, compact and swept backward, with a small plain dark binding. Feathers have a few broad vane groups, not microscopic barbs. Strong visual difference from a handled knife: short dart body, purposeful fletching, no long hilt, no large gems or flying wind ribbons.',
  'item-anqi-fp-liuyebiao.webp','approved throwing blades: broad steel shading, cool palette and crisp edges, not its grouped blades or cloth tassels'),
 ('liekezhui','gray steel reinforced with dark green-gray hard shell plates',
  'ONE short armor-splitting throwing awl, diagonal from lower left sharp point to upper right broad rounded butt. A stout tapered steel cone has three broad spiraling ridges, clearly hand-forged with simple large faces, not a precision machine drill. The rear third is reinforced by three overlapping dark green-gray shell segments and one plain metal rim. Compact heavy profile, fully visible point and butt, no handle, no screw threads of tiny repeated pitch, no gemstones or chains.',
  'item-anqi-fp-liuyebiao.webp','approved steel blades: steel face highlights and hand-painted finish, adapted to a thick shell-reinforced awl'),
 ('chizonghuoji','aged reddish copper, a restrained dark red mane tuft, one small dull jade seal',
  'ONE ancient copper fire-caltrop projectile. A compact rounded copper core with four thick triangular points extending in different directions, all fully visible and connected, readable as a single spiked object. Three-quarter view with broad warm-copper planes and narrow bright edges. A small reddish mane tuft is tucked into one seam, and one modest dull pale-jade plug seals the center. Red remains localized to the tuft and copper tint. No live flames, smoke, floating embers, ornate crown shape, modern fuse or cluster of multiple caltrops.',
  'item-armor-fp-chitongjia.webp','approved copper armor: copper palette, large painted planes and narrow highlights, not armor shape'),
 ('shuangxizhu','pale ice-blue jade shell containing sealed milky-white organic fluid',
  'ONE compact spherical jade projectile, mildly flattened at the rear, with a delicate broad overlap seam running diagonally around the shell. A cloudy milky core is visible through a few large pale blue translucent color planes; a tiny flat cloudy-jade plug closes the shell. Quiet cool color, simple soft sheen and sharply defined outer contour. Its thin sealed jade capsule construction distinguishes it from a solid gemstone. No dangling charm, metal claw setting, frost needles, icicles, surrounding mist, floating particles or scattered smaller beads.',
  'item-faqi-xp-huichunyu.webp','approved jade charm: broad translucent jade color planes and crisp contour, changed into a blue sealed sphere without cord'),
 ('zhenmingdan','warm ochre ceramic shell, dark slate-gray taut organic membrane, simple dark binding',
  'ONE squat oval clay sound-projectile with a slightly tilted three-quarter view. The front has one shallow circular recessed opening covered by a taut dark slate-gray membrane; a thick rounded earthen rim securely holds it. One broad clay seam and a short dark binding around the rear half. The membrane is smooth and muted, with a single broad soft highlight, no woven lattice. Distinct from a bottle: no neck, no stopper, no handle. No lit fuse, sparks, smoke or modern grenade markings; no scattered pieces. Compact intact ancient crafted object.',
  'item-faqi-lp-shoumingtaou.webp','approved pottery artifact: warm clay planes and restrained surface treatment, not humanoid silhouette'),
 ('shimaizhen','dark steel with a restrained dusky green poison coating, small dark violet binding',
  'ONE slender straight meridian-corroding throwing needle, diagonally spanning lower left sharp tip to upper right thick short butt. A long dark-steel four-sided needle tapers cleanly; the last quarter near the tip bears a thin muted green coating that follows the steel rather than dripping. The thicker rear collar has two simple shallow carved curves and a short dark-violet wrap ending in two very short tied tails. Crisp single-needle profile, steel edge highlight, no handle, no multiple needles, no poison smoke, no green glow or floating liquid.',
  'item-anqi-fp-duzhen.webp','approved poison needles: dark steel, restrained purple accents and slender needle identity; use only one needle and omit its smoke and glow'),
]

def main():
 items={r['id']:r for r in json.loads((ROOT/'data/maps/inventory_items.json').read_text(encoding='utf-8-sig'))}
 BATCH.mkdir(parents=True,exist_ok=True)
 result=[]
 for code,material,silhouette,reference,role in SPECS:
  item=items['base.map_item.throwable_'+code]
  stem=Path(item['planned_icon']).stem
  refs=[ARMOR.as_posix(),(ROOT/'assets'/reference).as_posix()]
  roles='Image 1, approved 青藤甲: authoritative shared painting style, contour and detail density, not the target silhouette. Image 2, '+role+'.'
  prompt=TEMPLATE.format(subject=f"{item['name']}, {item['quality']}, 暗器, {item['damage_type']} attack, {item['element'].split('.')[-1]} element",reference_roles=roles,material=material,silhouette=silhouette,columns=1,rows=1,cells=1,orientation='Compact centered single-item diagonal or rounded composition for one square inventory cell.',ratio='1:1')
  for line in TEMPLATE.splitlines():
   if line.startswith(('Use case:','Style reference:','Priority for this redraw:','Output:')):assert line in prompt
  (BATCH/(stem+'.prompt.txt')).write_text(prompt,encoding='utf-8')
  result.append(dict(id=item['id'],name=item['name'],quality=item['quality'],stem=stem,footprint=[1,1],material_tags=item['material_tags'],prompt=prompt,reference_images=refs,original=(BATCH/(stem+'.png')).as_posix(),status='prepared_not_generated',download_scale=.5))
 target=BATCH/'manifest.json'
 if target.exists():raise RuntimeError('Batch already exists; preserve generation records.')
 target.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
 print(target)

if __name__=='__main__':main()
