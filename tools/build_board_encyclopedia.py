"""Refresh or check the player board guide using the registered layouts and tooltip text."""

from build_consumable_encyclopedia import runtime_text, table
from build_weapon_encyclopedia import ROOT, sync_guide, tooltip

from content_build import batch, options

if __name__ == '__main__':
    cli = options()

GUIDE = ROOT / 'docs/阵盘百科.md'
RESOURCES = {'hp': '气血', 'stamina': '体力', 'spirit': '灵力'}
BUFFS = ('生机', '轻灵', '坚韧')
DEBUFFS = ('失衡', '驱散')
STATUSES = BUFFS + DEBUFFS


def title(board):
    return board['name'].split('·')[-1].strip()


def link(board):
    return f"[{board['name']}](#{title(board)})"


def picture(board, width):
    path = board['icon'].removeprefix('res://')
    if not (ROOT / path).is_file():
        raise FileNotFoundError(path)
    return f'''[<img src="../{path}" width="{width}" alt="{board['name']}">](../{path})'''


def cells(board):
    return board['columns'] * board['rows']


def dimensions(board):
    return f"{board['columns']}×{board['rows']}"


def bonus_rows(boards, field, keys):
    for b in boards:
        values = b[field]
        if values.keys() - set(STATUSES if field == 'statuses' else RESOURCES):
            raise ValueError(f"{b['name']} 有未列入速查表的加成 {values}")
        yield [link(b), *(f'{values[k]:+g}' if values.get(k) else '—' for k in keys)]


def changes(previous, board):
    parts = []
    for label, delta in [('盘面', cells(board) - cells(previous)),
                         ('越级额度', board['quota'] - previous['quota'])]:
        if delta:
            parts.append(f'{label}{delta:+g} 格')
    if previous['highest'] != board['highest']:
        parts.append(f"最高可用{board['highest']}")
    for field, keys in [('resources', RESOURCES), ('statuses', STATUSES)]:
        groups = {}
        for key in keys:
            delta = board[field].get(key, 0) - previous[field].get(key, 0)
            if delta:
                groups.setdefault(delta, []).append(RESOURCES.get(key, key))
        for delta, names in groups.items():
            parts.append('、'.join(names) + ('上限各' if len(names) > 1 else '上限') + f'{delta:+g}')
    return f'与{link(previous)}相比，' + '，'.join(parts) + '。'


def catalogue(highlight):
    boards = runtime_text('board')
    if not boards or len({title(b) for b in boards}) != len(boards):
        raise ValueError('请核对阵盘目录和同名锚点')
    out = ['## 阵盘速查', '', '盘面按列×行排列。越级额度已包含在总格数内，原价以灵石计。', '']
    out += table(['图片', '阵盘', '品级', '最低境界', '盘面', '总格数', '最高可用', '越级额度', '原价'],
                 ([picture(b, 40), link(b), b['quality'], b['realm'], dimensions(b), cells(b),
                   b['highest'], f"{b['quota']} 格", b['price']] for b in boards))
    out += ['## 状态上限', '', '阵盘为气血、体力和灵力增加的上限，按点计算。下列三表中「—」表示该项无加成。', '']
    out += table(['阵盘', *RESOURCES.values()], bonus_rows(boards, 'resources', RESOURCES))
    out += ['## 增益上限', '', '提高自身可持有的增益层数上限。装备阵盘不会直接获得这些增益。', '']
    out += table(['阵盘', *BUFFS], bonus_rows(boards, 'statuses', BUFFS))
    out += ['## 减益上限', '', '提高自己能对敌方施加的减益层数上限。装备阵盘不会直接施加这些减益。', '']
    out += table(['阵盘', *DEBUFFS], bonus_rows(boards, 'statuses', DEBUFFS))
    out += ['## 逐盘图鉴', '', '差值按速查表中相邻的两张阵盘计算，只列变化项。每次只装备一张阵盘，各盘加成不累加。', '']
    for i, b in enumerate(boards):
        out += ['### ' + title(b), '',
                *table(['盘面原图', '名称', '品级', '最低境界', '容量', '原价'],
                       [[picture(b, 96), b['name'], b['quality'], b['realm'],
                         f'{dimensions(b)}（{cells(b)} 格）', b['price']]])]
        if i:
            out += [changes(boards[i - 1], b), '']
        out += ['**悬浮说明**', '', tooltip(b['description'], highlight), '',
                f"[↑ 返回速查](#阵盘速查)　·　`{b['id']}`　·　`{b['layout']}`", '']
    return '\n'.join(out)


if __name__ == '__main__':
    sync_guide(GUIDE, 'board', catalogue, cli.write)
    batch.finish(cli)
