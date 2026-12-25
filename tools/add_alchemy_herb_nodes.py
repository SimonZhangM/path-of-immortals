"""Seed herb events, preserving their receipt keys when a harvest site moves."""
import json
from pathlib import Path

from content_build import batch, options

if __name__ == '__main__':
    cli = options()

ROOT=Path(__file__).resolve().parents[1]

def main():
    for area,event_no,node,title,item,prose,art in [
        ('qinglanshandao',36,36,'金纹石隙','jinwenjue','石壁脚下生着几丛青灰蕨叶，暗金叶脉在山光中隐现。','jinwenshixi'),
        ('diecuifeng',35,10,'背阴苓坡','houtuling','背阴岩土间伏着灰黄菌核，粗朴表皮留有层叠土纹。','beiyinlingpo'),
    ]:
        path=ROOT/f'scenes/maps/{area}_layout.tscn';s=batch.read_text(path, encoding='utf-8')
        if f'[node name="N{node}" ' not in s:
            raise ValueError(f'{area} requires existing node N{node}')
        event=dict(id=f'base.map_event.{area}.gathering_n{event_no}',type='gathering',point_id=f'base.map.quyu.{area}.point.n{node}',
                   trigger='arrival',title=title,item_id=f'base.material.{item}',reward_prefix=f'base.map_reward.{area}.gathering_n{event_no}',
                   presentation=dict(description=prose,illustration=f'res://assets/tanchuang-caiyao-{area}-{art}.webp'))
        f=f'data/map_events/{area}_gathering_n{event_no}.json'
        batch.stage(ROOT/f, json.dumps(event,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
        p=ROOT/f'data/maps/{area}.json';d=json.loads(batch.read_text(p, encoding='utf-8'))
        assert isinstance(d['event_files'],list)
        if 'res://'+f not in d['event_files']:d['event_files'].append('res://'+f)
        batch.stage(p, json.dumps(d,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

if __name__ == '__main__':
    main()
    batch.finish(cli)
