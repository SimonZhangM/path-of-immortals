"""Validate archived originals and refresh the completed review entry points."""
from pathlib import Path
from collections import Counter
import hashlib
import json
from html.parser import HTMLParser
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / 'output/imagegen/物品汇总'
FOLDER = BASE / '装备扩充_20261116'
path = FOLDER / 'manifest.json'
data = json.loads(path.read_text(encoding='utf-8'))
assert len(data['items']) == 51
assert len({r['id'] for r in data['items']}) == 51
assert Counter(r['category'] for r in data['items']) == {'武器': 13, '防具': 12, '法器': 26}
revisions = {
    23: 'Edit this jade bi inventory icon: remove ONLY the large cloudy white/gray background residue around the top-right cord. All space outside the intact jade disk, cord, beads and tassels must have clean true alpha transparency, including cord holes. Preserve the object, painting, silhouette, dimensions and colors. No glow or shadow outside the object.',
    47: data['items'][47]['prompt'] + '\nCritical clean silhouette: NO glow anywhere, NO bloom or lens flare even on the metal rim. All highlights must stay strictly inside the object boundary. Plain thin dark rim contour outside. No cord or tassel.',
}
checks = []
for i, row in enumerate(data['items']):
    dest = Path(row['destination'])
    assert dest.is_relative_to(BASE)
    assert row['status'] == '待用户审阅'
    digest = hashlib.sha256(dest.read_bytes()).hexdigest()
    assert digest == row['sha256'] == hashlib.sha256(Path(row['source']).read_bytes()).hexdigest()
    if i in revisions:
        row['revision_prompt'] = revisions[i]
        (dest.parent / 'prompt.txt').write_text(revisions[i] + '\n', encoding='utf-8')
    assert (dest.parent / 'prompt.txt').is_file()
    with Image.open(dest) as im:
        assert im.mode == 'RGBA'
        assert im.size == (row['width'], row['height'])
        alpha = im.getchannel('A')
        assert alpha.getextrema() == (0, 255)
        assert abs(im.width / im.height - row['size'][0] / row['size'][1]) < 0.002
        assert all(alpha.getpixel(p) <= 1 for p in [(0, 0), (im.width-1, 0), (0, im.height-1), (im.width-1, im.height-1)])
        checks.append({'id': row['id'], 'size': list(im.size), 'alpha': True, 'source_bytes_equal': True})
data['review_status'] = '51张制作稿齐备，待用户审阅；未替换运行图片'
path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
class GalleryLinks(HTMLParser):
    def __init__(self):
        super().__init__()
        self.images = 0
    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == 'img':
            self.images += 1
        for key in ('src', 'href'):
            if key in attrs:
                assert (FOLDER / attrs[key]).is_file(), attrs[key]
gallery = GalleryLinks()
gallery.feed((FOLDER / 'preview.html').read_text(encoding='utf-8'))
assert gallery.images == 51
(FOLDER / 'validation.json').write_text(json.dumps({'count': 51, 'checks': checks, 'runtime_assets_replaced': False}, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

def prepend_after_title(file, paragraph):
    text = file.read_text(encoding='utf-8')
    if paragraph not in text:
        title, rest = text.split('\n', 1)
        file.write_text(title + '\n\n' + paragraph + '\n' + rest, encoding='utf-8')

prepend_after_title(BASE / 'README.md', '2026-11-16新增**51件装备待审图**（13武器／12防具／26法器），已按实际占格逐件绘制并分类归档：[分类审阅图集](装备扩充_20261116/preview.html) · [逐件清单与提示词](装备扩充_20261116/README.md)。数值已接入，图片尚未替换运行素材；下方现用图统计为原收录快照。')
for category in ['武器', '防具', '法器']:
    prepend_after_title(BASE / category / 'README.md', '2026-11-16装备扩充的新图已存本分类制作稿目录，统一见[51件分类审阅图集](../装备扩充_20261116/preview.html)。均待用户审阅，尚未替换运行图片；下表为原现用图快照。')

replacements = {
    '00_新线程必读_当前进度与下一步.md': [('51件物品已接运行，配图制作中', '51件物品已接运行，51张配图待审完成'), ('[当前实现与剩余美术]', '[当前实现与美术审阅]')],
    'docs/02_专题路线图_后续设计任务.md': [('当前进入最终配图，先审后接。', '51张透明配图已齐，分类图集待用户审阅，尚未替换运行图。')],
    'docs/03_文档导航_按任务查阅.md': [('当前已接运行，美术待审。', '当前已接运行，51张美术已齐待审：[分类预览](../output/imagegen/物品汇总/装备扩充_20261116/preview.html)。')],
    'docs/equipment-expansion-integration.md': [('运行接入完成，图片进入最后制作阶段。', '运行接入完成，51张透明图片制作稿齐备，待用户审阅，尚未替换游戏素材。'), ('内置imagegen逐件制作，原图归武器／防具／法器制作稿；新图仍须用户审阅，未替换运行参考图。', '内置imagegen逐件制作完成，原图归武器／防具／法器制作稿；[51张分类审阅图集](../output/imagegen/物品汇总/装备扩充_20261116/preview.html)与提示词、来源和SHA256齐备。51张文件／原始字节／透明通道／占格比例检查通过；蓄波璧及静养盂另存透明边缘修订，旧稿保留。新图仍须用户审阅，未缩放、转WebP或替换运行参考图。')],
}
for filename, pairs in replacements.items():
    file = ROOT / filename
    text = file.read_text(encoding='utf-8')
    for before, after in pairs:
        assert before in text or after in text, (filename, before)
        text = text.replace(before, after, 1)
    file.write_text(text, encoding='utf-8')
prepend_after_title(ROOT / 'PROJECT_PROGRESS.md', '## 51件装备配图制作与归档完成（2026-11-16）\n\n承接本轮数值接入，使用内置imagegen依据8张现用参考逐件绘制51张透明PNG（13武器／12防具／26法器），实际列×行决定方形、纵向或横向构图。已归档至output/imagegen/物品汇总三类制作稿，装备扩充_20261116提供分类预览、逐件清单、提示词、来源和SHA256。蓄波璧清除多余底色；静养盂首轮局部修正仍有光斑，重绘后采用干净待审稿，旧稿保留。\n\n验证：51张文件、来源字节一致性、RGBA透明通道、四角Alpha≤1及占格宽高比检查通过，生成图逐件目视。没有缩放、转换WebP或替换assets，图片均待用户审阅与明确接入指令。此次美术收尾未重复玩法或鼠标测试；本轮已完成定向1540、强化1216、静态启动7项，旧功法综合51失败仍按前条披露。未改真实存档、未赠物、未提交推送。物品汇总与分类入口、核心00／02／03及实施正文已更新；下一步用户统一审图。')
print(json.dumps({'images_validated': 51, 'status': 'review_ready', 'runtime_assets_replaced': False}))

