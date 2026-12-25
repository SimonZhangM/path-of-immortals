"""Verify the weapon reference. Only --write refreshes its tables and keyword markup."""
import difflib
import html
import re
from pathlib import Path

from build_equipment_description_review import ELEMENT, equipment_versions, proposed, read

from content_build import batch, options

if __name__ == '__main__':
    cli = options()

ROOT = Path(__file__).resolve().parents[1]
GUIDE = ROOT / 'docs/武器百科.md'
STAGES = ('未强化', '强化一次', '强化二次')
GRADES = ('下品', '凡品', '良品', '上品', '灵品', '玄品', '仙品')
REALMS = ('凡人', '炼气', '筑基', '结丹', '元婴', '化神')
TYPES = ('斩击', '穿刺', '钝击')
# XplorMD uses its own matching preset because it filters document styles.
PANEL = ('background:#d9e3ef;color:#141c28;border:1px solid #bdcddd;'
         'border-radius:10px;padding:.7em 1em;line-height:1.85;max-width:48em')


def keyword_highlighter(terms):
    """Mirror ItemTooltip.highlighted_keywords and _keyword_color for the Markdown view."""
    tooltip = batch.read_text(ROOT / 'scripts/ui/item_tooltip.gd', encoding='utf-8')
    effects = batch.read_text(ROOT / 'scripts/systems/effect_system.gd', encoding='utf-8')

    def constant(source, name):
        return source.split(f'const {name} := {{', 1)[1].split('\n}', 1)[0]

    styles = re.findall(r'"([^"]+)":\s*\{"color":\s*"(\w+)",\s*"icon":\s*"res://([^"]+)"', constant(tooltip, 'RESOURCE_STYLES'))
    resources = {word: color for word, color, path in styles}
    icons = {word: path for word, color, path in styles}
    icons.update(re.findall(r'"([^"]+)":\s*"res://([^"]+)"', constant(tooltip, 'DEFENSE_ICONS')))
    if not {'护甲', '护盾'} <= icons.keys() or any(not (ROOT / path).is_file() for path in icons.values()):
        raise ValueError('请核对悬浮框资源与防护图标')
    attacks = re.findall(r'^\s*"([^"]+)":', constant(effects, 'ARMOR_MULTIPLIERS'), re.M)
    default = re.search(r'const KEY_COLOR := "(\w+)"', tooltip)
    attack = re.search(r'if EffectSystem\.ARMOR_MULTIPLIERS\.has\(word\):\s*return "(\w+)"', tooltip)
    if not default or not attack or not set(TYPES) <= set(attacks) or not {'气血', '体力', '灵力'} <= resources.keys():
        raise ValueError('请核对游戏悬浮框的关键词配色来源')
    headings = {t['name'] for t in terms if t.get('heading_only')}
    colors = dict.fromkeys(('轻甲', '护甲'), default[1])
    colors.update({t['name']: t['color'] for t in reversed(terms)})
    colors.update(dict.fromkeys(attacks, attack[1]))
    colors.update(resources)
    elements = {c['label']: c.get('text_color', c['color']) for c in read('data/ui/technique_categories.json')}
    if set(elements) != set('金木水火土风雷'):
        raise ValueError('请核对功法页七系属性文字色')
    if not all(re.fullmatch('[0-9a-fA-F]{6}', color) for color in colors.values()):
        raise ValueError('悬浮框关键词颜色格式错误')
    keys = [k for k in colors.keys() | icons.keys() if not k.endswith('上限') and k != '毒蚀免疫']
    pattern = re.compile('|'.join(map(re.escape, sorted(keys, key=len, reverse=True))) +
                         r'|[金木水火土风雷](?=属性)|(?P<number>[+-]?[0-9]+(?:\.[0-9]+)?(?:[/／][0-9]+)?[%％]?)')

    def highlight(text, *, panel=False):
        style = '' if panel else 'background:#0b101b;border-radius:3px;padding:0 2px'

        def render(match):
            word = match[0]
            if match.lastgroup == 'number':
                return f'<span style="color:#ffffff">{word}</span>' if panel else word
            if word in elements:
                return f'<b style="color:#{elements[word]};{style}">{word}</b>'
            pos = match.start()
            icon_word = word
            if word in ('护甲', '灵盾'):
                start = text.rfind('\n', 0, pos) + 1
                if text.startswith('套装：', start) or (text.startswith('联动：', start) and text.startswith(word + '上限', pos)):
                    return word
                if word == '灵盾' and text.startswith(('防护：灵盾上限', '防护：护甲上限', '联动：'), start):
                    icon_word = '护盾'
            if word in headings:
                if not panel or (pos and text[pos - 1] != '\n') or not text.startswith(word + '：', pos):
                    return word
            icon = ''
            if icon_word in icons and not (panel and icon_word == '护甲'):
                # Match the visible height of the heart, which has larger transparent margins.
                size = '1.45em' if word == '气血' else '1em'
                icon = (f'<img src="../{icons[icon_word]}" alt="" width="18" height="18" '
                        f'style="width:{size};height:{size};vertical-align:middle;margin:0 .1em">')
            if word not in colors:
                return icon + word
            return f'<b style="color:#{colors[word]};{style}">{icon}{word}</b>'

        return pattern.sub(render, text)

    return highlight


