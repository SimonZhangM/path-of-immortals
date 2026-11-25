"""Prepare prompts from the user-approved 2026-11-18 template, without rewriting style."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BATCH = ROOT / 'output/imagegen/物品汇总/低品级增补_20261118/原模板统一续绘_20261118'
SOURCE = ROOT / 'output/imagegen/物品汇总/低品级增补_20261118/原模板重绘_20261118/manifest.json'
TEMPLATE = ROOT / 'docs/sources/item-art-approved-template.txt'

def prepare():
    approved = json.loads(SOURCE.read_text(encoding='utf-8'))
    lines = approved['prompt'].splitlines()
    template = '\n'.join([lines[0], 'Subject: {subject}. A fresh redraw based on the established game art style. Reference images only establish the existing game\'s painting style, NOT objects to repeat.', 'Input images: {reference_roles}', 'Authored material: {material}', 'Authored silhouette and detail: {silhouette}', 'Inventory footprint: {columns} columns x {rows} rows ({cells} cells), not rotatable. {orientation} Use a {ratio} canvas aspect ratio; fit the whole object with balanced transparent margin, no cropping.', *lines[6:]])
    if TEMPLATE.exists():
        assert TEMPLATE.read_text(encoding='utf-8').strip() == template
    else:
        TEMPLATE.write_text(template + '\n', encoding='utf-8')
    qing = Path(approved['original']).as_posix()
    jade = (ROOT / 'assets/item-faqi-xp-huichunyu.webp').as_posix()
    specs = [
        ('缠藤护臂', 'item-armor-fp-chantenghubi', '防具', '凡品, 防具, 护具·臂, 木属性重甲', '藤编甲片为主，深绿皮革包边与棕色皮带为辅，少量朴素铜扣。', '单只中空前臂护甲，稍斜置，紧凑的护腕至前臂轮廓。与青藤甲同套的宽藤条交织，少量青叶，清楚的厚度与大明暗。仅少量顺纹，不画纤维、绒毛或密集磨损。', 'item-armor-fp-tengjiahutui.webp', 'approved rattan greave: rattan, green leather palette and family design reference; make a distinct compact forearm guard'),
        ('引泉护袖', 'item-armor-fp-yinquanhuxiu', '防具', '凡品, 防具, 护具·臂, 水属性灵甲', '法衣布料为主，浅灰青色，深青内衬；少量青玉扣。', '单只独立中空布护袖，从前臂到腕口，轻微斜置。与引灵法衣配套的浅青布褶和深青包边，少量流水刺绣，一枚小玉扣。以大块面褶皱表现柔软布料，不画纤维。无手、无金属甲片。', 'item-armor-fp-yinlingfayi.webp', 'approved water robe: cloth palette, painted folds and restrained embroidered trim for the matching sleeve'),
        ('引泉护履', 'item-armor-fp-yinquanhulv', '防具', '凡品, 防具, 护具·腿, 水属性灵甲', '法衣布料为主，浅灰青色，深青包边和布底；少量青玉扣。', '单只古式短中筒布靴，完整靴口、靴身、足尖与布底，轻微三分之四视角。与引灵法衣同套的浅青布褶、深青包边，少量流水刺绣和一枚小玉扣。概括布褶，不画纤维，无腿脚。', 'item-armor-fp-yinlingfayi.webp', 'approved water robe: cloth palette, painted folds and restrained embroidered trim for the matching boot'),
        ('赤铜护臂', 'item-armor-fp-chitonghubi', '防具', '凡品, 防具, 护具·臂, 火属性重甲', '赤铜甲片为主，暗红皮革衬底和系带为辅。', '单只中空铜质前臂护甲，紧凑、轻微斜置。清楚的弧形铜片体积与少量分片，暖色窄边高光，简洁克制的火纹刻饰。与赤铜甲同套。少量局部旧痕，不画密集锤纹斑点，无手。', 'item-armor-fp-chitongjia.webp', 'approved copper body armor: copper palette, broad metal shading, narrow edge highlights and family design'),
        ('赤铜胫甲', 'item-armor-fp-chitongjingjia', '防具', '凡品, 防具, 护具·腿, 火属性重甲', '赤铜甲片为主，暗红皮革衬底和系带为辅。', '单只铜质胫甲，稍斜置。上端较宽的弧形护膝、明确的胫骨中脊、下端向脚踝收窄，少量叠片和侧面绑带，与护臂轮廓区别明显。与赤铜甲同套的赤铜大面明暗和窄边高光，简洁火纹。无靴、无腿，不画密集锤纹斑点。', 'item-armor-fp-chitongjia.webp', 'approved copper body armor: copper palette, broad metal shading, narrow edge highlights and family design'),
        ('青艾药囊', 'item-faqi-xp-qingaiyaonang', '法器', '下品, 功能法器, 无属性', '米色布袋为主，灰绿布包边、普通系绳和少量干艾叶为辅。', '一只朴素饱满的小药囊，收口系绳，袋口露出少量干艾叶。米色布通过概括的褶皱和大明暗表现，艾叶为清楚简洁的叶片。没有逐根织线、毛绒叶面、玉石、符文或发光。完整单个药囊，低品级实用器物。', 'item-armor-fp-xibuyi.webp', 'approved plain cloth garment: broad painted beige cloth folds and restrained surface texture; do not depict a garment'),
    ]
    BATCH.mkdir(parents=True, exist_ok=True)
    items = []
    for name, stem, category, identity, material, silhouette, ref, role in specs:
        refs = [qing, (ROOT / 'assets' / ref).as_posix(), jade]
        roles = 'Image 1, approved 青藤甲: authoritative shared painting style, contour and detail density, not the target silhouette. Image 2, ' + role + '. Image 3, approved jade charm: shared crisp contour, restrained shading and painted finish; add jade only if authored material specifies it.'
        prompt = template.format(subject=name+' ('+identity+')', reference_roles=roles, material=material, silhouette=silhouette, columns=1, rows=1, cells=1, orientation='Compact single-object silhouette, balanced within the square.', ratio='1:1')
        for fixed in [lines[0], *lines[6:]]:
            assert fixed in prompt
        item = dict(name=name, stem=stem, category=category, prompt=prompt, reference_images=refs, status='pending_generation')
        items.append(item)
        (BATCH / 'prompts').mkdir(exist_ok=True)
        (BATCH / 'prompts' / (stem+'.txt')).write_text(prompt+'\n', encoding='utf-8')
    (BATCH / 'prompts.json').write_text(json.dumps(items, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
    approved['status'] = '用户已认可画风与本稿；2026-11-18要求以后固定复用此提示词模板'
    SOURCE.write_text(json.dumps(approved, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
    print(json.dumps(items, ensure_ascii=False))

if __name__ == '__main__':
    prepare()
