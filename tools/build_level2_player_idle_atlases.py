"""Add Qi-refining idle animations while retaining all level1 art and walk/run data."""
from pathlib import Path
import copy,json
from build_player_level_atlases import build_idle
from build_male_player_atlases import compact_config

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'output/animations/player-level2-idle-adoption-20261201'

def build():
    OUT.mkdir(exist_ok=True)
    (OUT/'.gdignore').touch()
    path=ROOT/'data/maps/player.json'
    config=json.loads(path.read_text(encoding='utf-8'))
    before=copy.deepcopy(config)
    snapshot=OUT/'player-before.json'
    if not snapshot.exists():snapshot.write_bytes(path.read_bytes())
    records={}
    variants=config.setdefault('animations_by_level',{}).setdefault('level2',{})
    for gender in ['male','female']:
        base=config['animations'] if gender=='male' else config['animations_by_gender']['female']
        idle,record=build_idle(gender,level=2,output=OUT)
        # The realm selector accepts complete action sets. Reuse existing
        # walk/run entries explicitly until the corresponding new videos arrive.
        variants.setdefault(gender,copy.deepcopy(base))
        variants[gender]['idle']=idle
        record['actions_inherited_from_level1']=[
            action for action in ('walk','run') if variants[gender][action]==base[action]
        ]
        records[gender]=record
    assert config['animations']==before['animations']
    assert config['animations_by_gender']==before['animations_by_gender']
    path.write_text(compact_config(config)+'\n',encoding='utf-8')
    (OUT/'adoption.json').write_text(json.dumps(records,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

if __name__=='__main__':build()
