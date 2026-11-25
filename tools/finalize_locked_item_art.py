"""Archive the six redraws; export authorized 50% PNGs without touching game assets."""
import argparse
import hashlib
import html
import json
import shutil
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
BATCH = ROOT / 'output/imagegen/物品汇总/低品级增补_20261118/原模板统一续绘_20261118'
PREVIOUS = BATCH.parent / '原模板重绘_20261118'
DOWNLOADS = Path('C:/Users/Administrator/Downloads')

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--deliver', action='store_true')
    args = parser.parse_args()
    specs = json.loads((BATCH / 'prompts.json').read_text(encoding='utf-8'))
    sources = json.loads((BATCH / 'generated-sources.json').read_text(encoding='utf-8'))
    assert len(specs) == len(sources) == 6
    template = (ROOT / 'docs/sources/item-art-approved-template.txt').read_text(encoding='utf-8')
    fixed = [line for line in template.splitlines() if '{' not in line]
    exports = BATCH / '下载副本'
    exports.mkdir(exist_ok=True)
    rows = []
    for spec, source in zip(specs, sources):
        assert all(line in spec['prompt'] for line in fixed)
        filename = spec['stem'] + '.png'
        original = BATCH / spec['category'] / filename
        original.parent.mkdir(exist_ok=True)
        if original.exists():
            assert digest(original) == digest(Path(source))
        else:
            shutil.copy2(source, original)
        export = exports / filename
        with Image.open(original) as im:
            assert im.mode == 'RGBA'
            assert im.width == im.height
            assert im.getchannel('A').getextrema() == (0, 255)
            size = im.size
            target_size = (im.width // 2, im.height // 2)
            im.resize(target_size, Image.Resampling.LANCZOS).save(export)
        with Image.open(export) as im:
            assert im.size == target_size
            assert im.getchannel('A').getextrema() == (0, 255)
        destination = DOWNLOADS / filename
        row = dict(spec, source=source, original=original.relative_to(ROOT).as_posix(), export=export.relative_to(ROOT).as_posix(), original_dimensions=list(size), export_dimensions=list(target_size), scale=0.5, alpha=True, original_sha256=digest(original), export_sha256=digest(export), fixed_prompt_blocks_verified=True, status='generated_pending_user_review', game_assets_replaced=False)
        if args.deliver:
            backup = None
            if destination.exists() and digest(destination) != digest(export):
                old_hash = digest(destination)
                backup = BATCH / '旧下载副本' / old_hash[:12] / filename
                backup.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(destination, backup)
                assert digest(backup) == old_hash
            shutil.copy2(export, destination)
            assert digest(destination) == digest(export)
            row.update(download=str(destination), download_verified=True, previous_download_backup=str(backup) if backup else None)
        rows.append(row)
    manifest = dict(date='2026-11-18', tool='built-in image_gen', template='docs/sources/item-art-approved-template.txt', template_sha256=digest(ROOT / 'docs/sources/item-art-approved-template.txt'), approved_reference=str(PREVIOUS / 'item-armor-fp-qingtengjia.png'), delivered=args.deliver, items=rows)
    (BATCH / 'manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
    cards = ['<article><h2>青藤甲 · 已认可基准</h2><a href="../原模板重绘_20261118/item-armor-fp-qingtengjia.png"><img src="../原模板重绘_20261118/下载副本/item-armor-fp-qingtengjia.png"></a><p>已认可，保持原稿</p></article>']
    for row in rows:
        file = row['stem']+'.png'
        cards.append(f'<article><h2>{html.escape(row["name"])}</h2><a href="{row["category"]}/{file}"><img src="下载副本/{file}"></a><p>{row["original_dimensions"][0]}² → {row["export_dimensions"][0]}² · 待审阅</p></article>')
    page = '<!doctype html><meta charset="utf-8"><title>原模板续绘 · 六件物品</title><style>body{background:#18242b;color:#eadfca;font:16px sans-serif;margin:28px}main{display:grid;grid-template-columns:repeat(auto-fit,minmax(270px,1fr));gap:20px}article{padding:16px;background:#26353b;border:1px solid #586460;border-radius:8px}img{display:block;width:100%;height:340px;object-fit:contain;background:repeating-conic-gradient(#304148 0% 25%,#2a383e 0% 50%) 50%/24px 24px}h2{font-size:19px}p{color:#b9c5c5}</style><h1>青藤甲认可模板 · 六件续绘</h1><p>共用固定提示词，内置 image_gen 绘制。六件新图待审阅，尚未替换游戏素材。点击查看原稿。</p><main>'+''.join(cards)+'</main>'
    (BATCH / 'preview.html').write_text(page, encoding='utf-8')
    text = '# 原模板统一续绘（2026-11-18）\n\n用户已认可原模板重绘青藤甲，明确以后所有物品必须沿用该提示词。\n\n- 固定模板：[`item-art-approved-template.txt`](../../../../../docs/sources/item-art-approved-template.txt)。逐字保留通用开头与画风／优先级／输出段。\n- [七件总览](preview.html)：青藤甲为已认可基准，本轮六件待用户审阅。\n- 五件防具原稿在`防具/`，青艾药囊在`法器/`，完整实际提示词在`prompts/`与`prompts.json`，来源／参考图／尺寸／哈希在`manifest.json`。\n- 内置image_gen逐件生成；每张使用已查看的认可青藤甲、同材质现用图、回春玉作为直接参考。没有使用本轮未认可新图作为后续参考。\n- 六件原稿均保留，下载副本宽高各50%，PNG透明通道保留。旧下载同名稿按哈希备份。\n- 已逐图目视核对器型、画风与完整性，校验Alpha、尺寸、固定提示词段和导出哈希；不改运行素材、数值、存档，不运行游戏测试。\n\n'+('六件已复制至`C:/Users/Administrator/Downloads`根目录，下载文件哈希一致。青藤甲既有下载稿保持。\n' if args.deliver else '下载副本已准备，待执行授权交付。\n')
    (BATCH / 'README.md').write_text(text, encoding='utf-8')
    print(json.dumps(dict(delivered=args.deliver, items=[{k:r[k] for k in ['name','original_dimensions','export_dimensions','alpha','fixed_prompt_blocks_verified']} for r in rows]), ensure_ascii=False))

if __name__ == '__main__':
    main()