def tooltip(body, highlight):
    lines = highlight(html.escape(body), panel=True).replace('\n', '<br>')
    return f'<div class="item-tooltip" style="{PANEL}">{lines}</div>'


def style_notes(prefix, highlight, marker_name):
    """Refresh just our markup in the hand-written notes. Leave links and IDs alone."""
    before, marker, notes = prefix.partition(marker_name)
    notes = re.sub(r'<img src="\.\./assets/UI-player-status-[\w-]+\.webp" alt="" [^>]+>', '', notes)
    notes = re.sub(r'<(b|span) style="color:#[0-9a-fA-F]{6};background:#0b101b;[^"]*">([^<>\n]+)</\1>', r'\2', notes)
    chunks = re.split(r'(^#+ .*|\[[^\]\n]*\]\([^)]+\)|`[^`\n]*`|<[^>\n]*>)', notes, flags=re.M)
    return before + marker + ''.join(part if i % 2 else highlight(part) for i, part in enumerate(chunks))


def links(records):
    return '、'.join(f"[{w['name']}](#{w['name']})" for w in records) or '—'


def stats(w):
    rule = w.get('equipment_rules', {})
    damage = f"{w['base_damage']:g}"
    if rule.get('op') == 'split_attack':
        damage += f"（水{rule['power']:g}＋火{rule['secondary']:g}）"
    return [damage, f"{w['base_stamina_cost']:g}", f"{w.get('spirit_cost', 0):g}", f"{w['cooldown']:g}秒"]


def equipment_entry(w, recipe, published, price, materials, tags, highlight, *,
                    title, kind, stat_headers, stage_stats, extra=(), classification=None):
    name = w['name']
    path = w['icon'].removeprefix('res://')
    if not (ROOT / path).is_file():
        raise FileNotFoundError(path)
    image = f'[<img src="../{path}" width="32" alt="{name}">](../{path})'
    level = max(GRADES.index(w['quality']) - 1, w.get('required_use_realm_order', 0))
    element = ELEMENT['none' if w.get('training') and 'element' not in w else w['element'].split('.')[-1]]
    if w.get('equipment_rules', {}).get('op') == 'split_attack':
        element = '水、火'
    material = '、'.join(tags[key]['name'] for key in w['material_tags'])
    options = ' 或 '.join(f"{materials[m['material_id']]}×{m['count_each_stage']}" for m in recipe['material_options'])
    if any('stage' in m for m in recipe['material_options']):
        raise ValueError(f'{name} 需要按阶段分别列出工艺材料')
    rows = []
    bodies = []
    for stage, current in equipment_versions(w, recipe):
        body = published[str(stage)]
        if body != '\n'.join(proposed(current)[0]):
            raise ValueError(f'{name} {STAGES[stage]} 的发布文案与源稿不符')
        bodies.append(tooltip(body, highlight))
        cells = stage_stats(current)
        if len(cells) != len(stat_headers):
            raise ValueError(f'{name} 阶段列数不匹配')
        fee = '—' if not stage else str(recipe['stages'][stage - 1]['fee'])
        rows.append('| ' + ' | '.join([STAGES[stage], *cells, fee]) + ' |')
    if len(rows) != 3 or len(published) != 3:
        raise ValueError(f'{name} 需要逐阶段核对强化配置')
    armor = kind == '防具'
    if classification:
        labels, first, category = classification
    else:
        labels = '部位 | 甲型' if armor else '类型 | 攻击'
        first = w['subcategory']
        category = w.get('armor_type', '—') if armor else w['damage_type']
    if armor:
        metric = str(w['footprint_columns'] * w['footprint_rows'] * 2) if w['subcategory'] in ('身甲', '衣甲') else '—'
    else:
        metric = '—' if kind == '法器' and 'hit_chance' not in w else f"{w['hit_chance']:.0%}"
    return [
        f'### {title}', '',
        f"| 图 | 品级 | {labels} | 属性 | 占格 | {'权重' if armor else '基础命中'} | 可用境界 | 原价 |",
        '| --- | --- | --- | --- | --- | --- | --- | --- | --- |',
        f"| {image} | {w['quality']} | {first} | {category} | {element} | "
        f"{w['footprint_columns']}×{w['footprint_rows']} | {metric} | {REALMS[level]}起 | {price} |",
        '', f"> “{w['flavor_description']}”", '',
        '**悬浮说明 · 未强化**', '', bodies[0], '',
        '| 阶段 | ' + ' | '.join(stat_headers) + ' | 手工费 |',
        '| ' + '--- | ' * (len(stat_headers) + 1) + '--- |', *rows, '',
        f'**材质**　{material}　·　**每次工艺材料**　{options}', '',
        *extra,
        '<details><summary>查看强化一次、二次的悬浮说明</summary>', '',
        '| 强化一次 | 强化二次 |', '| --- | --- |',
        '| ' + ' | '.join(bodies[1:]) + ' |', '', '</details>', '',
        f"[↑ 返回索引](#{kind}索引)　·　`{w['id']}`", ''
    ]


