"""Keep the title navigation shared by all docs/*百科.md files."""
from pathlib import Path

from content_build import batch, options

if __name__ == '__main__':
    cli = options()

DOCS = Path(__file__).resolve().parents[1] / 'docs'
LABEL = '百科导航　'
FIRST = {'武器百科': 0, '防具百科': 1, '法器百科': 2, '暗器与符箓百科': 3, '阵盘百科': 4}


def sync(write=False):
    guides = sorted(DOCS.glob('*百科.md'), key=lambda p: (FIRST.get(p.stem, len(FIRST)), p.stem))
    stale = []
    for guide in guides:
        current = batch.watch(guide).decode('utf-8')
        title, newline, body = current.partition('\n')
        if not title.lstrip('\ufeff').startswith('# ') or not newline:
            raise ValueError(f'{guide.name} 缺少一级标题')
        eol = '\r\n' if title.endswith('\r') else '\n'
        body = body.lstrip('\r\n')
        if body.startswith(LABEL):
            body = body.partition('\n')[2].lstrip('\r\n')
        links = '　·　'.join(f'**{p.stem}**' if p == guide else f'[{p.stem}]({p.name})' for p in guides)
        expected = title + newline + eol + LABEL + links + eol * 2 + body
        if expected != current:
            if write:
                batch.stage(guide, expected, newline='')
            else:
                stale.append(guide.name)
    if stale:
        raise SystemExit(f'请运行 python tools/sync_encyclopedia_links.py --write 更新导航 {stale}')
    print('Encyclopedia navigation:', ' / '.join(p.stem for p in guides))


if __name__ == '__main__':
    sync(cli.write)
    batch.finish(cli)