def equipment_sources():
    recipes = read('data/equipment/enhancement_recipes.json')['recipes']
    published = read('data/equipment/functional_descriptions.json')['items']
    prices = read('data/shops/item_base_prices.json')['prices']
    tags = read('data/equipment/material_catalog.json')['materials']
    materials = {m['id']: m['name'] for source in ('minerals','enhancement_materials','enemy_materials')
                 for m in read(f'data/maps/{source}.json')}
    return recipes, published, prices, materials, tags


def catalogue(highlight):
    items = read('data/maps/inventory_items.json')
    weapons = [w for w in items if w['category'] == 'weapon']
    recipes, published, prices, materials, tags = equipment_sources()
    if len({w['name'] for w in weapons}) != len(weapons) or any(w['damage_type'] not in TYPES for w in weapons):
        raise ValueError('检查武器名称锚点和攻击类型索引')
    groups = {grade: [w for w in weapons if w['quality'] == grade] for grade in GRADES}
    if sum(map(len, groups.values())) != len(weapons):
        raise ValueError('武器含未收录的品级')
    out = ['## 武器索引', '', f'共 **{len(weapons)} 件武器**，含 **{3 * len(weapons)} 份悬浮说明**。', '',
           '| 品级 | 斩击 | 穿刺 | 钝击 |', '| --- | --- | --- | --- |']
    for grade, group in groups.items():
        if group:
            out.append('| ' + ' | '.join([f'[{grade}](#{grade}) · {len(group)}件'] +
                       [links(w for w in group if w['damage_type'] == kind) for kind in TYPES]) + ' |')
    throws = [w for w in items if w['category'] == 'throwable']
    out += ['', '## 暗器与锋痕', '']
    for physical, label in [(True, '命中可触发'), (False, '不触发')]:
        names = [w['name'] for w in throws if (w['damage_type'] in TYPES) == physical]
        out += [highlight(f'{label}（{len(names)}种）　') + '、'.join(names) + '。', '']
    for grade, group in groups.items():
        if not group:
            continue
        out += [f'## {grade}', '']
        for w in sorted(group, key=lambda item: TYPES.index(item['damage_type'])):
            key = w['id']
            out += equipment_entry(w, recipes[key], published[key], prices[key], materials, tags, highlight,
                                   title=w['name'], kind='武器', stat_headers=('伤害','体力','灵力','冷却'), stage_stats=stats)
    return '\n'.join(out)


def sync_guide(guide, section, build, write):
    start, end = (f'<!-- {section}-catalog:{edge} -->' for edge in ('start', 'end'))
    current = batch.read_text(guide, encoding='utf-8')
    if current.count(start) != 1 or current.count(end) != 1 or current.index(start) >= current.index(end):
        raise ValueError(f'{guide.stem}缺少唯一的表格起止标记')
    terms = read('data/ui/tooltip_keywords.json') + read('data/ui/combat_status_keywords.json')
    highlight = keyword_highlighter(terms)
    prefix = style_notes(current.split(start)[0], highlight, f'<!-- {section}-keywords:start -->')
    expected = prefix + start + '\n\n' + build(highlight) + '\n' + end + current.split(end)[1]
    headings = set(re.findall(r'^#{1,3} (.+)$', expected, re.M))
    missing = set(re.findall(r'\]\(#([^)]+)\)', expected)) - headings
    if missing:
        raise ValueError(f'{guide.stem}失效锚点 {missing}')
    if expected != current:
        if not write:
            diff = difflib.unified_diff(current.splitlines(), expected.splitlines(), guide.stem, '游戏数据', n=1)
            raise SystemExit('\n'.join(list(diff)[:40]) + f'\n请核对变更依据，再同步{guide.stem}和游戏。')
        batch.stage(guide, expected, encoding='utf-8', newline='\n')
    print('Encyclopedia verified:', guide.name)


def sync(write=False):
    sync_guide(GUIDE, 'weapon', catalogue, write)


if __name__ == '__main__':
    sync(cli.write)
    batch.finish(cli)
